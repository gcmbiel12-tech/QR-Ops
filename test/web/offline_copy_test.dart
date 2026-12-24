import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final worker = File('web/qr_ops_sw.js').readAsStringSync();

  test('the offline copy has the same reader versions the app uses', () {
    final ocr = File('web/qr_ops_ocr.js').readAsStringSync();
    final pdf = RegExp(r"pdfJsBase = '([^']+)'").firstMatch(ocr)!.group(1)!;
    final jsQr = RegExp(r"jsQrUrl = '([^']+)'").firstMatch(ocr)!.group(1)!;
    expect(worker, contains("'${pdf}pdf.min.mjs'"));
    expect(worker, contains("'${pdf}pdf.worker.min.mjs'"));
    expect(worker, contains("'$jsQr'"));

    // The barcode reader comes from the mobile_scanner package.
    final config = jsonDecode(
      File('.dart_tool/package_config.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final root = (config['packages'] as List)
        .cast<Map<String, dynamic>>()
        .firstWhere((package) => package['name'] == 'mobile_scanner');
    final sources = Directory.fromUri(
      Uri.parse('${root['rootUri']}/lib/src/web/'),
    ).listSync(recursive: true).whereType<File>();
    final version = sources
        .map((file) => file.readAsStringSync())
        .map(RegExp(r"zxingWasmVersion = '([\d.]+)'").firstMatch)
        .nonNulls
        .first
        .group(1);
    expect('zxing-wasm@$version/'.allMatches(worker), hasLength(2));
  });

  test("Flutter's worker is not registered over the offline one", () {
    final bootstrap = File('web/flutter_bootstrap.js').readAsStringSync();
    expect(bootstrap, contains('_flutter.loader.load();'));
    expect(bootstrap, isNot(contains('serviceWorkerSettings')));
    expect(
      File('web/index.html').readAsStringSync(),
      contains('qr_ops_offline.js'),
    );
  });
}
