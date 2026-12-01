import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'like_stats.dart';
import 'project_store.dart';
import 'settings_store.dart';
import 'user_store.dart';

/// ประเภทการแจ้งเตือนในกระดิ่ง (ตรงกับสวิตช์ในตั้งค่าระบบ › การแจ้งเตือน)
enum AdminNoticeKind { newUser, like, promoEnd }

class AdminNotice {
  const AdminNotice({
    required this.key,
    required this.kind,
    required this.title,
    required this.body,
    required this.at,
  });

  /// ไม่ซ้ำกัน ใช้จำว่าอ่านแล้ว
  final String key;
  final AdminNoticeKind kind;
  final String title;
  final String body;
  final DateTime at;
}

/// การแจ้งเตือนของแอดมิน สร้างจากข้อมูลจริงในระบบ:
/// - สมาชิกใหม่ที่สมัครในแอป (14 วันล่าสุด)
/// - มีคนกดใจโครงการ (14 วันล่าสุด รวมเป็นรายโครงการต่อวัน)
/// - โปรโมชันที่จะหมดภายใน 7 วัน
///
/// ปิด/เปิดแต่ละประเภทได้ที่ ตั้งค่าระบบ › การแจ้งเตือน
/// "อ่านแล้ว" จำไว้ในเบราว์เซอร์เครื่องนี้
class AdminNotifications extends ChangeNotifier {
  AdminNotifications._() {
    for (final l in _sources) {
      l.addListener(notifyListeners);
    }
  }
  static final AdminNotifications instance = AdminNotifications._();

  static const _prefsKey = 'admin_a2h_read_notices_v1';
  static const _recentDays = 14;
  static const _promoDays = 7;
  static const _maxItems = 30;

  /// ใช้แทนเวลาจริงตอนเทสต์
  @visibleForTesting
  DateTime Function() clock = DateTime.now;

  List<Listenable> get _sources => [
    UserStore.instance,
    ProjectStore.instance,
    LikeStats.instance,
    SettingsStore.instance,
  ];

  final Set<String> _read = {};
  Future<void>? _loading;

  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _read.addAll(prefs.getStringList(_prefsKey) ?? const []);
      notifyListeners();
    } catch (e) {
      debugPrint('โหลดสถานะการแจ้งเตือนไม่สำเร็จ: $e');
    }
  }

  bool _on(String key) {
    try {
      return SettingsStore.instance.flag(key);
    } catch (_) {
      return true;
    }
  }

  /// รายการแจ้งเตือนล่าสุดก่อน
  List<AdminNotice> get items {
    final now = clock();
    final since = now.subtract(const Duration(days: _recentDays));
    final today = DateTime(now.year, now.month, now.day);
    final out = <AdminNotice>[];

    if (_on('notify_new_user')) {
      for (final u in UserStore.instance.users) {
        if (u.dbRole == 'admin' || u.dbRole == 'owner') continue;
        if (u.createdAt.isBefore(since)) continue;
        out.add(
          AdminNotice(
            key: 'user:${u.id}',
            kind: AdminNoticeKind.newUser,
            title: 'สมาชิกใหม่',
            body: '${u.name.isEmpty ? u.email : u.name} สมัครสมาชิกในแอป',
            at: u.createdAt,
          ),
        );
      }
    }

    final projects = ProjectStore.instance.projects;
    if (_on('notify_like')) {
      final byId = {
        for (final p in projects)
          if (p.id != null) p.id!: p,
      };
      // รวมเป็น "โครงการ × วัน" ไม่ให้รายการยาวเกิน
      final groups = <String, ({String projectId, DateTime at, int n})>{};
      for (final l in LikeStats.instance.recent) {
        if (l.at.isBefore(since)) continue;
        final day = '${l.at.year}-${l.at.month}-${l.at.day}';
        final k = '${l.projectId}@$day';
        final g = groups[k];
        groups[k] = (
          projectId: l.projectId,
          at: g == null || l.at.isAfter(g.at) ? l.at : g.at,
          n: (g?.n ?? 0) + 1,
        );
      }
      groups.forEach((k, g) {
        final name = byId[g.projectId]?.name ?? 'โครงการ';
        out.add(
          AdminNotice(
            // จำนวนอยู่ใน key: มีคนกดเพิ่มในวันเดียวกัน = แจ้งใหม่
            key: 'like:$k:${g.n}',
            kind: AdminNoticeKind.like,
            title: 'มีคนกดใจโครงการ',
            body: g.n == 1
                ? '"$name" ถูกกดใจ ❤'
                : '"$name" ถูกกดใจ ❤ ${g.n} ครั้ง',
            at: g.at,
          ),
        );
      });
    }

    if (_on('notify_promo_end')) {
      for (final p in projects) {
        final end = p.promoEnd;
        if (end == null) continue;
        final endDay = DateTime(end.year, end.month, end.day);
        final left = endDay.difference(today).inDays;
        if (left < 0 || left > _promoDays) continue;
        out.add(
          AdminNotice(
            key: 'promo:${p.id ?? p.name}:${endDay.toIso8601String()}',
            kind: AdminNoticeKind.promoEnd,
            title: 'โปรโมชันใกล้หมด',
            body: left == 0
                ? 'โปรโมชัน "${p.name}" หมดวันนี้'
                : 'โปรโมชัน "${p.name}" จะหมดในอีก $left วัน',
            // ให้ขึ้นบนสุดในวันที่เข้าใกล้ (ไม่ใช่วันหมดในอนาคต)
            at: today.subtract(Duration(days: _promoDays - left)),
          ),
        );
      }
    }

    out.sort((a, b) => b.at.compareTo(a.at));
    return out.length > _maxItems ? out.sublist(0, _maxItems) : out;
  }

  bool isUnread(AdminNotice n) => !_read.contains(n.key);

  int get unreadCount => items.where(isUnread).length;

  Future<void> markAllRead() async {
    final keys = items.map((n) => n.key);
    if (keys.every(_read.contains)) return;
    _read.addAll(keys);
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      // เก็บเฉพาะที่ยังอยู่ในรายการ ไม่ให้โตไปเรื่อย ๆ
      final current = items.map((n) => n.key).toSet();
      await prefs.setStringList(
        _prefsKey,
        _read.where(current.contains).toList(),
      );
    } catch (e) {
      debugPrint('บันทึกสถานะการแจ้งเตือนไม่สำเร็จ: $e');
    }
  }

  /// ล้างสถานะระหว่างเทสต์
  @visibleForTesting
  void resetForTest() {
    _read.clear();
    _loading = null;
    clock = DateTime.now;
  }
}
