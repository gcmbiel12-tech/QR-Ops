import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Saves a file where the user can find it: the browser's downloads, or the
/// Downloads folder. [FileSaver.saveFile] alone would use a hidden app folder
/// on Android.
Future<void> saveUserFile({
  required String name,
  required Uint8List bytes,
  required String extension,
  required String mimeType,
}) async {
  final saver = FileSaver.instance;
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
    await saver.saveFile(
      name: name,
      bytes: bytes,
      fileExtension: extension,
      mimeType: MimeType.custom,
      customMimeType: mimeType,
    );
    return;
  }
  try {
    await saver.saveToDownloads(
      name: name,
      bytes: bytes,
      fileExtension: extension,
      mimeType: MimeType.custom,
      customMimeType: mimeType,
    );
  } on PlatformException {
    // Android 9 and older need a permission for Downloads; let the user pick.
    final path = await saver.saveAs(
      name: name,
      bytes: bytes,
      fileExtension: extension,
      mimeType: MimeType.custom,
      customMimeType: mimeType,
    );
    if (path == null) throw StateError('Saving was cancelled.');
  }
}
