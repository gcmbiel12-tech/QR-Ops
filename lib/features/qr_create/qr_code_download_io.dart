import 'dart:typed_data';

import '../shared/save_user_file.dart';

Future<void> downloadQrCodePng(Uint8List bytes, {required String filename}) =>
    _save(bytes, filename, 'png', 'image/png');

Future<void> downloadQrCodePdf(Uint8List bytes, {required String filename}) =>
    _save(bytes, filename, 'pdf', 'application/pdf');

Future<void> _save(
  Uint8List bytes,
  String filename,
  String extension,
  String mimeType,
) => saveUserFile(
  name: filename.endsWith('.$extension')
      ? filename.substring(0, filename.length - extension.length - 1)
      : filename,
  bytes: bytes,
  extension: extension,
  mimeType: mimeType,
);
