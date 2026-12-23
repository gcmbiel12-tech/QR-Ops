import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:qr/qr.dart';

import 'qr_frame_painter.dart';
import 'qr_object_frames.dart';
import 'qr_visual_config.dart';

/// Light margin that readers need around the code, in modules.
const qrQuietZoneModules = 4;

/// Where the code (with its margin) and the phrase go in a square of [side].
({Rect code, Rect? label}) qrArtLayout(QrVisualStyle style, double side) {
  final hasLabel = style.label.isNotEmpty;
  Rect square(double left, double top, double size) =>
      Rect.fromLTWH(left * side, top * side, size * side, size * side);
  Rect strip(double left, double top, double width, double height) =>
      Rect.fromLTWH(left * side, top * side, width * side, height * side);

  final (Rect code, Rect? label) = switch (style.frame) {
    QrFrameStyle.none => (square(0, 0, 1), null),
    QrFrameStyle.simple => (square(.11, .11, .78), null),
    QrFrameStyle.text => (
      hasLabel ? square(.15, .035, .70) : square(.15, .15, .70),
      strip(.19, .825, .62, .095),
    ),
    QrFrameStyle.floral ||
    QrFrameStyle.botanical ||
    QrFrameStyle.stars ||
    QrFrameStyle.hearts ||
    QrFrameStyle.confetti => (square(.15, .15, .70), null),
    QrFrameStyle.plaque => (
      hasLabel ? square(.20, .222, .60) : square(.18, .245, .64),
      strip(.17, .829, .66, .085),
    ),
    QrFrameStyle.mug => (
      hasLabel ? square(.15, .245, .56) : square(.13, .27, .60),
      strip(.13, .815, .60, .07),
    ),
    QrFrameStyle.gift => (
      hasLabel ? square(.215, .295, .57) : square(.19, .315, .62),
      strip(.14, .875, .72, .075),
    ),
    QrFrameStyle.house => (
      hasLabel ? square(.23, .335, .54) : square(.21, .35, .58),
      strip(.16, .88, .68, .07),
    ),
    QrFrameStyle.cat => (
      hasLabel ? square(.20, .235, .60) : square(.19, .26, .62),
      strip(.24, .85, .52, .075),
    ),
    QrFrameStyle.polaroid => (
      square(.17, .125, .66),
      strip(.15, .815, .70, .095),
    ),
    QrFrameStyle.christmas => (
      hasLabel ? square(.20, .20, .60) : square(.19, .22, .62),
      strip(.16, .83, .68, .085),
    ),
    QrFrameStyle.wreath => (
      hasLabel ? square(.245, .19, .51) : square(.225, .225, .55),
      strip(.28, .715, .44, .075),
    ),
    QrFrameStyle.party => (
      hasLabel ? square(.20, .20, .60) : square(.19, .21, .62),
      strip(.22, .835, .56, .085),
    ),
    QrFrameStyle.sticker => (
      hasLabel ? square(.215, .17, .57) : square(.20, .20, .60),
      strip(.24, .765, .52, .08),
    ),
  };
  return (code: code, label: hasLabel ? label : null);
}

/// Paints the whole composition. The screen and the exported files share this,
/// so what the user sees is what is saved.
void paintQrArt(
  Canvas canvas,
  double side,
  QrImage image,
  QrVisualStyle style,
) {
  final bounds = Offset.zero & Size.square(side);
  canvas.save();
  canvas.clipRect(bounds);
  canvas.drawRect(
    bounds,
    Paint()
      ..color = style.background
      ..isAntiAlias = false,
  );
  final layout = qrArtLayout(style, side);
  if (style.frame.isObject) {
    paintQrObject(canvas, side, style);
    // The code always sits on its own light card, away from the drawing.
    canvas.drawRRect(
      RRect.fromRectAndRadius(layout.code, Radius.circular(side * .025)),
      Paint()..color = style.background,
    );
  } else {
    paintQrFrame(canvas, Size.square(side), style.frame, style.foreground);
  }
  _paintCode(canvas, layout.code, image, style);
  if (layout.label case final rect?) _paintLabel(canvas, rect, style);
  canvas.restore();
}

