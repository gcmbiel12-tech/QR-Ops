import 'app_installer.dart';

AppInstaller createAppInstaller() => const _NoInstaller();

class _NoInstaller implements AppInstaller {
  const _NoInstaller();

  @override
  InstallOption get option => InstallOption.none;

  @override
  set onChanged(void Function()? callback) {}

  @override
  Future<bool> install() async => false;
}
