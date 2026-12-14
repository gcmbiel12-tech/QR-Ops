import 'dart:typed_data';

export 'ocr_pdf_stub.dart' if (dart.library.js_interop) 'ocr_pdf_web.dart';

const int maxOcrPdfBytes = 100 * 1024 * 1024;

typedef OcrRecognizePdf = Future<String> Function(Uint8List pdfBytes);
