import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/admin_user.dart';

/// ที่เก็บผู้ใช้งานของระบบแอดมิน
///
/// ยังไม่ได้เชื่อมกับสมาชิกในแอป HomeConnect จึงเริ่มต้นว่าง
/// (ข้อมูลตัวอย่าง 5 คนจากภาพ mockup เอาออกแล้วตามที่ผู้ใช้ขอ)
/// TODO: ดึงรายชื่อจากตาราง profiles ใน Supabase เมื่อแอปใช้ระบบสมาชิกของ Supabase
/// ที่เก็บผู้ใช้บนเซิร์ฟเวอร์ (ของจริง = ตาราง profiles ใน Supabase)
abstract class UserBackend {
  Future<List<AdminUser>> loadAll();
  Future<void> update(AdminUser old, AdminUser updated);
  Future<void> delete(AdminUser u);
}

/// ทำรายการกับเซิร์ฟเวอร์ไม่สำเร็จ — [message] เป็นภาษาไทย
class UserSaveException implements Exception {
  const UserSaveException(this.message);
  final String message;
  @override
  String toString() => message;
}

class UserStore extends ChangeNotifier {
  UserStore._();
  static final UserStore instance = UserStore._();

  UserBackend? _remote;

  /// true = ข้อมูลมาจากเซิร์ฟเวอร์ (บัญชีจริง) แก้อีเมลไม่ได้
  bool get isRemote => _remote != null;

  /// ข้อความเมื่อโหลดจากเซิร์ฟเวอร์ไม่สำเร็จ
  String? loadError;

  void useBackend(UserBackend backend) {
    _remote = backend;
    _items.clear();
    _loading = null;
  }

  /// โหลดใหม่ (เก็บรายการเดิมไว้บนจอจนกว่าข้อมูลใหม่จะมา)
  Future<void> reload() {
    if (_remote == null) _items.clear();
    _loading = null;
    return load();
  }

  static const _prefsKey = 'admin_a2h_users_v2';

  final List<AdminUser> _items = [];
  Future<void>? _loading;

  /// เรียงจากสมัครล่าสุดไปเก่าสุด
  List<AdminUser> get users => List.unmodifiable(_items);

  Future<void> load() => _loading ??= _load();

  @visibleForTesting
  void debugReset() {
    _items.clear();
    _loading = null;
  }

  Future<void> _load() async {
    final remote = _remote;
    if (remote != null) {
      try {
        final list = await remote.loadAll();
        _items
          ..clear()
          ..addAll(list);
        _sort();
        loadError = null;
      } catch (e) {
        loadError = 'โหลดรายชื่อผู้ใช้จากเซิร์ฟเวอร์ไม่สำเร็จ: $e';
        debugPrint(loadError);
      }
      notifyListeners();
      return;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw != null) {
        for (final e in jsonDecode(raw) as List) {
          _items.add(AdminUser.fromJson(Map<String, dynamic>.from(e as Map)));
        }
      }
      _sort();
      notifyListeners();
    } catch (e) {
      debugPrint('โหลดผู้ใช้ไม่สำเร็จ: $e');
    }
  }

  void _sort() => _items.sort((a, b) => b.createdAt.compareTo(a.createdAt));

  bool emailTaken(String email, {AdminUser? except}) {
    final e = email.trim().toLowerCase();
    return _items.any((u) => u != except && u.email.toLowerCase() == e);
  }

  Future<void> add(AdminUser u) async {
    await load();
    _items.add(u);
    _sort();
    notifyListeners();
    await _persist();
  }

  Future<void> update(AdminUser old, AdminUser updated) async {
    await load();
    final remote = _remote;
    if (remote != null) {
      try {
        await remote.update(old, updated);
      } on UserSaveException {
        rethrow;
      } catch (e) {
        throw UserSaveException('บันทึกไม่สำเร็จ: $e');
      }
      final i = _items.indexOf(old);
      if (i >= 0) _items[i] = updated;
      notifyListeners();
      return;
    }
    final i = _items.indexOf(old);
    if (i < 0) return add(updated);
    _items[i] = updated;
    notifyListeners();
    await _persist();
  }

  Future<void> remove(AdminUser u) async {
    await load();
    final remote = _remote;
    if (remote != null) {
      try {
        await remote.delete(u);
      } on UserSaveException {
        rethrow;
      } catch (e) {
        throw UserSaveException('ลบไม่สำเร็จ: $e');
      }
      _items.remove(u);
      notifyListeners();
      return;
    }
    _items.remove(u);
    notifyListeners();
    await _persist();
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _prefsKey,
        jsonEncode([for (final u in _items) u.toJson()]),
      );
    } catch (e) {
      debugPrint('บันทึกผู้ใช้ไม่สำเร็จ: $e');
    }
  }
}
