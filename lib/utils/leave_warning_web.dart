import 'dart:js_interop';

import 'package:web/web.dart' as web;

bool Function()? _shouldWarn;
bool _registered = false;

/// เตือนก่อนปิดแท็บ/รีเฟรช เมื่อ [shouldWarn] คืน true
/// (ข้อความในกล่องเบราว์เซอร์เป็นของเบราว์เซอร์เอง เปลี่ยนไม่ได้)
void setLeaveWarning(bool Function()? shouldWarn) {
  _shouldWarn = shouldWarn;
  if (_registered) return;
  _registered = true;
  web.window.addEventListener(
    'beforeunload',
    ((web.BeforeUnloadEvent e) {
      if (_shouldWarn?.call() ?? false) {
        e.preventDefault();
        e.returnValue = '';
      }
    }).toJS,
  );
}
