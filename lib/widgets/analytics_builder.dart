import 'package:flutter/material.dart';

import '../services/analytics_store.dart';
import '../theme/app_colors.dart';
import 'usage_line_chart.dart';

/// โหลดยอดเข้าชม/ค้นหาช่วง [from]–[to] แล้วส่งให้ [builder]
/// มีเหตุการณ์ใหม่จากแอป (realtime) → โหลดใหม่เอง
class AnalyticsBuilder extends StatefulWidget {
  const AnalyticsBuilder({
    super.key,
    required this.from,
    required this.to,
    required this.builder,
    this.monthly = false,
  });

  final DateTime from;
  final DateTime to;

  /// รวมเป็นรายเดือน (ช่วงยาว เช่น "ปีนี้")
  final bool monthly;
  final Widget Function(BuildContext context, List<DayStat> stats) builder;

  @override
  State<AnalyticsBuilder> createState() => _AnalyticsBuilderState();
}

class _AnalyticsBuilderState extends State<AnalyticsBuilder> {
  final _store = AnalyticsStore.instance;
  List<DayStat> _stats = const [];
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _store.addListener(_load);
    _load();
  }

  @override
  void didUpdateWidget(AnalyticsBuilder old) {
    super.didUpdateWidget(old);
    if (old.from != widget.from ||
        old.to != widget.to ||
        old.monthly != widget.monthly) {
      _load();
    }
  }

  @override
  void dispose() {
    _store.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final id = ++_request; // ตอบกลับช้ากว่าคำขอใหม่ → ทิ้ง
    var stats = await _store.daily(widget.from, widget.to);
    if (widget.monthly) stats = AnalyticsStore.byMonth(stats);
    if (!mounted || id != _request) return;
    setState(() => _stats = stats);
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _stats);
}

/// กราฟเส้นการเข้าชม (+ การค้นหา) จากสถิติ — ไม่มียอดเลย = "ยังไม่มีข้อมูล"
Widget analyticsChart(
  List<DayStat> stats, {
  bool monthly = false,
  bool showSearches = true,
  double height = 260,
}) {
  final views = [for (final s in stats) s.views.toDouble()];
  final searches = [for (final s in stats) s.searches.toDouble()];
  final top = [
    ...views,
    if (showSearches) ...searches,
  ].fold<double>(0, (a, b) => a > b ? a : b);
  final empty = top == 0;
  final (maxY, stepY) = niceScale(top);
  return UsageLineChart(
    height: height,
    maxY: maxY,
    stepY: stepY,
    xLabels: empty
        ? const []
        : [for (final s in stats) dayLabel(s.day, monthly: monthly)],
    series: [
      ChartSeries(
        label: 'การเข้าชม',
        values: empty ? const [] : views,
        color: AppColors.blue,
        primary: true,
      ),
      if (showSearches)
        ChartSeries(
          label: 'การค้นหา',
          values: empty ? const [] : searches,
          color: const Color(0xFF9DBDF2),
        ),
    ],
  );
}
