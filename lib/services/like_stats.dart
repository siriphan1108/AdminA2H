import 'package:flutter/foundation.dart';

import '../models/project.dart';

/// ยอด "กดใจ" (❤) ของแต่ละโครงการจากแอป HomeConnect
///
/// ลูกค้าที่เข้าสู่ระบบในแอปแล้วกดหัวใจ → บันทึกในตาราง favorites ของ Supabase
/// เว็บแอดมินนับยอดด้วย loadLikeStats() (supabase_projects.dart) แล้วเรียก [setAll]
class LikeStats extends ChangeNotifier {
  LikeStats._();
  static final LikeStats instance = LikeStats._();

  /// key = id โครงการใน Supabase (หรือชื่อโครงการ สำหรับข้อมูลในเครื่อง/เทสต์)
  final Map<String, int> _likes = {};

  int likesOf(NewProject p) => _likes[p.id] ?? _likes[p.name] ?? 0;

  bool get hasData => _likes.values.any((v) => v > 0);

  /// การกดใจแต่ละครั้งพร้อมเวลา (ใช้กับกระดิ่งแจ้งเตือน) — ว่างถ้าตารางไม่มีเวลา
  final List<({String projectId, DateTime at})> recent = [];

  void setAll(
    Map<String, int> likesByProjectName, {
    List<({String projectId, DateTime at})> recent = const [],
  }) {
    _likes
      ..clear()
      ..addAll(likesByProjectName);
    this.recent
      ..clear()
      ..addAll(recent);
    notifyListeners();
  }
}
