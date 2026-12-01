import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/admin_notifications.dart';
import '../theme/app_colors.dart';

/// Top banner: title on the left, faded building photo on the right,
/// notification bell and the admin account menu.
class DashboardHeader extends StatelessWidget {
  const DashboardHeader({
    super.key,
    required this.title,
    required this.subtitle,
    required this.username,
    required this.onLogout,
    this.onMenu,
    this.compact = false,
    this.icon,
  });

  /// ไอคอนหน้าหัวข้อ (เช่น รูปเฟืองในหน้าตั้งค่า)
  final IconData? icon;

  /// แบบย่อ: ไม่มีรูปตึก ความสูงพอดีกับหัวข้อ
  final bool compact;

  final String title;
  final String subtitle;
  final String username;
  final VoidCallback onLogout;

  /// Shown as a hamburger button when the sidebar is collapsed into a drawer.
  final VoidCallback? onMenu;

  @override
  Widget build(BuildContext context) {
    // กด Enter/Tab ในฟอร์ม ห้ามโฟกัสวิ่งมาที่ปุ่มบนหัว (กดด้วยเมาส์ได้ตามปกติ)
    return ExcludeFocusTraversal(child: _build(context));
  }

  Widget _build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final showPhoto = !compact && constraints.maxWidth >= 640;
        return SizedBox(
          height: compact ? (subtitle.isEmpty ? 64 : 84) : 150,
          child: Stack(
            children: [
              if (showPhoto)
                Positioned(
                  top: 0,
                  bottom: 0,
                  right: 0,
                  width: constraints.maxWidth * 0.58,
                  // Only the right corners are clipped; the left side fades
                  // out completely (no clip edge there, so no visible seam).
                  child: ClipRRect(
                    borderRadius: const BorderRadius.horizontal(
                      right: Radius.circular(18),
                    ),
                    child: const _FadedPhoto(),
                  ),
                ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (onMenu != null) ...[
                    IconButton(
                      onPressed: onMenu,
                      icon: const Icon(
                        Icons.menu_rounded,
                        color: AppColors.navy,
                      ),
                      tooltip: 'เมนู',
                    ),
                    const SizedBox(width: 4),
                  ],
                  if (icon != null) ...[
                    Padding(
                      padding: EdgeInsets.only(top: compact ? 6 : 16),
                      child: Icon(icon, size: 46, color: AppColors.blue),
                    ),
                    const SizedBox(width: 14),
                  ],
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(top: compact ? 6 : 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: const TextStyle(
                              color: AppColors.navy,
                              fontSize: 26,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (subtitle.isNotEmpty) const SizedBox(height: 2),
                          if (subtitle.isNotEmpty)
                            Text(
                              subtitle,
                              style: const TextStyle(
                                color: AppColors.primary,
                                fontSize: 14,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const _NotificationBell(),
                  const SizedBox(width: 10),
                  _AccountChip(username: username, onLogout: onLogout),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

/// กล่องพื้นหลังของหน้า (ใส่ใน DashboardPage) — รูปตึกใช้หาตำแหน่ง
/// เพื่อวาดสีจางให้ตรงกับไล่สีของพื้นหลังทุกจุด
final pageBackgroundKey = GlobalKey(debugLabel: 'pageBackground');

/// Building photo that fades smoothly into the page on the left and bottom.
///
/// ไม่ใช้ ShaderMask (ขอบ layer ทำให้เห็นเส้นบางบนบางจอ) แต่วาด "สีพื้นหลังของหน้า"
/// ทับรูปแบบไล่ความทึบ โดยใช้ไล่สีเดียวกับพื้นหลังและวางตำแหน่งตรงกัน
/// ขอบซ้าย/ล่างของรูปอยู่ในส่วนที่ทับทึบ 100% จึงไม่เห็นขอบรูปเลย
class _FadedPhoto extends StatefulWidget {
  const _FadedPhoto();

  @override
  State<_FadedPhoto> createState() => _FadedPhotoState();
}

class _FadedPhotoState extends State<_FadedPhoto> {
  final _selfKey = GlobalKey();

  static const _imageLeftInset = 0.06; // สัดส่วนความกว้าง
  static const _imageBottomInset = 14.0; // px

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      key: _selfKey,
      builder: (context, c) {
        return Stack(
          fit: StackFit.expand,
          children: [
            Positioned(
              left: c.maxWidth * _imageLeftInset,
              top: 0,
              right: 0,
              bottom: _imageBottomInset,
              child: Image.asset(
                'assets/images/login_bg.jpg',
                fit: BoxFit.cover,
                alignment: const Alignment(0.05, 0.25),
                filterQuality: FilterQuality.high,
                errorBuilder: (_, _, _) => const SizedBox(),
              ),
            ),
            CustomPaint(
              painter: _PageFadePainter(
                selfKey: _selfKey,
                leftSolid: _imageLeftInset + 0.08,
                bottomSolidFrom:
                    (c.maxHeight - _imageBottomInset - 2) / c.maxHeight,
              ),
            ),
          ],
        );
      },
    );
  }
}

class _PageFadePainter extends CustomPainter {
  _PageFadePainter({
    required this.selfKey,
    required this.leftSolid,
    required this.bottomSolidFrom,
  });

  final GlobalKey selfKey;
  final double leftSolid;
  final double bottomSolidFrom;

  /// ตำแหน่งของพื้นหลังหน้า เทียบกับกล่องนี้
  Rect _pageRect(Size size) {
    final page = pageBackgroundKey.currentContext?.findRenderObject();
    final me = selfKey.currentContext?.findRenderObject();
    if (page is RenderBox && me is RenderBox && page.attached && me.attached) {
      final topLeft = me.globalToLocal(page.localToGlobal(Offset.zero));
      return topLeft & page.size;
    }
    return Offset.zero & size;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final bg = Paint()
      ..shader = AppColors.pageGradient.createShader(_pageRect(size));

    void fade(Gradient alpha) {
      canvas.saveLayer(rect, Paint());
      canvas.drawRect(rect, bg);
      canvas.drawRect(
        rect,
        Paint()
          ..blendMode = BlendMode.dstIn
          ..shader = alpha.createShader(rect),
      );
      canvas.restore();
    }

    // ซ้าย: ทึบ 100% เลยขอบรูปไปก่อน แล้วค่อยจางออก
    fade(
      LinearGradient(
        colors: const [
          Color(0xFF000000),
          Color(0xFF000000),
          Color(0x66000000),
          Color(0x00000000),
        ],
        stops: [0, leftSolid, 0.42, 0.66],
      ),
    );
    // ล่าง: จางลงจนทึบ 100% ก่อนถึงขอบล่างของรูป
    fade(
      LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: const [
          Color(0x00000000),
          Color(0x00000000),
          Color(0xFF000000),
          Color(0xFF000000),
        ],
        stops: [0, 0.55, bottomSolidFrom, 1],
      ),
    );
  }

  @override
  bool shouldRepaint(_PageFadePainter old) => true;
}

/// กระดิ่ง: ตัวเลข = แจ้งเตือนที่ยังไม่อ่าน กดแล้วเปิดรายการ (และถือว่าอ่านแล้ว)
class _NotificationBell extends StatelessWidget {
  const _NotificationBell();

  Future<void> _open(BuildContext context) async {
    final store = AdminNotifications.instance;
    final box = context.findRenderObject() as RenderBox?;
    final screen = MediaQuery.sizeOf(context);
    final pos = box?.localToGlobal(Offset.zero) ?? Offset.zero;
    final width = math.min(380.0, screen.width - 24);
    // ชิดขอบขวาของกระดิ่ง แต่ไม่ล้นจอ
    final left = (pos.dx + (box?.size.width ?? 0) - width).clamp(
      12.0,
      screen.width - width - 12,
    );
    final top = pos.dy + (box?.size.height ?? 0) + 8;
    // จำว่ารายการไหน "ใหม่" ตอนเปิด แล้วค่อยทำเป็นอ่านแล้ว
    final unread = {
      for (final n in store.items)
        if (store.isUnread(n)) n.key,
    };
    store.markAllRead();
    await showDialog<void>(
      context: context,
      barrierColor: Colors.black12,
      builder: (ctx) => Stack(
        children: [
          Positioned(
            left: left,
            top: top,
            width: width,
            child: _NotificationPanel(unread: unread),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = AdminNotifications.instance;
    store.load();
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.9),
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: AppColors.navy.withValues(alpha: 0.1),
            blurRadius: 10,
          ),
        ],
      ),
      child: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final count = store.unreadCount;
          return IconButton(
            tooltip: 'การแจ้งเตือน',
            onPressed: () => _open(context),
            icon: Badge(
              isLabelVisible: count > 0,
              label: Text(count > 9 ? '9+' : '$count'),
              child: const Icon(
                Icons.notifications_rounded,
                color: AppColors.primary,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _NotificationPanel extends StatelessWidget {
  const _NotificationPanel({required this.unread});

  /// key ของรายการที่ยังไม่อ่านตอนเปิด (แสดงจุดสีฟ้า)
  final Set<String> unread;

  static (IconData, Color) _look(AdminNoticeKind k) => switch (k) {
    AdminNoticeKind.newUser => (Icons.person_add_alt_1_rounded, AppColors.blue),
    AdminNoticeKind.like => (Icons.favorite_rounded, const Color(0xFFE5484D)),
    AdminNoticeKind.promoEnd => (
      Icons.local_offer_rounded,
      const Color(0xFFB86E00),
    ),
  };

  static String _ago(DateTime t) {
    final d = DateTime.now().difference(t);
    if (d.isNegative || d.inMinutes < 1) return 'เมื่อสักครู่';
    if (d.inHours < 1) return '${d.inMinutes} นาทีที่แล้ว';
    if (d.inDays < 1) return '${d.inHours} ชั่วโมงที่แล้ว';
    if (d.inDays == 1) return 'เมื่อวาน';
    return '${d.inDays} วันที่แล้ว';
  }

  @override
  Widget build(BuildContext context) {
    final items = AdminNotifications.instance.items;
    return Material(
      color: Colors.white,
      elevation: 10,
      shadowColor: Colors.black26,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.7,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(18, 16, 18, 10),
              child: Text(
                'การแจ้งเตือน',
                style: TextStyle(
                  color: AppColors.navy,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const Divider(height: 1),
            if (items.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 36, horizontal: 18),
                child: Column(
                  children: [
                    Icon(
                      Icons.notifications_none_rounded,
                      size: 40,
                      color: AppColors.hint,
                    ),
                    SizedBox(height: 8),
                    Text(
                      'ยังไม่มีการแจ้งเตือน',
                      style: TextStyle(color: AppColors.hint),
                    ),
                  ],
                ),
              )
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  itemCount: items.length,
                  separatorBuilder: (_, _) =>
                      const Divider(height: 1, indent: 64),
                  itemBuilder: (context, i) {
                    final n = items[i];
                    final (icon, color) = _look(n.kind);
                    final isNew = unread.contains(n.key);
                    return Container(
                      color: isNew ? const Color(0xFFF2F7FF) : null,
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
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
                              children: [
                                Text(
                                  n.title,
                                  style: const TextStyle(
                                    color: AppColors.navy,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  n.body,
                                  style: const TextStyle(
                                    color: AppColors.navy,
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  n.kind == AdminNoticeKind.promoEnd
                                      ? 'แจ้งล่วงหน้า 7 วัน'
                                      : _ago(n.at),
                                  style: const TextStyle(
                                    color: AppColors.hint,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (isNew)
                            Container(
                              margin: const EdgeInsets.only(top: 6, left: 6),
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: AppColors.blue,
                                shape: BoxShape.circle,
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            const Divider(height: 1),
            const Padding(
              padding: EdgeInsets.fromLTRB(18, 10, 18, 12),
              child: Text(
                'เปิด/ปิดแต่ละประเภทได้ที่ ตั้งค่าระบบ › การแจ้งเตือน',
                style: TextStyle(color: AppColors.hint, fontSize: 11.5),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AccountChip extends StatelessWidget {
  const _AccountChip({required this.username, required this.onLogout});
  final String username;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: 'บัญชีผู้ใช้',
      offset: const Offset(0, 54),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      onSelected: (v) {
        if (v == 'logout') onLogout();
      },
      itemBuilder: (_) => const [
        PopupMenuItem(
          value: 'logout',
          child: Row(
            children: [
              Icon(Icons.logout_rounded, size: 20, color: AppColors.navy),
              SizedBox(width: 10),
              Text('ออกจากระบบ'),
            ],
          ),
        ),
      ],
      child: Container(
        padding: const EdgeInsets.fromLTRB(6, 6, 10, 6),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.95),
          borderRadius: BorderRadius.circular(30),
          boxShadow: [
            BoxShadow(
              color: AppColors.navy.withValues(alpha: 0.1),
              blurRadius: 10,
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircleAvatar(
              radius: 18,
              backgroundColor: AppColors.navy,
              child: Icon(Icons.person_rounded, color: Colors.white, size: 22),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  username,
                  style: const TextStyle(
                    color: AppColors.navy,
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                    height: 1.2,
                  ),
                ),
                const Text(
                  'A2 Property',
                  style: TextStyle(
                    color: AppColors.hint,
                    fontSize: 11,
                    height: 1.2,
                  ),
                ),
              ],
            ),
            const SizedBox(width: 4),
            const Icon(
              Icons.keyboard_arrow_down_rounded,
              color: AppColors.navy,
            ),
          ],
        ),
      ),
    );
  }
}
