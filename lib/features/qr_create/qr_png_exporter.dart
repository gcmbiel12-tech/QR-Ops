import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:qr/qr.dart';

import 'qr_art_painter.dart';
import 'qr_visual_config.dart';

/// Paints the QR Code directly at the requested PNG dimensions (never upscales
/// a small raster).
class QrPngExporter {
  const QrPngExporter();

  static const quietZoneModules = qrQuietZoneModules;
  static const pixelsPerModule = 8;

  Future<Uint8List> export(
    QrImage qrImage, {
    int? dimension,
    QrVisualStyle style = const QrVisualStyle(),
    Uint8List? logoBytes,
    double logoFraction = 0.12,
  }) async {
    if (dimension != null &&
        !const [256, 512, 1024, 2048].contains(dimension)) {
      throw ArgumentError.value(
        dimension,
        'dimension',
        'Resolução não suportada.',
      );
    }
    if (contrastRatio(style.foreground, style.background) < 4.5) {
      throw ArgumentError('Use cores com contraste de pelo menos 4,5:1.');
    }
    final moduleTotal = qrImage.moduleCount + qrQuietZoneModules * 2;
    final outputDimension = dimension ?? moduleTotal * pixelsPerModule;
    final side = outputDimension.toDouble();
    final logo = logoBytes == null ? null : await _decode(logoBytes);

    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    paintQrArt(canvas, side, qrImage, style);
    if (logo != null) {
      final code = qrArtLayout(style, side).code;
      final logoSide =
          code.width *
          qrImage.moduleCount /
          moduleTotal *
          logoFraction.clamp(0.08, 0.14);
      final protectionSide = logoSide * 1.28;
      canvas.drawRRect(
        ui.RRect.fromRectAndRadius(
          ui.Rect.fromCenter(
            center: code.center,
            width: protectionSide,
            height: protectionSide,
          ),
          ui.Radius.circular(protectionSide * 0.08),
        ),
        ui.Paint()..color = style.background,
      );
      final sourceSide = logo.width < logo.height
          ? logo.width.toDouble()
          : logo.height.toDouble();
      canvas.drawImageRect(
        logo,
        ui.Rect.fromLTWH(
          (logo.width - sourceSide) / 2,
          (logo.height - sourceSide) / 2,
          sourceSide,
          sourceSide,
        ),
        ui.Rect.fromCenter(
          center: code.center,
          width: logoSide,
          height: logoSide,
        ),
        ui.Paint()..filterQuality = ui.FilterQuality.high,
      );
    }

    final picture = recorder.endRecording();
    final image = await picture.toImage(outputDimension, outputDimension);
    try {
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      if (png == null) throw StateError('Não foi possível codificar o PNG.');
      return png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes);
    } finally {
      image.dispose();
      picture.dispose();
      logo?.dispose();
    }
  }

  Future<ui.Image> _decode(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes);
    try {
      return (await codec.getNextFrame()).image;
    } finally {
      codec.dispose();
    }
  }
}
