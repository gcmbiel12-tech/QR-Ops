export 'app_installer_stub.dart'
    if (dart.library.js_interop) 'app_installer_web.dart';

/// How QR Ops can be installed on the current device.
enum InstallOption {
  /// Already installed, or not a phone or tablet.
  none,

  /// The browser can install it right away.
  ready,

  /// Only through the browser menu.
  androidMenu,
  iosShare,

  /// Opened inside another app, which cannot install.
  insideApp,
}

abstract interface class AppInstaller {
  InstallOption get option;

  /// Called whenever [option] may have changed.
  set onChanged(void Function()? callback);

  /// Returns whether the person accepted.
  Future<bool> install();
}
