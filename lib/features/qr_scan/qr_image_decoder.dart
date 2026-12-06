import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:zxing2/qrcode.dart' as zxing;
import 'package:zxing2/zxing2.dart' show DecodeHintType, DecodeHints;

const int maxQrImageBytes = 20 * 1024 * 1024;
const int maxQrImagePixels = 40 * 1000 * 1000;
const int maxQrImageDimension = 2600;

/// Decodes a QR Code from image bytes using the same implementation used by
/// the Web image-upload and drag-and-drop flows.
///
/// Throws [FormatException] for empty, oversized, unsupported, or unreadable
/// images so callers can show a recoverable message.
String decodeQrFromImageBytes(Uint8List bytes) {
  if (bytes.isEmpty) {
    throw const FormatException('The image is empty.');
  }
  if (bytes.length > maxQrImageBytes) {
    throw const FormatException('The image exceeds the 20 MB limit.');
  }

  final decodedImage = img.decodeImage(bytes);
  if (decodedImage == null) {
    throw const FormatException('The image format is not supported.');
  }

  final orientedImage = img.bakeOrientation(decodedImage);
  final sourcePixelCount = orientedImage.width * orientedImage.height;
  if (sourcePixelCount > maxQrImagePixels) {
    throw const FormatException(
      'The image resolution exceeds the processing limit.',
    );
  }

  final maxDimension = orientedImage.width > orientedImage.height
      ? orientedImage.width
      : orientedImage.height;
  final scanImage = maxDimension > maxQrImageDimension
      ? img.copyResize(
          orientedImage,
          width: (orientedImage.width * maxQrImageDimension / maxDimension)
              .round(),
          height: (orientedImage.height * maxQrImageDimension / maxDimension)
              .round(),
        )
      : orientedImage;

  final rgbaBytes = scanImage
      .convert(numChannels: 4)
      .getBytes(order: img.ChannelOrder.rgba);
  final pixels = Int32List(scanImage.width * scanImage.height);

  for (var pixelIndex = 0; pixelIndex < pixels.length; pixelIndex++) {
    final byteIndex = pixelIndex * 4;
    final red = rgbaBytes[byteIndex];
    final green = rgbaBytes[byteIndex + 1];
    final blue = rgbaBytes[byteIndex + 2];
    final alpha = rgbaBytes[byteIndex + 3];
    pixels[pixelIndex] = (alpha << 24) | (red << 16) | (green << 8) | blue;
  }

  final source = zxing.RGBLuminanceSource(
    scanImage.width,
    scanImage.height,
    pixels,
  );
  final bitmap = zxing.BinaryBitmap(zxing.HybridBinarizer(source));
  final hints = DecodeHints()..put(DecodeHintType.tryHarder);
  try {
    return zxing.QRCodeReader().decode(bitmap, hints: hints).text;
  } on Object catch (error) {
    throw FormatException('No readable QR Code was found in the image.', error);
  }
}
