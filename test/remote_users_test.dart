import 'package:admin_a2h/models/admin_user.dart';
import 'package:admin_a2h/services/user_store.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeUsers implements UserBackend {
  final rows = <String, AdminUser>{
    'o1': AdminUser(
      id: 'o1',
      name: 'Owner',
      email: 'owner@a2.co.th',
      phone: '',
      role: 'ผู้ดูแลระบบ',
      createdAt: DateTime(2026, 11, 25),
      dbRole: 'owner',
    ),
    'c1': AdminUser(
      id: 'c1',
      name: 'ลูกค้า',
      email: 'c@gmail.com',
      phone: '0811111111',
      createdAt: DateTime(2026, 11, 26),
      dbRole: 'user',
    ),
  };

  @override
  Future<List<AdminUser>> loadAll() async => rows.values.toList();

  @override
  Future<void> update(AdminUser old, AdminUser u) async => rows[old.id] = u;

  @override
  Future<void> delete(AdminUser u) async {
    if (u.dbRole == 'owner') {
      throw const UserSaveException('ลบบัญชีผู้ดูแลระบบไม่ได้ — ถอดสิทธิ์ผู้ดูแลก่อน');
    }
    rows.remove(u.id);
  }
}

void main() {
  test('user store reads real accounts from the server', () async {
    final fake = _FakeUsers();
    final store = UserStore.instance..useBackend(fake);
    await store.reload();

    expect(store.isRemote, isTrue);
    expect(store.users.map((u) => u.name), ['ลูกค้า', 'Owner']); // ใหม่ → เก่า
    expect(store.users.last.isOwner, isTrue);

    final c = store.users.first;
    await store.update(c, c.copyWith(status: 'ระงับใช้งาน'));
    expect(fake.rows['c1']!.status, 'ระงับใช้งาน');

    await expectLater(
      store.remove(store.users.last),
      throwsA(isA<UserSaveException>()),
    );
    expect(store.users.length, 2);

    await store.remove(store.users.first);
    expect(store.users.single.name, 'Owner');
  });
}
