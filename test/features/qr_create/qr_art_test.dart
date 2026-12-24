import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:qr/qr.dart';
import 'package:qr_ops/features/qr_create/qr_png_exporter.dart';
import 'package:qr_ops/features/qr_create/qr_visual_config.dart';
import 'package:zxing2/qrcode.dart';

/// Decodes the final pixels like a phone would, or returns null.
Future<String?> readPng(Uint8List png) async {
  final codec = await ui.instantiateImageCodec(png);
  final image = (await codec.getNextFrame()).image;
  final data = (await image.toByteData())!;
  final pixels = Int32List(image.width * image.height);
  for (var i = 0; i < pixels.length; i++) {
    pixels[i] =
        0xFF000000 |
        data.getUint8(i * 4) << 16 |
        data.getUint8(i * 4 + 1) << 8 |
        data.getUint8(i * 4 + 2);
  }
  final source = RGBLuminanceSource(image.width, image.height, pixels);
  image.dispose();
  codec.dispose();
  try {
    return QRCodeReader().decode(BinaryBitmap(HybridBinarizer(source))).text;
  } on Object {
    return null;
  }
}

QrImage encode(String content) => QrImage(
  QrCode(
    payload: QrPayload.fromString(content),
    errorCorrectLevel: QrErrorCorrectLevel.high,
  ),
);

void main() {
  const exporter = QrPngExporter();
  const wifi = 'WIFI:T:WPA;S:Casa da Ana 5G;P:uma-senha-bem-grande-2026;;';

  // Draws and decodes 176 images, which takes a while on a busy computer.
  const slow = Timeout(Duration(minutes: 2));

  test(
    'every ready-made style can be read, even in small files',
    timeout: slow,
    () async {
      for (final content in ['https://exemplo.com', wifi]) {
        final image = encode(content);
        for (final model in QrVisualLibrary.models) {
          for (final style in [
            model.style,
            model.style.copyWith(callToAction: ''),
          ]) {
            for (final dimension in [512, 1024]) {
              final png = await exporter.export(
                image,
                dimension: dimension,
                style: style,
              );
              expect(
                await readPng(png),
                content,
                reason: '${model.name}, $dimension px, "${style.label}"',
              );
            }
          }
        }
      }
    },
  );

  test(
    'every combination of dots and corners can be read',
    timeout: slow,
    () async {
      final image = encode(wifi);
      for (final modules in QrModuleShape.values) {
        for (final eyes in QrEyeShape.values) {
          for (final gradient in [false, true]) {
            final png = await exporter.export(
              image,
              dimension: 512,
              style: QrVisualLibrary.model('creator-gradient').style
                  .copyWith(modules: modules, eyes: eyes, gradient: gradient),
            );
            expect(
              await readPng(png),
              wifi,
              reason: '${modules.label} + ${eyes.label}',
            );
          }
        }
      }
    },
  );

  test('a pale accent never colors the code itself', () {
    const style = QrVisualStyle(accent: ui.Color(0xFFFFE08A), gradient: true);
    expect(style.usesGradient, isFalse);
    expect(style.pupilColor, style.foreground);
  });

  test('styles saved before the new shapes still open', () {
    final style = QrVisualStyle.decode(
      '{"foreground":4279383130,"background":4294967295,"frame":"stars","call_to_action":""}',
    );
    expect(style.frame, QrFrameStyle.stars);
    expect(style.modules, QrModuleShape.square);
    expect(style.accent, isNull);
    for (final model in QrVisualLibrary.models) {
      expect(QrVisualStyle.decode(model.style.encode()), model.style);
    }
  });
}
