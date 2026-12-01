import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../models/admin_user.dart';
import 'user_store.dart';

/// ผู้ใช้จริงจากตาราง profiles (ทุกคนที่สมัคร / ถูกสร้างใน Supabase)
class SupabaseUserBackend implements UserBackend {
  sb.SupabaseClient get _c => sb.Supabase.instance.client;

  static String _roleLabel(String? r) =>
      (r == 'admin' || r == 'owner') ? 'ผู้ดูแลระบบ' : 'ผู้ใช้ทั่วไป';

  static AdminUser _fromRow(Map<String, dynamic> r) => AdminUser(
    id: r['id'] as String,
    name: r['full_name'] as String? ?? '',
    email: r['email'] as String? ?? '',
    phone: r['phone'] as String? ?? '',
    role: _roleLabel(r['role'] as String?),
    status: r['status'] == 'suspended' ? 'ระงับใช้งาน' : 'ใช้งาน',
    createdAt:
        DateTime.tryParse(r['created_at'] as String? ?? '')?.toLocal() ??
        DateTime.now(),
    dbRole: r['role'] as String? ?? 'user',
  );

  @override
  Future<List<AdminUser>> loadAll() async {
    try {
      final rows = await _c
          .from('profiles')
          .select('id, email, full_name, phone, role, status, created_at')
          .order('created_at', ascending: false);
      return [for (final r in rows) _fromRow(r)];
    } on sb.PostgrestException catch (e) {
      // ยังไม่ได้รัน 004_manage_users.sql (ยังไม่มีคอลัมน์ status)
      if (e.code == '42703') {
        final rows = await _c
            .from('profiles')
            .select('id, email, full_name, phone, role, created_at')
            .order('created_at', ascending: false);
        return [for (final r in rows) _fromRow(r)];
      }
      rethrow;
    }
  }

  @override
  Future<void> update(AdminUser old, AdminUser u) async {
    try {
      // เปลี่ยนประเภทผู้ใช้ = เปลี่ยนสิทธิ์ (ผู้ดูแลหลักเท่านั้น ตรวจที่เซิร์ฟเวอร์)
      final newRole = u.role == 'ผู้ดูแลระบบ'
          ? (old.isOwner ? 'owner' : 'admin')
          : 'user';
      if (newRole != old.dbRole) {
        await _c.rpc(
          'set_admin_role',
          params: {'p_email': old.email, 'p_role': newRole},
        );
      }
      await _c
          .from('profiles')
          .update({
            'full_name': u.name,
            'phone': u.phone,
            'status': u.status == 'ระงับใช้งาน' ? 'suspended' : 'active',
          })
          .eq('id', old.id);
    } on sb.PostgrestException catch (e) {
      throw UserSaveException(_message(e));
    }
  }

  @override
  Future<void> delete(AdminUser u) async {
    try {
      await _c.rpc('admin_delete_user', params: {'p_id': u.id});
    } on sb.PostgrestException catch (e) {
      throw UserSaveException(_message(e));
    }
  }

  static String _message(sb.PostgrestException e) {
    if (e.code == 'PGRST202' || e.code == '42703' || e.code == 'PGRST204') {
      return 'ยังไม่ได้รันไฟล์ supabase/004_manage_users.sql ใน Supabase';
    }
    return e.message; // ข้อความภาษาไทยจากฟังก์ชันในฐานข้อมูล
  }
}

sb.RealtimeChannel? _channel;

/// มีคนสมัคร / แก้โปรไฟล์ → เรียก [onChange] (หน่วง 1 วินาที)
void listenUserChanges(void Function() onChange) {
  if (_channel != null) return;
  Timer? debounce;
  _channel = sb.Supabase.instance.client
      .channel('admin-profiles')
      .onPostgresChanges(
        event: sb.PostgresChangeEvent.all,
        schema: 'public',
        table: 'profiles',
        callback: (_) {
          debounce?.cancel();
          debounce = Timer(const Duration(seconds: 1), onChange);
        },
      )
      .subscribe();
}
