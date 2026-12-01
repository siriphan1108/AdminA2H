import 'package:flutter/material.dart';

import '../services/admin_notifications.dart';
import '../theme/app_colors.dart';

/// การ์ดแจ้งเตือนเด้งที่มุมขวาบน หายเองใน 6 วินาที (กด × หรือกดการ์ดเพื่อปิด)
/// มาหลายเรื่องพร้อมกัน = ซ้อนกันลงมา สูงสุด 3 ใบ
class NoticeToasts {
  NoticeToasts._();

  static final List<OverlayEntry> _shown = [];
  static const _max = 3;

  static void show(BuildContext context, AdminNotice n) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;
    if (_shown.length >= _max) _remove(_shown.first);
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _Toast(
        notice: n,
        index: _shown.indexOf(entry),
        onClose: () => _remove(entry),
      ),
    );
    _shown.add(entry);
    overlay.insert(entry);
    _relayout();
  }

  static void _remove(OverlayEntry e) {
    if (!_shown.remove(e)) return;
    if (e.mounted) e.remove();
    _relayout();
  }

  static void _relayout() {
    for (final e in _shown) {
      if (e.mounted) e.markNeedsBuild();
    }
  }
}

class _Toast extends StatefulWidget {
  const _Toast({
    required this.notice,
    required this.index,
    required this.onClose,
  });

  final AdminNotice notice;
  final int index;
  final VoidCallback onClose;

  @override
  State<_Toast> createState() => _ToastState();
}

class _ToastState extends State<_Toast> with SingleTickerProviderStateMixin {
  late final _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
  )..forward();
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(seconds: 6), _close);
  }

  Future<void> _close() async {
    if (_closing || !mounted) return;
    _closing = true;
    await _ctrl.reverse();
    widget.onClose();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  static (IconData, Color) _look(AdminNoticeKind k) => switch (k) {
    AdminNoticeKind.newUser => (Icons.person_add_alt_1_rounded, AppColors.blue),
    AdminNoticeKind.like => (Icons.favorite_rounded, const Color(0xFFE5484D)),
    AdminNoticeKind.promoEnd => (
      Icons.local_offer_rounded,
      const Color(0xFFB86E00),
    ),
  };

  @override
  Widget build(BuildContext context) {
    final (icon, color) = _look(widget.notice.kind);
    final width = MediaQuery.sizeOf(context).width;
    return AnimatedPositioned(
      duration: const Duration(milliseconds: 200),
      top: 16 + widget.index * 96.0,
      right: 16,
      width: width < 420 ? width - 32 : 360,
      child: SlideTransition(
        position: Tween(
          begin: const Offset(1.1, 0),
          end: Offset.zero,
        ).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic)),
        child: Material(
          color: Colors.white,
          elevation: 10,
          shadowColor: Colors.black26,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: _close,
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border(left: BorderSide(color: color, width: 4)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: color.withValues(alpha: 0.12),
                    child: Icon(icon, size: 19, color: color),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          widget.notice.title,
                          style: const TextStyle(
                            color: AppColors.navy,
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.notice.body,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.navy,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'ปิด',
                    visualDensity: VisualDensity.compact,
                    onPressed: _close,
                    icon: const Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: AppColors.hint,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
