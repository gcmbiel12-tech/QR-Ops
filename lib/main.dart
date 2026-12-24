import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'app/qr_ops_bootstrap.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'Rubik',
    ], await rootBundle.loadString('assets/fonts/OFL.txt'));
  });
  runApp(const QrOpsBootstrap());
}
