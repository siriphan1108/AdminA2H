import 'package:admin_a2h/models/admin_user.dart';
import 'package:admin_a2h/pages/manage_users_page.dart';
import 'package:admin_a2h/services/admin_auth.dart';
import 'package:admin_a2h/services/settings_store.dart';
import 'package:admin_a2h/services/user_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_auth_backend.dart';

Future<void> _openEdit(WidgetTester tester, String role) async {
  tester.view.physicalSize = const Size(1800, 1300);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  SettingsStore.instance.debugReset();
  final auth = AdminAuth.instance
    ..debugReset()
    ..useBackend(
      FakeAuthBackend()..addUser('me', 'me@a2.co.th', 'password123', role: role),
    );
  final store = UserStore.instance..debugReset();
  await tester.runAsync(() async {
    await auth.login('me@a2.co.th', 'password123');
    await store.load();
    await store.add(
      AdminUser(
        id: 'c1',
        name: '', // บัญชีที่ยังไม่มีชื่อ/เบอร์
        email: 'customer@gmail.com',
        phone: '',
        createdAt: DateTime(2026, 11, 26),
      ),
    );
  });
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(body: ManageUsersPage(username: 'Me', onLogout: () {})),
    ),
  );
  await tester.pump();
  await tester.tap(find.byTooltip('แก้ไข').first);
  await tester.pumpAndSettle();
}

Finder _inDialog(String text) =>
    find.descendant(of: find.byType(Dialog), matching: find.text(text));

void main() {
  testWidgets('owner sees user-type choice', (tester) async {
    await _openEdit(tester, kRoleOwner);
    expect(_inDialog('ประเภทผู้ใช้'), findsOneWidget);
  });

  testWidgets('normal admin does not; empty name/phone can still be saved', (
    tester,
  ) async {
    await _openEdit(tester, kRoleAdmin);
    expect(_inDialog('ประเภทผู้ใช้'), findsNothing);
    await tester.tap(find.text('ระงับใช้งาน').last);
    await tester.tap(find.text('บันทึกการแก้ไข'));
    await tester.runAsync(() => Future.delayed(Duration.zero));
    await tester.pumpAndSettle();
    expect(UserStore.instance.users.single.status, 'ระงับใช้งาน');
  });
}
