import 'dart:typed_data';

import 'package:admin_a2h/models/admin_user.dart';
import 'package:admin_a2h/models/project.dart';
import 'package:admin_a2h/services/admin_notifications.dart';
import 'package:admin_a2h/services/like_stats.dart';
import 'package:admin_a2h/services/project_store.dart';
import 'package:admin_a2h/services/settings_store.dart';
import 'package:admin_a2h/services/user_store.dart';
import 'package:admin_a2h/widgets/notice_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

NewProject _project(String name, {DateTime? promoEnd}) => NewProject(
  name: name,
  type: 'คอนโด',
  developer: 'A2',
  province: 'กรุงเทพมหานคร',
  district: 'บางนา',
  address: 'ถนนสุขุมวิท',
  imageBytes: <Uint8List>[],
  startPrice: 2000000,
  downPaymentPercent: 10,
  commissionPercent: 3,
  commissionBase: 'ราคาขาย (สุทธิ)',
  status: 'เปิดขาย',
  contactName: 'คุณเอ',
  contactPhone: '0812345678',
  promoEnd: promoEnd,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  _toastTests();

  test('bell builds real notices, respects settings, remembers read', () async {
    SharedPreferences.setMockInitialValues({});
    final now = DateTime(2026, 12, 1, 10);
    final n = AdminNotifications.instance
      ..resetForTest()
      ..clock = () => now;
    await SettingsStore.instance.load();
    final users = UserStore.instance..debugReset();
    await users.load();
    await users.add(
      AdminUser(
        id: 'u1',
        name: 'สมชาย',
        email: 'a@b.co',
        phone: '',
        createdAt: now.subtract(const Duration(days: 1)),
      ),
    );
    // สมัครนานแล้ว → ไม่แจ้ง
    await users.add(
      AdminUser(
        id: 'u2',
        name: 'เก่า',
        email: 'c@d.co',
        phone: '',
        createdAt: now.subtract(const Duration(days: 60)),
      ),
    );
    final store = ProjectStore.instance;
    final p = _project('Plum Condo', promoEnd: DateTime(2026, 12, 4));
    p.id = 'p1';
    await store.add(p);
    await store.add(_project('ไกล', promoEnd: DateTime(2027, 3, 1)));
    LikeStats.instance.setAll(
      {'p1': 2},
      recent: [
        (projectId: 'p1', at: now.subtract(const Duration(hours: 2))),
        (projectId: 'p1', at: now.subtract(const Duration(hours: 1))),
      ],
    );
    await n.load();

    final bodies = n.items.map((e) => e.body).toList();
    expect(bodies, contains('สมชาย สมัครสมาชิกในแอป'));
    expect(bodies, contains('"Plum Condo" ถูกกดใจ ❤ 2 ครั้ง'));
    expect(bodies, contains('โปรโมชัน "Plum Condo" จะหมดในอีก 3 วัน'));
    expect(bodies.length, 3); // คนสมัครนาน / โปรที่ยังไกล ไม่แจ้ง
    expect(n.unreadCount, 3);

    await n.markAllRead();
    expect(n.unreadCount, 0);

    // มีคนกดใจเพิ่มวันเดียวกัน → นับเป็นเรื่องใหม่
    LikeStats.instance.setAll(
      {'p1': 3},
      recent: [
        ...LikeStats.instance.recent,
        (projectId: 'p1', at: now.subtract(const Duration(minutes: 5))),
      ],
    );
    expect(n.unreadCount, 1);

    // ปิดสวิตช์ "มีคนกดใจ" ในตั้งค่า → หายจากกระดิ่ง
    await SettingsStore.instance.setAll({'notify_like': false});
    expect(n.items.any((e) => e.kind == AdminNoticeKind.like), isFalse);
    expect(n.unreadCount, 0);
  });
}

void _toastTests() {
  testWidgets('pop-up toast shows the notice and hides itself', (
    tester,
  ) async {
    late BuildContext ctx;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (c) {
            ctx = c;
            return const Scaffold();
          },
        ),
      ),
    );
    NoticeToasts.show(
      ctx,
      AdminNotice(
        key: 'user:x',
        kind: AdminNoticeKind.newUser,
        title: 'สมาชิกใหม่',
        body: 'สมชาย สมัครสมาชิกในแอป',
        at: DateTime.now(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('สมชาย สมัครสมาชิกในแอป'), findsOneWidget);

    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();
    expect(find.text('สมชาย สมัครสมาชิกในแอป'), findsNothing);
  });
}
