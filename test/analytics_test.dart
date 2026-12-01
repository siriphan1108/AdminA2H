import 'package:admin_a2h/pages/reports_page.dart';
import 'package:admin_a2h/services/analytics_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  tearDown(() => AnalyticsStore.instance.fetcher = null);

  test('daily stats fill missing days with zero; months combine', () async {
    AnalyticsStore.instance.fetcher = (from, to) async => [
      DayStat(DateTime(2026, 11, 24), 5, 2),
      DayStat(DateTime(2026, 11, 26), 3, 1),
    ];
    final days = await AnalyticsStore.instance.daily(
      DateTime(2026, 11, 23),
      DateTime(2026, 11, 26),
    );
    expect(days.map((d) => d.views), [0, 5, 0, 3]);
    expect(days.map((d) => d.searches), [0, 2, 0, 1]);

    final months = AnalyticsStore.byMonth([
      DayStat(DateTime(2026, 10, 31), 1, 0),
      DayStat(DateTime(2026, 11, 1), 2, 1),
      DayStat(DateTime(2026, 11, 2), 4, 0),
    ]);
    expect(months.map((m) => m.views), [1, 6]);
    expect(dayLabel(DateTime(2026, 11, 23)), '23 พ.ย.');
  });

  test('nice y-axis scale', () {
    expect(niceScale(0), (5.0, 1.0));
    expect(niceScale(37), (40.0, 10.0));
    expect(niceScale(130), (150.0, 50.0));
  });

  testWidgets('reports page shows real view total', (tester) async {
    tester.view.physicalSize = const Size(1600, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final today = DateTime.now();
    AnalyticsStore.instance.fetcher = (from, to) async => [
      DayStat(DateTime(today.year, today.month, today.day), 12, 4),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ReportsPage(username: 'Admin', onLogout: () {})),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text('12  ครั้ง', findRichText: true), findsOneWidget);

    await tester.tap(find.text('ยอดเข้าชม'));
    await tester.pump();
    await tester.pump();
    expect(find.text('ค้นหา 4 ครั้ง'), findsOneWidget);
  });
}
