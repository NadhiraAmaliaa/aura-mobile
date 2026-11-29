import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Frosted-glass panel holding the login form: a lightly blurred, milky
/// translucent surface with a bright rim and a soft blue shadow.
///
/// The shadow is painted only outside the card, so it never clouds the glass
/// the background shows through.
class LoginGlassCard extends StatelessWidget {
  const LoginGlassCard({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
  });

  static const radius = 32.0;

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: const _GlassShadowPainter(),
      foregroundPainter: const _GlassRimPainter(),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
          child: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xA6FFFFFF),
                  Color(0x80F2F8FE),
                  Color(0x8CF5FAFF),
                ],
                stops: [0, 0.55, 1],
              ),
            ),
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
  }
}

RRect _cardShape(Size size) => RRect.fromRectAndRadius(
  Offset.zero & size,
  const Radius.circular(LoginGlassCard.radius),
);

class _GlassShadowPainter extends CustomPainter {
  const _GlassShadowPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final card = _cardShape(size);
    canvas
      ..save()
      ..clipPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect((Offset.zero & size).inflate(80))
          ..addRRect(card),
      )
      ..drawRRect(
        card.shift(const Offset(0, 16)),
        Paint()
          ..color = const Color(0x386F98C8)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 20),
      )
      ..drawRRect(
        card,
        Paint()
          ..color = const Color(0x1F7FA6D3)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_GlassShadowPainter oldDelegate) => false;
}

/// The bright rim, strongest along the top where the light falls, and a
/// faint glow just inside it that gives the glass its depth.
class _GlassRimPainter extends CustomPainter {
  const _GlassRimPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final card = _cardShape(size);
    canvas
      ..save()
      ..clipRRect(card)
      ..drawRRect(
        card.deflate(1.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..color = const Color(0x4DFFFFFF)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      )
      ..restore()
      ..drawRRect(
        card.deflate(0.75),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xF2FFFFFF), Color(0x8CFFFFFF), Color(0xCCFFFFFF)],
            stops: [0, 0.6, 1],
          ).createShader(Offset.zero & size),
      );
  }

  @override
  bool shouldRepaint(_GlassRimPainter oldDelegate) => false;
}
