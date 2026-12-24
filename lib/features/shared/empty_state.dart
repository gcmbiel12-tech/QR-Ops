import 'package:flutter/material.dart';

import 'brand.dart';

/// What a screen shows while it has nothing to list.
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    Widget block(double size, double angle, {Color? color, Widget? child}) =>
        Transform.rotate(
          angle: angle,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: color,
              gradient: color == null ? Brand.gradient : null,
              borderRadius: BorderRadius.circular(size * .28),
            ),
            child: child,
          ),
        );
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            SizedBox(
              width: 150,
              height: 120,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Positioned(
                    left: 8,
                    top: 14,
                    child: block(46, -.25, color: Brand.sun),
                  ),
                  Positioned(
                    right: 10,
                    bottom: 8,
                    child: block(38, .3, color: const Color(0xFFD6337C)),
                  ),
                  block(
                    88,
                    -.06,
                    child: Icon(icon, size: 44, color: Colors.white),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: Text(text, textAlign: TextAlign.center),
            ),
          ],
        ),
      ),
    );
  }
}
