import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Size of the approved login mock-up the decorations were traced from.
/// Shapes keep its coordinates and are scaled to the screen (see [_Art]).
const double _artWidth = 900;
const double _artHeight = 1599;

/// Champagne gold of the curved accents, and its lighter glow.
const Color _gold = Color(0xFFDDB869);
const Color _goldGlow = Color(0xFFF3D894);

/// The login page's background: a luminous pale-blue wash, the blue swoosh
/// entering from the top-left corner and the layered waves along the bottom,
/// each traced by a gold line, plus floating pastel leaves.
///
/// Static artwork filling the page behind the form, scrolling with it; it
/// repaints only when the page size changes.
class LoginBackdrop extends StatelessWidget {
  const LoginBackdrop({super.key});

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final art = _Art(constraints.biggest);
          return Stack(
            fit: StackFit.expand,
            children: [
              const CustomPaint(painter: _BackdropPainter()),
              // Leaves drifting beside the top-left swoosh.
              _leaf(art.top(145, 262), 48 * art.unit),
              _leaf(art.top(87, 309), 17 * art.unit, opacity: 0.8),
              // The leaf resting on the bottom-right waves.
              _leaf(art.bottom(775, 1412), 78 * art.unit, mirrored: true),
            ],
          );
        },
      ),
    );
  }

  static Widget _leaf(
    Offset center,
    double width, {
    double opacity = 0.9,
    bool mirrored = false,
  }) {
    final leaf = LoginLeaf(width: width, opacity: opacity, mirrored: mirrored);
    return Positioned(
      left: center.dx - width / 2,
      top: center.dy - leaf.height / 2,
      child: leaf,
    );
  }
}

/// One soft pastel-green leaf from the supplied leaf artwork.
class LoginLeaf extends StatelessWidget {
  const LoginLeaf({
    super.key,
    required this.width,
    this.opacity = 0.9,
    this.mirrored = false,
  });

  static const asset = 'assets/images/login/login_leaf.png';
  static const _aspectRatio = 263 / 211;

  final double width;
  final double opacity;

  /// Flipped horizontally, so the tip points down-right instead of up-right.
  final bool mirrored;

  double get height => width / _aspectRatio;

  @override
  Widget build(BuildContext context) {
    final leaf = Image.asset(
      asset,
      width: width,
      height: height,
      fit: BoxFit.contain,
      opacity: AlwaysStoppedAnimation(opacity),
      excludeFromSemantics: true,
    );
    return mirrored ? Transform.flip(flipX: true, child: leaf) : leaf;
  }
}

/// Maps mock-up coordinates onto a screen of [size].
///
/// The artwork always spans the full width. Vertically it follows the
/// screen's height, so a tall phone keeps the mock-up's balance, but never
/// stretches more than 20% either way, and stays flat on landscape screens
/// so the curves never swallow the form.
class _Art {
  _Art(this.size)
    : sx = size.width / _artWidth,
      sy = math.min(
        (size.height / _artHeight).clamp(
          size.width / _artWidth * 0.8,
          size.width / _artWidth * 1.2,
        ),
        size.height / 1300,
      );

  final Size size;
  final double sx;
  final double sy;

  /// Scale of things that must keep their shape: leaves and strokes.
  double get unit => math.min(sx, sy);

  /// A point measured from the top of the mock-up.
  Offset top(double x, double y) => Offset(x * sx, y * sy);

  /// A point measured from the bottom of the mock-up.
  Offset bottom(double x, double y) =>
      Offset(x * sx, size.height - (_artHeight - y) * sy);
}

/// A path through [points]: a start point, then two control points and an
/// end point for each cubic segment.
Path _curve(List<Offset> points) =>
    _continue(Path()..moveTo(points[0].dx, points[0].dy), points.sublist(1));

/// Adds cubic segments to [path], three points (two control points and an
/// end point) each.
Path _continue(Path path, List<Offset> points) {
  for (var i = 0; i + 2 < points.length; i += 3) {
    path.cubicTo(
      points[i].dx,
      points[i].dy,
      points[i + 1].dx,
      points[i + 1].dy,
      points[i + 2].dx,
      points[i + 2].dy,
    );
  }
  return path;
}