void _paintCode(Canvas canvas, Rect box, QrImage image, QrVisualStyle style) {
  final count = image.moduleCount;
  final module = box.width / (count + qrQuietZoneModules * 2);
  final origin = box.topLeft + Offset(module, module) * 4;
  final ink = Paint()..color = style.foreground;
  if (style.usesGradient) {
    ink.shader = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [style.foreground, style.accentColor],
    ).createShader(box);
  }

  if (style.modules == QrModuleShape.square &&
      style.eyes == QrEyeShape.square &&
      style.accent == null) {
    ink.isAntiAlias = false;
    for (var row = 0; row < count; row++) {
      for (var column = 0; column < count; column++) {
        if (!image.isDark(row, column)) continue;
        canvas.drawRect(
          Rect.fromLTRB(
            origin.dx + column * module,
            origin.dy + row * module,
            origin.dx + (column + 1) * module,
            origin.dy + (row + 1) * module,
          ),
          ink,
        );
      }
    }
    return;
  }

  bool isEye(int row, int column) =>
      row < 7 && (column < 7 || column >= count - 7) ||
      row >= count - 7 && column < 7;
  bool dark(int row, int column) =>
      row >= 0 &&
      column >= 0 &&
      row < count &&
      column < count &&
      !isEye(row, column) &&
      image.isDark(row, column);

  final path = Path();
  for (var row = 0; row < count; row++) {
    for (var column = 0; column < count; column++) {
      if (!dark(row, column)) continue;
      final cell = Rect.fromLTWH(
        origin.dx + column * module,
        origin.dy + row * module,
        module,
        module,
      );
      switch (style.modules) {
        case QrModuleShape.square:
          path.addRect(cell);
        case QrModuleShape.dots:
          path.addOval(cell.deflate(module * .04));
        case QrModuleShape.hearts:
          addHeart(path, cell.center, module * 1.12);
        case QrModuleShape.sparkles:
          _addSparkle(path, cell.center, module * .62);
        case QrModuleShape.rounded:
          final up = dark(row - 1, column);
          final down = dark(row + 1, column);
          final left = dark(row, column - 1);
          final right = dark(row, column + 1);
          final round = Radius.circular(module * .5);
          Radius corner(bool a, bool b) => a || b ? Radius.zero : round;
          // Neighbors overlap a little so no hairline shows between them.
          final overlap = module * .03;
          path.addRRect(
            RRect.fromLTRBAndCorners(
              cell.left - (left ? overlap : 0),
              cell.top - (up ? overlap : 0),
              cell.right + (right ? overlap : 0),
              cell.bottom + (down ? overlap : 0),
              topLeft: corner(up, left),
              topRight: corner(up, right),
              bottomLeft: corner(down, left),
              bottomRight: corner(down, right),
            ),
          );
      }
    }
  }
  canvas.drawPath(path, ink);

  final pupil = Paint()..color = style.pupilColor;
  for (final (row, column) in [(0, 0), (0, count - 7), (count - 7, 0)]) {
    final rect = Rect.fromLTWH(
      origin.dx + column * module,
      origin.dy + row * module,
      module * 7,
      module * 7,
    );
    canvas.drawDRRect(
      _eyeShape(rect, style.eyes, module * 2.1),
      _eyeShape(rect.deflate(module), style.eyes, module * 1.3),
      ink,
    );
    canvas.drawRRect(
      _eyeShape(rect.deflate(module * 2), style.eyes, module * .9),
      pupil,
    );
  }
}

RRect _eyeShape(Rect rect, QrEyeShape shape, double radius) => switch (shape) {
  QrEyeShape.square => RRect.fromRectAndRadius(rect, Radius.zero),
  QrEyeShape.rounded => RRect.fromRectAndRadius(rect, Radius.circular(radius)),
  QrEyeShape.circle => RRect.fromRectAndRadius(
    rect,
    Radius.circular(rect.width / 2),
  ),
  QrEyeShape.leaf => RRect.fromRectAndCorners(
    rect,
    topLeft: Radius.circular(rect.width * .42),
    bottomRight: Radius.circular(rect.width * .42),
  ),
};

void _addSparkle(Path path, Offset center, double radius) {
  const waist = .52;
  for (var i = 0; i < 8; i++) {
    final reach = i.isEven ? radius : radius * waist * math.sqrt2;
    final angle = i * math.pi / 4;
    final point = center + Offset(math.cos(angle), math.sin(angle)) * reach;
    i == 0 ? path.moveTo(point.dx, point.dy) : path.lineTo(point.dx, point.dy);
  }
  path.close();
}

void _paintLabel(Canvas canvas, Rect rect, QrVisualStyle style) {
  TextPainter layout(double size) => TextPainter(
    text: TextSpan(
      text: style.label,
      style: TextStyle(
        color: labelColor(style),
        fontFamily: 'Roboto',
        fontSize: size,
        height: 1.1,
        fontWeight: FontWeight.w700,
        letterSpacing: size * .01,
      ),
    ),
    textAlign: TextAlign.center,
    maxLines: 1,
    textDirection: TextDirection.ltr,
  )..layout();

  var size = rect.height * .72;
  var painter = layout(size);
  // Long phrases shrink instead of being cut.
  final scale = math.min(rect.width / painter.width, 1.0);
  if (scale < 1) {
    painter.dispose();
    size *= scale * .99;
    painter = layout(size);
  }
  painter
    ..paint(canvas, rect.center - Offset(painter.width / 2, painter.height / 2))
    ..dispose();
}

/// Paints [style] around [image] at the size of the canvas.
class QrArtPainter extends CustomPainter {
  const QrArtPainter({required this.image, required this.style});

  final QrImage image;
  final QrVisualStyle style;

  @override
  void paint(Canvas canvas, Size size) =>
      paintQrArt(canvas, size.shortestSide, image, style);

  @override
  bool shouldRepaint(covariant QrArtPainter oldDelegate) =>
      !identical(oldDelegate.image, image) || oldDelegate.style != style;
}
