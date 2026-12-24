import 'package:flutter/material.dart';

/// Colors of QR Ops outside the ones that follow the light or dark theme.
abstract final class Brand {
  static const green = Color(0xFF00785A);
  static const deepGreen = Color(0xFF004D3D);
  static const sun = Color(0xFFFFC93C);

  static const gradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [deepGreen, green, Color(0xFF009B72)],
  );
}

/// The symbol of QR Ops: the corner of a QR Code that is also a letter Q.
class QrOpsMark extends StatelessWidget {
  const QrOpsMark({super.key, this.size = 40});

  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(size: Size.square(size), painter: const _MarkPainter()),
  );
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter();

  @override
  void paint(Canvas canvas, Size size) =>
      paintQrOpsMark(canvas, size.shortestSide);

  @override
  bool shouldRepaint(covariant _MarkPainter oldDelegate) => false;
}

/// [corner] is the roundness of the green block and [scale] the size of the
/// drawing in it, as the systems that cut the icon need more room around.
void paintQrOpsMark(
  Canvas canvas,
  double side, {
  double corner = .26,
  double scale = 1,
}) {
  final block = Offset.zero & Size.square(side);
  canvas.drawRRect(
    RRect.fromRectAndRadius(block, Radius.circular(side * corner)),
    Paint()..shader = Brand.gradient.createShader(block),
  );
  canvas.save();
  canvas.translate(side / 2, side / 2);
  canvas.scale(side * scale);
  canvas.translate(-.5, -.5);
  RRect square(double left, double top, double size, double radius) =>
      RRect.fromRectAndRadius(
        Rect.fromLTWH(left, top, size, size),
        Radius.circular(radius),
      );
  final white = Paint()..color = Colors.white;
  canvas.drawDRRect(
    square(.2, .2, .52, .17),
    square(.295, .295, .33, .085),
    white,
  );
  canvas.drawRRect(square(.385, .385, .15, .05), Paint()..color = Brand.sun);
  canvas.drawRRect(square(.685, .685, .125, .042), white);
  canvas.restore();
}