/// A [color] stroke [width] wide whose opacity follows [alphas] (at [stops])
/// along the line from [from] to [to], so accents fade in and out instead of
/// ending abruptly.
Paint _fadingStroke(
  Color color,
  double width,
  Offset from,
  Offset to,
  List<double> alphas,
  List<double> stops, {
  double blur = 0,
}) {
  final paint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..shader = ui.Gradient.linear(from, to, [
      for (final a in alphas) color.withValues(alpha: a),
    ], stops);
  if (blur > 0) paint.maskFilter = MaskFilter.blur(BlurStyle.normal, blur);
  return paint;
}

/// Draws a gold line along [path]: a soft glow under a crisp thin stroke,
/// both fading as [alphas] says between [from] and [to].
void _goldLine(
  Canvas canvas,
  Path path,
  double width,
  Offset from,
  Offset to,
  List<double> alphas,
  List<double> stops,
) {
  canvas
    ..drawPath(
      path,
      _fadingStroke(
        _goldGlow,
        width * 3,
        from,
        to,
        [for (final a in alphas) a * 0.3],
        stops,
        blur: width * 1.4,
      ),
    )
    ..drawPath(path, _fadingStroke(_gold, width, from, to, alphas, stops));
}

class _BackdropPainter extends CustomPainter {
  const _BackdropPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final art = _Art(size);
    _paintWash(canvas, size, art);
    _paintTopLeft(canvas, art);
    _paintBottom(canvas, art);
  }

  /// Pale-blue light: brightest behind the logo and card, cooler towards the
  /// sides, with a large, barely-there bubble on the right.
  void _paintWash(Canvas canvas, Size size, _Art art) {
    final rect = Offset.zero & size;
    canvas
      ..drawRect(
        rect,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFFE2EFFC),
              Color(0xFFEDF6FE),
              Color(0xFFE7F1FC),
              Color(0xFFD8E9F9),
            ],
            stops: [0, 0.3, 0.62, 1],
          ).createShader(rect),
      )
      ..drawRect(
        rect,
        Paint()
          ..shader = const LinearGradient(
            colors: [
              Color(0x85B9D9F6),
              Color(0x5CB9D9F6),
              Color(0x00B9D9F6),
              Color(0x00B9D9F6),
              Color(0x52B9D9F6),
              Color(0x7AB9D9F6),
            ],
            stops: [0, 0.2, 0.42, 0.58, 0.8, 1],
          ).createShader(rect),
      );

    final glowCenter = Offset(size.width / 2, size.height * 0.38);
    final glowRadius = size.width * 0.7;
    canvas.drawCircle(
      glowCenter,
      glowRadius,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0x99FFFFFF), Color(0x00FFFFFF)],
        ).createShader(Rect.fromCircle(center: glowCenter, radius: glowRadius)),
    );

    final bubble = art.top(1000, 470);
    final bubbleRadius = 300 * art.sx;
    canvas.drawCircle(
      bubble,
      bubbleRadius,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0x1FFFFFFF), Color(0x4DFFFFFF), Color(0x00FFFFFF)],
          stops: [0.5, 0.96, 1],
        ).createShader(Rect.fromCircle(center: bubble, radius: bubbleRadius)),
    );
  }

  /// The swoosh entering from the top-left corner: a deep-blue core low on
  /// the left edge, lightening towards the top, with a paler fold below the
  /// core. Its edge carries a gold line across the top that hands over to a
  /// white highlight as it turns down to the left edge.
  void _paintTopLeft(Canvas canvas, _Art art) {
    Offset p(double x, double y) => art.top(x, y);

    // The swoosh's edge, traced from the reference: from the top edge, down
    // and round to the left edge.
    final edge = [
      p(445, 0),
      p(430, 30), p(290, 72), p(186, 100), //
      p(147, 110), p(113, 128), p(100, 150),
      p(74.5, 193), p(32, 268), p(0, 306),
    ];
    // The deep core's lower edge: leaves the swoosh's edge and meets the left
    // edge a little higher, leaving a paler fold between the two.
    final coreEdge = [p(100, 150), p(70, 152), p(14, 232), p(0, 268)];

    final swoosh = _curve(edge)
      ..lineTo(0, 0)
      ..close();
    final core = p(-60, 280);
    final corner = p(0, 0);
    final cornerRadius = 160 * art.unit;
    canvas
      ..drawPath(
        swoosh,
        Paint()
          ..shader = ui.Gradient.radial(
            core,
            380 * art.unit,
            const [
              Color(0xFF3483D0),
              Color(0xFF3E89D3),
              Color(0xFF4C93D8),
              Color(0xFF62A1DC),
              Color(0xFF88B9E5),
              Color(0xFFA9CEF0),
              Color(0xFFC6E1F7),
            ],
            const [0, 0.18, 0.3, 0.45, 0.67, 0.85, 1],
          ),
      )
      // Light falling on the top-left corner.
      ..drawPath(
        swoosh,
        Paint()
          ..shader = ui.Gradient.radial(corner, cornerRadius, const [
            Color(0x33FFFFFF),
            Color(0x00FFFFFF),
          ]),
      );

    // The paler fold under the core, lightening towards the left edge.
    final fold = _continue(_curve(coreEdge)..lineTo(0, p(0, 306).dy), [
      p(32, 268), p(74.5, 193), p(100, 150), //
    ])..close();
    canvas.drawPath(
      fold,
      Paint()
        ..shader = ui.Gradient.linear(p(0, 180), p(0, 306), const [
          Color(0x26FFFFFF),
          Color(0x66FFFFFF),
        ]),
    );

    final stroke = math.max(1.0, 2.4 * art.unit);
    final from = p(445, 0);
    final to = p(0, 306);
    final edgePath = _curve(edge);
    canvas
      // A faint light line along the fold.
      ..drawPath(
        _curve(coreEdge),
        _fadingStroke(
          Colors.white,
          stroke * 0.8,
          p(100, 150),
          p(0, 268),
          const [0.5, 0.35, 0.1],
          const [0, 0.6, 1],
        ),
      )
      // White highlight where the edge turns down.
      ..drawPath(
        edgePath,
        _fadingStroke(
          Colors.white,
          stroke,
          from,
          to,
          const [0, 0, 0.9, 0.9, 0.5],
          const [0, 0.3, 0.5, 0.9, 1],
        ),
      );
    // The gold line along the top of the edge, just outside it.
    _goldLine(
      canvas,
      edgePath.shift(Offset(1.5 * art.unit, -1.2 * art.unit)),
      stroke,
      from,
      to,
      const [0.45, 0.8, 0.75, 0],
      const [0, 0.15, 0.5, 0.7],
    );
  }

  /// The bottom: a light-blue swell behind, translucent pastel-green
  /// sweeps, and the navy-to-light-blue wave in front with a gold line along
  /// its crest that hands over to a white highlight on the right.
  void _paintBottom(Canvas canvas, _Art art) {
    Offset q(double x, double y) => art.bottom(x, y);
    final floor = art.size.height + 2;
    Path closeDown(Path path, double fromX, double toX) => path
      ..lineTo(toX * art.sx, floor)
      ..lineTo(fromX * art.sx, floor)
      ..close();

    // Light-blue swell behind.
    final backCrest = [
      q(0, 1416),
      q(30, 1407), q(70, 1403), q(105, 1403), //
      q(190, 1403), q(430, 1490), q(620, 1570),
    ];
    final back = closeDown(_curve(backCrest), 0, 620);
    canvas
      ..drawPath(
        back,
        Paint()
          ..shader = ui.Gradient.linear(
            q(0, 1500),
            q(600, 1500),
            const [Color(0xFF94C3E9), Color(0xFFB4D5F1), Color(0xFFD5E9F9)],
            const [0, 0.5, 1],
          ),
      )
      // Deepening towards the front wave.
      ..drawPath(
        back,
        Paint()
          ..shader = ui.Gradient.linear(q(0, 1420), q(0, 1512), const [
            Color(0x003C7FC0),
            Color(0x6B3C7FC0),
          ]),
      )
      ..drawPath(
        _curve(backCrest),
        _fadingStroke(
          Colors.white,
          math.max(1.0, 2.2 * art.unit),
          q(0, 1400),
          q(480, 1400),
          const [0.55, 0.45, 0],
          const [0, 0.5, 1],
          blur: art.unit,
        ),
      );

    // Pastel-green sweeps, translucent so the blues show through: a low
    // swell, and a taller sweep rising to the right edge.
    final greenSwell = closeDown(
      _curve([
        q(420, 1556),
        q(520, 1530), q(610, 1455), q(735, 1452), //
        q(800, 1450), q(860, 1462), q(905, 1490),
      ]),
      420,
      905,
    );
    canvas.drawPath(
      greenSwell,
      Paint()
        ..shader = ui.Gradient.linear(
          q(420, 1500),
          q(905, 1500),
          const [Color(0x00B8D8BF), Color(0xC7B8D8BF), Color(0xBFC2DECB)],
          const [0, 0.22, 1],
        ),
    );
    final sweepEdge = [
      q(905, 1348),
      q(860, 1398), q(740, 1520), q(640, 1556), //
    ];
    canvas
      ..drawPath(
        closeDown(_curve(sweepEdge), 640, 905),
        Paint()
          ..shader = ui.Gradient.linear(q(0, 1348), q(0, 1500), const [
            Color(0x8CCBE5D6),
            Color(0xBFC6E1D0),
          ]),
      )
      ..drawPath(
        _curve(sweepEdge),
        _fadingStroke(
          Colors.white,
          math.max(1.0, 2 * art.unit),
          q(905, 1348),
          q(700, 1540),
          const [0.2, 0.7, 0],
          const [0, 0.45, 1],
        ),
      );

    // Front wave, deep navy-blue on the left easing to light blue.
    final frontCrest = [
      q(-2, 1507),
      q(50, 1483), q(100, 1465), q(150, 1465), //
      q(290, 1465), q(410, 1564), q(560, 1564),
      q(700, 1566), q(830, 1515), q(905, 1446),
    ];
    canvas.drawPath(
      closeDown(_curve(frontCrest), -2, 905),
      Paint()
        ..shader = ui.Gradient.linear(
          q(0, 1500),
          q(900, 1500),
          const [
            Color(0xFF22649E),
            Color(0xFF3A78B2),
            Color(0xFF5A93C8),
            Color(0xFF7DAFDA),
            Color(0xFF9EC6E4),
            Color(0xFFB7D7EE),
          ],
          const [0, 0.2, 0.42, 0.62, 0.82, 1],
        ),
    );

    final stroke = math.max(1.0, 2.6 * art.unit);
    // White highlight along the crest's lighter right-hand half.
    canvas.drawPath(
      _curve(frontCrest.sublist(3)),
      _fadingStroke(
        Colors.white,
        stroke,
        q(430, 1500),
        q(900, 1500),
        const [0, 0.85, 0.9],
        const [0, 0.3, 1],
      ),
    );

    // Gold line along the navy crest, fading out where the wave lightens.
    _goldLine(
      canvas,
      _curve(frontCrest.sublist(0, 7)),
      stroke,
      q(0, 1500),
      q(440, 1500),
      const [0.85, 1, 0.85, 0],
      const [0, 0.4, 0.7, 1],
    );

    // A soft glint where the light catches the crest.
    final glint = q(210, 1467);
    canvas.drawOval(
      Rect.fromCenter(
        center: glint,
        width: 44 * art.unit,
        height: 5 * art.unit,
      ),
      Paint()
        ..color = const Color(0x99FFF7DC)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 2.5 * art.unit),
    );
  }

  @override
  bool shouldRepaint(_BackdropPainter oldDelegate) => false;
}
