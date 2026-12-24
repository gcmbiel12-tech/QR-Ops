import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'brand.dart';

/// Throws a little confetti over [child] each time [count] grows.
class SaveCelebration extends StatefulWidget {
  const SaveCelebration({super.key, required this.count, required this.child});

  final int count;
  final Widget child;

  @override
  State<SaveCelebration> createState() => _SaveCelebrationState();
}

class _SaveCelebrationState extends State<SaveCelebration>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  );

  @override
  void didUpdateWidget(covariant SaveCelebration oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.count > oldWidget.count &&
        !MediaQuery.disableAnimationsOf(context)) {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    children: [
      widget.child,
      Positioned.fill(
        child: IgnorePointer(
          child: CustomPaint(painter: _ConfettiPainter(_controller)),
        ),
      ),
    ],
  );
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.progress) : super(repaint: progress);

  final Animation<double> progress;

  static const _colors = [
    Brand.sun,
    Brand.green,
    Color(0xFFD6337C),
    Color(0xFF1769C9),
    Color(0xFF7B4BB7),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.value;
    if (t == 0 || t == 1) return;
    final center = size.center(Offset.zero);
    final random = math.Random(3);
    final fade = (1 - (t - .65) / .35).clamp(0.0, 1.0);
    for (var i = 0; i < 46; i++) {
      final angle = random.nextDouble() * 2 * math.pi;
      final reach = size.shortestSide * (.35 + random.nextDouble() * .55);
      final side = 6 + random.nextDouble() * 6;
      final spin = (random.nextDouble() - .5) * 14;
      final travel = Curves.easeOutCubic.transform(t);
      canvas.save();
      canvas.translate(
        center.dx + math.cos(angle) * reach * travel,
        center.dy +
            math.sin(angle) * reach * travel +
            size.shortestSide * .45 * t * t,
      );
      canvas.rotate(spin * t);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: side, height: side),
          Radius.circular(side * .3),
        ),
        Paint()..color = _colors[i % _colors.length].withValues(alpha: fade),
      );
      canvas.restore();
    }

    // A check that pops up in the middle and leaves with the confetti.
    final grow = Curves.easeOutBack.transform((t / .3).clamp(0.0, 1.0));
    final radius = size.shortestSide * .15 * grow;
    canvas.drawCircle(
      center,
      radius,
      Paint()..color = Brand.green.withValues(alpha: fade),
    );
    canvas.drawPath(
      Path()
        ..moveTo(center.dx - radius * .42, center.dy + radius * .04)
        ..lineTo(center.dx - radius * .1, center.dy + radius * .36)
        ..lineTo(center.dx + radius * .46, center.dy - radius * .3),
      Paint()
        ..color = Colors.white.withValues(alpha: fade)
        ..style = PaintingStyle.stroke
        ..strokeWidth = radius * .18
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) => false;
}
