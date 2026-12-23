import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:qr/qr.dart' as qr;

import 'qr_art_painter.dart';
import 'qr_visual_config.dart';

class QrCodePreview extends StatelessWidget {
  const QrCodePreview({
    super.key,
    required this.image,
    this.size = 280,
    this.style = const QrVisualStyle(),
    this.logoBytes,
    this.logoFraction = 0.12,
  });

  final qr.QrImage image;
  final double size;
  final QrVisualStyle style;
  final Uint8List? logoBytes;
  final double logoFraction;

  @override
  Widget build(BuildContext context) {
    final code = qrArtLayout(style, size).code;
    final logoSide =
        code.width *
        image.moduleCount /
        (image.moduleCount + qrQuietZoneModules * 2) *
        logoFraction.clamp(0.08, 0.14);

    return Semantics(
      label: 'Prévia do QR Code',
      child: SizedBox.square(
        dimension: size,
        child: Stack(
          children: [
            RepaintBoundary(
              child: CustomPaint(
                key: const ValueKey('qr-preview'),
                size: Size.square(size),
                painter: QrArtPainter(image: image, style: style),
              ),
            ),
            if (logoBytes case final logoBytes?)
              Positioned.fromRect(
                rect: Rect.fromCenter(
                  center: code.center,
                  width: logoSide * 1.28,
                  height: logoSide * 1.28,
                ),
                child: Container(
                  padding: EdgeInsets.all(logoSide * 0.14),
                  decoration: BoxDecoration(
                    color: style.background,
                    borderRadius: BorderRadius.circular(logoSide * 0.1),
                  ),
                  child: Image.memory(logoBytes, fit: BoxFit.contain),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
