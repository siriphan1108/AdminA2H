import 'dart:math' as math;

import 'package:flutter/foundation.dart';

/// ยอดของหนึ่งวัน (หรือหนึ่งเดือน เมื่อรวมรายเดือน)
class DayStat {
  const DayStat(this.day, this.views, this.searches);
  final DateTime day;
  final int views;
  final int searches;
}

typedef DailyFetcher =
    Future<List<DayStat>> Function(DateTime from, DateTime to);

/// สถิติการใช้งานแอป (เข้าชมโครงการ / ค้นหา) จากตาราง app_events
///
/// main.dart ตั้ง [fetcher] เป็นของ Supabase — ตอนเทสต์ไม่ได้ตั้ง จะได้ค่าว่าง
/// มีเหตุการณ์ใหม่ (realtime) → [changed] → กราฟที่ฟังอยู่โหลดใหม่
class AnalyticsStore extends ChangeNotifier {
  AnalyticsStore._();
  static final AnalyticsStore instance = AnalyticsStore._();

  DailyFetcher? fetcher;

  void changed() => notifyListeners();

  /// ยอดรายวันตั้งแต่ [from] ถึง [to] (รวมทั้งสองวัน) — วันที่ไม่มีข้อมูลเป็น 0
  Future<List<DayStat>> daily(DateTime from, DateTime to) async {
    final f = fetcher;
    final start = _dateOnly(from);
    final end = _dateOnly(to);
    final rows = f == null ? const <DayStat>[] : await f(start, end);
    final byDay = {for (final r in rows) _dateOnly(r.day): r};
    return [
      for (
        var d = start;
        !d.isAfter(end);
        d = DateTime(d.year, d.month, d.day + 1)
      )
        byDay[d] ?? DayStat(d, 0, 0),
    ];
  }

  /// รวมรายวันเป็นรายเดือน (ใช้กับช่วง "ปีนี้")
  static List<DayStat> byMonth(List<DayStat> days) {
    final out = <DayStat>[];
    for (final d in days) {
      if (out.isNotEmpty &&
          out.last.day.year == d.day.year &&
          out.last.day.month == d.day.month) {
        final l = out.removeLast();
        out.add(DayStat(l.day, l.views + d.views, l.searches + d.searches));
      } else {
        out.add(DayStat(DateTime(d.day.year, d.day.month), d.views, d.searches));
      }
    }
    return out;
  }
}

/// สเกลแกน Y ให้ตัวเลขสวย (1, 2, 5 × 10^n)
(double maxY, double stepY) niceScale(num maxValue) {
  if (maxValue <= 5) return (5, 1);
  final rough = maxValue / 4;
  final mag = math.pow(10, (math.log(rough) / math.ln10).floor()).toDouble();
  final step = [1, 2, 5, 10]
      .map((m) => m * mag)
      .firstWhere((s) => s >= rough);
  return ((maxValue / step).ceil() * step, step);
}

const kThaiShortMonths = [
  'ม.ค.', 'ก.พ.', 'มี.ค.', 'เม.ย.', 'พ.ค.', 'มิ.ย.',
  'ก.ค.', 'ส.ค.', 'ก.ย.', 'ต.ค.', 'พ.ย.', 'ธ.ค.',
];

/// ป้ายแกน X: "23 พ.ย." (รายวัน) หรือ "พ.ย." (รายเดือน)
String dayLabel(DateTime d, {bool monthly = false}) => monthly
    ? kThaiShortMonths[d.month - 1]
    : '${d.day} ${kThaiShortMonths[d.month - 1]}';

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);
