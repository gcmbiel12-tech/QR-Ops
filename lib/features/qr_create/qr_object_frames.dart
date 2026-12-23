import 'dart:math' as math;

import 'package:flutter/painting.dart';

import 'qr_visual_config.dart';

/// The phrase is written on the drawing in some frames and on the light
/// background in others.
Color labelColor(QrVisualStyle style) => switch (style.frame) {
  QrFrameStyle.mug ||
  QrFrameStyle.gift ||
  QrFrameStyle.cat ||
  QrFrameStyle.sticker => _readableOn(style.accentColor),
  _ => style.foreground,
};

Color _readableOn(Color color) =>
    contrastRatio(const Color(0xFFFFFFFF), color) >= 3
    ? const Color(0xFFFFFFFF)
    : const Color(0xFF1F1A17);

/// Draws the frames shaped like objects, in a square of [s] pixels.
void paintQrObject(Canvas canvas, double s, QrVisualStyle style) {
  final accent = style.accentColor;
  final ink = style.foreground;
  final tint = Color.lerp(style.background, accent, .16)!;
  final deep = Color.lerp(accent, const Color(0xFF000000), .22)!;
  final pale = Color.lerp(accent, const Color(0xFFFFFFFF), .45)!;
  Paint fill(Color color) => Paint()..color = color;
  Paint line(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..strokeWidth = width * s;
  Offset at(double x, double y) => Offset(x * s, y * s);
  RRect box(double l, double t, double r, double b, double radius) =>
      RRect.fromLTRBR(l * s, t * s, r * s, b * s, Radius.circular(radius * s));
  Path polygon(List<Offset> points) => Path()..addPolygon(points, true);

  switch (style.frame) {
    case QrFrameStyle.plaque:
      canvas.drawPath(
        Path()
          ..moveTo(.17 * s, .19 * s)
          ..lineTo(.5 * s, .045 * s)
          ..lineTo(.83 * s, .19 * s),
        line(deep, .011),
      );
      canvas.drawCircle(at(.5, .045), .022 * s, fill(ink));
      canvas.drawRRect(box(.07, .165, .93, .965, .05), fill(accent));
      canvas.drawRRect(box(.095, .19, .905, .94, .035), fill(tint));
      canvas.drawRRect(box(.112, .207, .888, .923, .025), line(accent, .004));
      for (final x in [.17, .83]) {
        canvas.drawCircle(at(x, .178), .012 * s, fill(ink));
      }
      if (style.label.isNotEmpty) {
        for (final (x, flip) in [(.135, false), (.865, true)]) {
          _sprig(canvas, at(x, .79), .11 * s, accent, flip: flip);
        }
      }
    case QrFrameStyle.mug:
      for (final (x, height) in [(.28, .10), (.43, .125), (.58, .10)]) {
        final top = .165 - height;
        canvas.drawPath(
          Path()
            ..moveTo(x * s, .165 * s)
            ..cubicTo(
              (x - .05) * s,
              (.165 - height * .35) * s,
              (x + .05) * s,
              (.165 - height * .65) * s,
              x * s,
              top * s,
            ),
          line(pale, .014),
        );
      }
      canvas.drawOval(
        Rect.fromLTRB(.05 * s, .915 * s, .89 * s, .985 * s),
        fill(deep),
      );
      canvas.drawOval(
        Rect.fromCenter(center: at(.80, .52), width: .30 * s, height: .36 * s),
        line(accent, .055),
      );
      canvas.drawRRect(
        RRect.fromLTRBAndCorners(
          .07 * s,
          .20 * s,
          .79 * s,
          .945 * s,
          topLeft: Radius.circular(.03 * s),
          topRight: Radius.circular(.03 * s),
          bottomLeft: Radius.circular(.15 * s),
          bottomRight: Radius.circular(.15 * s),
        ),
        fill(accent),
      );
      if (style.label.isEmpty) {
        canvas.drawPath(
          Path()..also((path) => addHeart(path, at(.43, .905), .035 * s)),
          fill(pale),
        );
      }
    case QrFrameStyle.gift:
      canvas.drawRRect(box(.09, .24, .91, .965, .03), fill(accent));
      canvas.drawRect(
        Rect.fromLTRB(.44 * s, .24 * s, .56 * s, .965 * s),
        fill(pale),
      );
      if (style.label.isNotEmpty) {
        canvas.drawRRect(box(.13, .87, .87, .965, .02), fill(accent));
      }
      canvas.drawRRect(box(.05, .165, .95, .275, .025), fill(deep));
      canvas.drawRect(
        Rect.fromLTRB(.44 * s, .165 * s, .56 * s, .275 * s),
        fill(pale),
      );
      for (final side in [-1.0, 1.0]) {
        canvas.drawPath(
          Path()
            ..moveTo(.5 * s, .155 * s)
            ..cubicTo(
              (.5 + side * .10) * s,
              -.02 * s,
              (.5 + side * .30) * s,
              .02 * s,
              (.5 + side * .22) * s,
              .12 * s,
            )
            ..cubicTo(
              (.5 + side * .18) * s,
              .165 * s,
              (.5 + side * .08) * s,
              .165 * s,
              .5 * s,
              .155 * s,
            )
            ..close(),
          fill(accent),
        );
        canvas.drawPath(
          Path()
            ..moveTo((.5 + side * .05) * s, .13 * s)
            ..quadraticBezierTo(
              (.5 + side * .13) * s,
              .05 * s,
              (.5 + side * .18) * s,
              .085 * s,
            ),
          line(deep, .008),
        );
      }
      canvas.drawCircle(at(.5, .14), .035 * s, fill(deep));
    case QrFrameStyle.house:
      canvas.drawRect(
        Rect.fromLTRB(.70 * s, .07 * s, .80 * s, .27 * s),
        fill(deep),
      );
      canvas.drawRRect(box(.10, .30, .90, .97, .025), fill(tint));
      canvas.drawRRect(box(.10, .30, .90, .97, .025), line(accent, .012));
      final roof = polygon([at(.5, .035), at(.965, .325), at(.035, .325)]);
      canvas.drawPath(roof, fill(accent));
      canvas.drawPath(roof, line(accent, .03));
      canvas.drawPath(
        Path()..also((path) => addHeart(path, at(.5, .215), .10 * s)),
        fill(style.background),
      );
    case QrFrameStyle.cat:
      for (final side in [-1.0, 1.0]) {
        Offset ear(double x, double y) => at(.5 + side * x, y);
        final outer = polygon([ear(.385, .05), ear(.395, .40), ear(.12, .19)]);
        canvas.drawPath(outer, fill(accent));
        canvas.drawPath(outer, line(accent, .04));
        canvas.drawPath(
          polygon([ear(.355, .11), ear(.36, .25), ear(.235, .185)]),
          fill(pale),
        );
      }
      canvas.drawRRect(box(.075, .165, .925, .965, .20), fill(accent));
      for (final side in [-1.0, 1.0]) {
        for (final (y, tilt) in [(.50, -.02), (.56, 0.0), (.62, .02)]) {
          canvas.drawLine(
            at(.5 + side * .345, y),
            at(.5 + side * .485, y + tilt),
            line(ink, .008),
          );
        }
      }
      if (style.label.isEmpty) {
        canvas.drawPath(
          Path()..also((path) => addHeart(path, at(.5, .922), .04 * s)),
          fill(pale),
        );
      }
    case QrFrameStyle.polaroid:
      canvas.drawRect(Offset.zero & Size.square(s), fill(tint));
      canvas.drawRRect(
        box(.115, .075, .905, .955, .015),
        fill(accent.withValues(alpha: .25)),
      );
      canvas.drawRRect(box(.105, .06, .895, .94, .015), fill(style.background));
      canvas.drawRRect(
        box(.165, .12, .835, .79, .012),
        line(accent.withValues(alpha: .45), .004),
      );
      canvas.save();
      canvas.translate(.5 * s, .06 * s);
      canvas.rotate(-.05);
      canvas.drawRect(
        Rect.fromCenter(center: Offset.zero, width: .26 * s, height: .062 * s),
        fill(accent.withValues(alpha: .55)),
      );
      canvas.restore();
      for (final (x, y, size) in [(.055, .16, .05), (.945, .80, .06)]) {
        canvas.drawPath(
          Path()..also((path) => addHeart(path, at(x, y), size * s)),
          fill(accent),
        );
      }
    case QrFrameStyle.christmas:
      final leaf = style.foreground;
      final random = math.Random(7);
      for (final (y, sag) in [(.055, .05), (.115, .035)]) {
        for (var i = 0; i <= 46; i++) {
          final x = i / 46;
          final base = y + sag * math.sin(x * math.pi * 2).abs();
          for (final turn in [-.7, 0.0, .7]) {
            final angle = math.pi / 2 + turn + (random.nextDouble() - .5) * .5;
            final length = .05 + random.nextDouble() * .015;
            canvas.drawLine(
              at(x, base - .02),
              at(
                x + math.cos(angle) * length,
                base - .02 + math.sin(angle) * length,
              ),
              line(i.isEven ? leaf : Color.lerp(leaf, tint, .35)!, .007),
            );
          }
        }
      }
      for (final (x, y, r) in [
        (.09, .165, .034),
        (.25, .155, .026),
        (.75, .155, .026),
        (.91, .165, .034),
      ]) {
        canvas.drawLine(at(x, y - .07), at(x, y - r), line(ink, .004));
        canvas.drawCircle(at(x, y), r * s, fill(accent));
        canvas.drawCircle(
          at(x - r * .35, y - r * .35),
          r * .25 * s,
          fill(pale),
        );
      }
      canvas.drawPath(_star(at(.5, .105), .062 * s), fill(_gold));
      for (final (x, y, r) in [
        (.085, .36, .035),
        (.915, .42, .035),
        (.10, .62, .025),
        (.90, .68, .025),
        (.08, .90, .035),
        (.92, .90, .035),
      ]) {
        for (var i = 0; i < 3; i++) {
          final d = Offset.fromDirection(math.pi / 6 + i * math.pi / 3, r * s);
          canvas.drawLine(at(x, y) - d, at(x, y) + d, line(pale, .006));
        }
      }
    case QrFrameStyle.wreath:
      final center = at(.5, .5);
      canvas.drawCircle(center, .425 * s, line(accent, .005));
      for (var i = 0; i < 44; i++) {
        final angle = i * 2 * math.pi / 44;
        final color = i % 3 == 0 ? accent : ink;
        for (final out in [true, false]) {
          canvas.save();
          canvas.translate(
            center.dx + math.cos(angle) * .425 * s,
            center.dy + math.sin(angle) * .425 * s,
          );
          canvas.rotate(angle + math.pi / 2 + (out ? -.75 : .75));
          canvas.drawPath(
            _leaf(.062 * s, .024 * s),
            fill(color.withValues(alpha: out ? .9 : .6)),
          );
          canvas.restore();
        }
      }
      for (final (degrees, r) in [
        (-52, .052),
        (-40, .036),
        (-64, .034),
        (128, .052),
        (140, .036),
        (116, .034),
      ]) {
        final angle = degrees * math.pi / 180;
        _flower(
          canvas,
          center + Offset(math.cos(angle), math.sin(angle)) * .425 * s,
          r * s,
          accent,
          style.background,
        );
      }
    case QrFrameStyle.party:
      final colors = [accent, ink, _gold, pale];
      canvas.drawPath(
        Path()
          ..moveTo(0, .035 * s)
          ..quadraticBezierTo(.5 * s, .13 * s, s, .035 * s),
        line(ink, .006),
      );
      for (var i = 0; i < 9; i++) {
        final x = .06 + i * .11;
        double rope(double x) => .035 + 4 * .0475 * x * (1 - x);
        canvas.drawPath(
          polygon([
            at(x - .042, rope(x - .042)),
            at(x + .042, rope(x + .042)),
            at(x, rope(x) + .092),
          ]),
          fill(colors[i % colors.length]),
        );
      }
      for (final (x, y, color) in [
        (.095, .66, accent),
        (.905, .66, accent),
        (.075, .80, _gold),
        (.925, .80, _gold),
        (.15, .855, pale),
        (.85, .855, pale),
      ]) {
        final balloon = Rect.fromCenter(
          center: at(x, y),
          width: .105 * s,
          height: .13 * s,
        );
        canvas.drawPath(
          Path()
            ..moveTo(balloon.center.dx, balloon.bottom)
            ..quadraticBezierTo(
              (x < .5 ? .07 : .93) * s,
              (y + .12) * s,
              (x < .5 ? .12 : .88) * s,
              1.0 * s,
            ),
          line(ink.withValues(alpha: .5), .004),
        );
        canvas.drawOval(balloon, fill(color));
        canvas.drawOval(
          Rect.fromCenter(
            center: at(x - .02, y - .03),
            width: .018 * s,
            height: .035 * s,
          ),
          fill(const Color(0x99FFFFFF)),
        );
      }
      for (final (i, (x, y)) in const [
        (.07, .24),
        (.13, .33),
        (.06, .43),
        (.14, .52),
        (.93, .24),
        (.87, .33),
        (.94, .43),
        (.86, .52),
      ].indexed) {
        i.isEven
            ? canvas.drawCircle(at(x, y), .011 * s, fill(colors[i % 4]))
            : canvas.drawPath(_star(at(x, y), .02 * s), fill(colors[i % 4]));
      }
    case QrFrameStyle.sticker:
      Path scallops(double radius, double bump) {
        final path = Path()
          ..addOval(Rect.fromCircle(center: at(.5, .5), radius: radius * s));
        for (var i = 0; i < 20; i++) {
          final angle = i * math.pi / 10;
          path.addOval(
            Rect.fromCircle(
              center:
                  at(.5, .5) +
                  Offset(math.cos(angle), math.sin(angle)) * radius * s,
              radius: bump * s,
            ),
          );
        }
        return path;
      }
      canvas.drawPath(scallops(.425, .068), fill(accent));
      canvas.drawCircle(at(.5, .5), .445 * s, line(pale, .006));
      if (style.label.isNotEmpty) {
        canvas.drawPath(
          Path()..also((path) => addHeart(path, at(.5, .888), .045 * s)),
          fill(_readableOn(accent)),
        );
      }
    default:
      break;
  }
}

const _gold = Color(0xFFF2B84B);

extension on Path {
  void also(void Function(Path path) build) => build(this);
}

/// Adds a symmetric heart, [size] wide, centered on [center].
void addHeart(Path path, Offset center, double size) {
  Offset p(double x, double y) => center + Offset(x, y) * size;
  void curve(Offset a, Offset b, Offset end) =>
      path.cubicTo(a.dx, a.dy, b.dx, b.dy, end.dx, end.dy);
  final top = p(0, -.24);
  final tip = p(0, .47);
  path.moveTo(top.dx, top.dy);
  curve(p(.08, -.52), p(.50, -.56), p(.50, -.14));
  curve(p(.50, .12), p(.18, .30), tip);
  curve(p(-.18, .30), p(-.50, .12), p(-.50, -.14));
  curve(p(-.50, -.56), p(-.08, -.52), top);
  path.close();
}

Path _star(Offset center, double radius) => Path()
  ..addPolygon([
    for (var i = 0; i < 10; i++)
      center +
          Offset.fromDirection(
            -math.pi / 2 + i * math.pi / 5,
            i.isEven ? radius : radius * .45,
          ),
  ], true);

Path _leaf(double length, double width) => Path()
  ..moveTo(0, 0)
  ..quadraticBezierTo(length / 2, -width, length, 0)
  ..quadraticBezierTo(length / 2, width, 0, 0)
  ..close();

void _sprig(
  Canvas canvas,
  Offset base,
  double length,
  Color color, {
  required bool flip,
}) {
  canvas.save();
  canvas.translate(base.dx, base.dy);
  if (flip) canvas.scale(-1, 1);
  canvas.rotate(math.pi / 2);
  final paint = Paint()..color = color;
  for (var i = 0; i < 4; i++) {
    for (final side in [-1.0, 1.0]) {
      canvas.save();
      canvas.translate(length * i / 4, 0);
      canvas.rotate(side * .7);
      canvas.drawPath(_leaf(length * .3, length * .09), paint);
      canvas.restore();
    }
  }
  canvas.drawRect(
    Rect.fromLTWH(0, -length * .015, length, length * .03),
    paint,
  );
  canvas.restore();
}

void _flower(
  Canvas canvas,
  Offset center,
  double radius,
  Color color,
  Color outline,
) {
  final petal = Paint()..color = color;
  final edge = Paint()
    ..color = outline
    ..style = PaintingStyle.stroke
    ..strokeWidth = radius * .10;
  for (var i = 0; i < 5; i++) {
    final position =
        center +
        Offset.fromDirection(-math.pi / 2 + i * 2 * math.pi / 5, radius * .52);
    canvas.drawCircle(position, radius * .48, petal);
    canvas.drawCircle(position, radius * .48, edge);
  }
  canvas.drawCircle(center, radius * .30, Paint()..color = _gold);
}
