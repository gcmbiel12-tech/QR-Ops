import 'dart:js_interop';

import 'app_installer.dart';

@JS('qrOpsInstallState')
external JSString _installState();

@JS('qrOpsOnInstallChange')
external void _onInstallChange(JSFunction callback);

@JS('qrOpsInstall')
external JSPromise<JSBoolean> _install();

AppInstaller createAppInstaller() => _WebInstaller();

class _WebInstaller implements AppInstaller {
  @override
  InstallOption get option {
    try {
      return switch (_installState().toDart) {
        'ready' => InstallOption.ready,
        'android' => InstallOption.androidMenu,
        'ios' => InstallOption.iosShare,
        'inside-app' => InstallOption.insideApp,
        _ => InstallOption.none,
      };
    } on Object {
      // The suggestion is optional: without the script, it is not shown.
      return InstallOption.none;
    }
  }

  @override
  set onChanged(void Function()? callback) {
    try {
      _onInstallChange((() => callback?.call()).toJS);
    } on Object {
      // Same as above.
    }
  }

  @override
  Future<bool> install() async => (await _install().toDart).toDart;
}
