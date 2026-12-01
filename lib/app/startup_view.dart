import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../shared/theme/system_bars.dart';

// The AURA startup look, shared by the splash and its failure states.
//
// The splash continues the native launch screens (Android `colors.xml`,
// `launch_background.xml` and the `splash_icon` bitmaps; iOS
// `LaunchScreen.storyboard` and `LaunchImage`): the same pale blue and the same
// logo, at the same size, centred on the full screen, under the same clear
// system bars. On top of that, Flutter's splash has the soft curves of the AURA
// backdrop, which the platforms' launch screens cannot draw (Android 12+ only
// allows a plain colour and an icon).
//
// On Android the backdrop is there from Flutter's first frame, and
// `MainActivity` dissolves the plain launch screen into it natively, exactly
// while it is on screen: the logo stays put and only the curves appear.
// (Animated from here instead, that fade ran while Flutter was still hidden
// under the launch screen and was over before it showed: the curves popped
// in.) Elsewhere the backdrop fades in here, once, over the launch screen's
// plain blue.
//
// The page that replaces the splash takes over from it the same way: it comes
// in under a copy of the splash, which dissolves once the page is on screen
// ([StartupReveal]).
//
// Light whatever the device theme, like Login and Home: the logo's navy
// lettering is not legible on a dark background.

/// AURA's pale blue: the launch screens' colour, and the backdrop's base.
const _background = Color(0xFFE4F2FC);
const _navy = Color(0xFF17487C);
const _ink = Color(0xFF1C2B45);
const _body = Color(0xFF3A4D6D);

const _logoAsset = 'assets/branding/aura_logo.png';

/// Size of the logo asset in pixels: never decoded larger than its width.
const _logoAssetWidth = 480;
const _logoAssetHeight = 251;

/// Logo size in logical pixels. Keep in sync with the native launch screens.
const _logoWidth = 160.0;
const _logoHeight = _logoWidth * _logoAssetHeight / _logoAssetWidth;

/// How long the backdrop takes to appear over the launch screen's plain blue,
/// where Flutter animates it (not on Android: see `MainActivity`, whose native
/// dissolve takes as long).
const _backdropFade = Duration(milliseconds: 450);

/// How long the splash copy takes to dissolve into the page replacing it.
const _revealDissolve = Duration(milliseconds: 300);

final _theme = ThemeData(
  useMaterial3: true,
  colorScheme: ColorScheme.fromSeed(seedColor: _navy).copyWith(primary: _navy),
  scaffoldBackgroundColor: _background,
);

/// The frame of a startup page: the AURA backdrop behind [child], dark
/// status-bar icons and a fixed light theme. The backdrop covers the whole
/// screen, system bars included.
class StartupScaffold extends StatelessWidget {
  const StartupScaffold({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: _theme,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: auraSystemBars,
        child: Scaffold(
          backgroundColor: _background,
          body: Stack(
            fit: StackFit.expand,
            children: [const _Backdrop(), child],
          ),
        ),
      ),
    );
  }
}

/// The AURA logo alone at the centre of the screen, exactly where the native
/// launch screen draws it. Nothing else: no status text and no progress.
class StartupLogo extends StatelessWidget {
  const StartupLogo({super.key});

  @override
  Widget build(BuildContext context) => const Center(child: _Logo());
}

/// A page taking over from the plain splash: [child] comes in under a copy of
/// the splash, which dissolves once [child] is on screen.
///
/// A page's first frame is its costliest: building and laying it out, and the
/// first paint of its pictures and text. A cross-fade that starts with that
/// frame loses its opening to it, which on a phone read as a cut. Here the
/// page spends its first frames hidden under the copy (identical to the splash
/// it replaces, so the switch itself shows nothing), and the dissolve starts
/// only after them, so it plays whole. It holds nothing up: the page is in
/// place, and responds to touch, from its first frame.
class StartupReveal extends StatefulWidget {
  const StartupReveal({super.key, required this.child});

  final Widget child;

  @override
  State<StartupReveal> createState() => _StartupRevealState();
}

class _StartupRevealState extends State<StartupReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _dissolve = AnimationController(
    vsync: this,
    duration: _revealDissolve,
  );
  late final CurvedAnimation _progress = CurvedAnimation(
    parent: _dissolve,
    curve: Curves.easeInOut,
  );
  late final Animation<double> _copyOpacity = ReverseAnimation(_progress);

  /// Whether the copy is gone.
  bool _revealed = false;

  @override
  void initState() {
    super.initState();
    _dissolve.addStatusListener((status) {
      if (status.isCompleted && mounted) setState(() => _revealed = true);
    });
    unawaited(_dissolveOnceShown());
  }

  Future<void> _dissolveOnceShown() async {
    // The page's first frame, then one more: whatever the first one's paint
    // cost, it is on screen before the dissolve's clock starts.
    await WidgetsBinding.instance.endOfFrame;
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      setState(() => _revealed = true);
    } else {
      unawaited(_dissolve.forward());
    }
  }

  @override
  void dispose() {
    _progress.dispose();
    _dissolve.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // The page keeps its place in the tree when the copy goes.
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (!_revealed)
          IgnorePointer(
            child: ExcludeSemantics(
              child: FadeTransition(
                opacity: _copyOpacity,
                child: const RepaintBoundary(
                  child: StartupScaffold(child: StartupLogo()),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// A startup step that could not finish, as a page: the logo, what went wrong
/// and a retry. Scrolls when the text is large or the screen short.
///
/// While [busy] (the retry the user asked for is running), the button shows a
/// spinner and ignores taps, so the page stays put instead of flashing back to
/// the plain splash and again to the failure.
class StartupFailure extends StatelessWidget {
  const StartupFailure({
    super.key,
    required this.title,
    required this.message,
    required this.onRetry,
    this.busy = false,
  });

  final String title;
  final String message;
  final VoidCallback onRetry;
  final bool busy;

  static const _padding = EdgeInsets.symmetric(horizontal: 32, vertical: 24);

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          padding: _padding,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: (constraints.maxHeight - _padding.vertical).clamp(
                0,
                double.infinity,
              ),
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const _Logo(),
                    const SizedBox(height: 40),
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: _ink,
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      message,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: _body,
                        fontSize: 15,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 28),
                    _RetryButton(busy: busy, onPressed: onRetry),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RetryButton extends StatelessWidget {
  const _RetryButton({required this.busy, required this.onPressed});

  final bool busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: busy ? null : onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: _navy,
        foregroundColor: Colors.white,
        // Busy is not disabled: the button keeps its colours.
        disabledBackgroundColor: _navy,
        disabledForegroundColor: Colors.white,
        minimumSize: const Size(160, 52),
        padding: const EdgeInsets.symmetric(horizontal: 32),
        shape: const StadiumBorder(),
      ),
      child: busy
          ? const SizedBox.square(
              dimension: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: Colors.white,
                semanticsLabel: 'Mencoba lagi',
              ),
            )
          // Styled on the label, not via ButtonStyle.textStyle, so it keeps
          // the theme's font.
          : const Text(
              'Coba Lagi',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.2,
              ),
            ),
    );
  }
}

/// The logo image, decoded at the size it is drawn (capped at the asset's own
/// width, so it is never upscaled while decoding).
ImageProvider _logoImage(BuildContext context) => ResizeImage.resizeIfNeeded(
  (_logoWidth * MediaQuery.devicePixelRatioOf(context)).ceil().clamp(
    1,
    _logoAssetWidth,
  ),
  null,
  const AssetImage(_logoAsset),
);

class _Logo extends StatefulWidget {
  const _Logo();

  @override
  State<_Logo> createState() => _LogoState();
}

class _LogoState extends State<_Logo> {
  /// The native launch screen hands over at most once per app run.
  static bool _handedOver = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final binding = WidgetsBinding.instance;
    if (_handedOver || binding.firstFrameRasterized) return;
    _handedOver = true;
    // The native launch screen stays up until Flutter's first frame. Holding
    // that frame until the logo is decoded (a few milliseconds) means Flutter
    // takes over with the logo already drawn, rather than the bare background
    // for a frame or two. precacheImage also completes when loading fails, so
    // the frame is always released.
    binding.deferFirstFrame();
    unawaited(
      precacheImage(
        _logoImage(context),
        context,
      ).whenComplete(binding.allowFirstFrame),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Image(
      image: _logoImage(context),
      width: _logoWidth,
      height: _logoHeight,
      fit: BoxFit.contain,
      gaplessPlayback: true,
      semanticLabel: 'AURA',
    );
  }
}

/// The AURA backdrop: the pale blue with a light glow behind the logo and
/// broad, soft curves in three corners (see [_BackdropPainter]).
///
/// On Android it is always shown at once: the native launch screen, which can
/// only show the plain blue, dissolves into it (see `MainActivity`).
/// Elsewhere the first one of the app run continues the launch screen by
/// fading in over it, once, and any later one (a failure after signing in,
/// for instance) shows at once.
class _Backdrop extends StatefulWidget {
  const _Backdrop();

  @override
  State<_Backdrop> createState() => _BackdropState();
}

class _BackdropState extends State<_Backdrop>
    with SingleTickerProviderStateMixin {
  /// Whether a backdrop has already faded in, in this app run.
  static bool _shown = false;

  late final AnimationController _fade;
  late final CurvedAnimation _opacity;

  @override
  void initState() {
    super.initState();
    var handingOver = false;
    if (defaultTargetPlatform != TargetPlatform.android) {
      handingOver = !_shown;
      _shown = true;
    }
    _fade = AnimationController(
      vsync: this,
      duration: _backdropFade,
      value: handingOver ? 0 : 1,
    );
    _opacity = CurvedAnimation(parent: _fade, curve: Curves.easeOut);
    if (handingOver) {
      // From the first frame on, which is the launch screen's exact copy.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_fade.forward());
      });
    }
  }

  @override
  void dispose() {
    _opacity.dispose();
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _opacity,
      child: const RepaintBoundary(
        child: CustomPaint(painter: _BackdropPainter()),
      ),
    );
  }
}

/// Paints the AURA backdrop over the base blue (which the scaffold provides).
///
/// Traced from the approved 720×1280 reference: a large pale disc in the top
/// left corner with a soft shadow round it, a broad blue swell rising from the
/// bottom right, a translucent pale disc over the bottom left, a light glow
/// behind the logo and a faint deepening of the blue along the top edge.
///
/// Every measure below is in the reference's pixels, scaled by the screen's
/// width (by its height on short, wide screens, so the curves never crowd the
/// logo), and each shape keeps to its own corner. On a taller phone the
/// corners simply sit further apart around the centred logo.
class _BackdropPainter extends CustomPainter {
  const _BackdropPainter();

  /// Width of the reference, and its height-to-width ratio.
  static const _referenceWidth = 720.0;
  static const _referenceAspect = 16 / 9;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final s =
        math.min(size.width, size.height / _referenceAspect) / _referenceWidth;

    // A faint deepening of the blue along the top edge.
    canvas.drawRect(
      Offset.zero & Size(size.width, 260 * s),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x33C3E0F8), Color(0x00C3E0F8)],
        ).createShader(Offset.zero & Size(size.width, 260 * s)),
    );

    // The light behind the logo.
    final centre = size.center(Offset.zero);
    _disc(
      canvas,
      centre,
      330 * s,
      const RadialGradient(
        colors: [
          Color(0x73FFFFFF),
          Color(0x52FFFFFF),
          Color(0x1AFFFFFF),
          Color(0x00FFFFFF),
        ],
        stops: [0, 0.45, 0.78, 1],
      ),
    );

    // Bottom right: the blue swell, deepest along its rim.
    final swell = Offset(size.width + 309 * s, size.height + 960 * s);
    final swellRadius = 1290 * s;
    _disc(
      canvas,
      swell,
      swellRadius,
      _rim(swellRadius, s, const [
        (-240, Color(0xFFD2EAFC)),
        (-180, Color(0xFFD0E9FC)),
        (-120, Color(0xFFCDE7FC)),
        (-80, Color(0xFFC8E5FC)),
        (-40, Color(0xFFC4E2FC)),
        (0, Color(0xFFC2E1FC)),
      ]),
    );

    // Bottom left: a translucent, slightly cyan disc over the base and the
    // swell (which shows through it almost unchanged), with a faint shadow
    // above it and a bright rim.
    final lower = Offset(-80 * s, size.height + 628 * s);
    final lowerRadius = 793 * s;
    _shadow(canvas, lower, lowerRadius, 110 * s, const Color(0x40B4D8F7));
    _disc(
      canvas,
      lower,
      lowerRadius,
      _rim(lowerRadius, s, const [
        (-90, Color(0x8CD0EEFC)),
        (-47, Color(0x8CD9F3FC)),
        (-17, Color(0x8CE2F7FC)),
        (-4, Color(0xA6F0FBFF)),
        (0, Color(0xB3F4FCFF)),
      ]),
    );
    _edge(canvas, lower, lowerRadius, s, const Color(0x66FFFFFF));

    // Top left: the pale disc with a soft shadow round it and a bright rim.
    final upper = Offset(-258 * s, -212 * s);
    final upperRadius = 548 * s;
    _shadow(canvas, upper, upperRadius, 150 * s, const Color(0x6BB4D8F7));
    _disc(
      canvas,
      upper,
      upperRadius,
      _rim(upperRadius, s, const [
        (-64, Color(0x2EFFFFFF)),
        (-32, Color(0x38FFFFFF)),
        (-16, Color(0x47FFFFFF)),
        (-6, Color(0x61FFFFFF)),
        (0, Color(0x80FFFFFF)),
      ]),
    );
    _edge(canvas, upper, upperRadius, s, const Color(0x8CFFFFFF));
  }

  /// A radial gradient for a disc of [radius], from colour stops given as
  /// distances to its rim (negative: inside) in reference pixels, scaled by
  /// [s]. Inside the innermost stop it keeps that stop's colour.
  static RadialGradient _rim(
    double radius,
    double s,
    List<(double, Color)> stops,
  ) {
    double at(double offset) => ((radius + offset * s) / radius).clamp(0, 1);
    return RadialGradient(
      colors: [for (final (_, colour) in stops) colour],
      stops: [for (final (offset, _) in stops) at(offset)],
    );
  }

  static void _disc(
    Canvas canvas,
    Offset centre,
    double radius,
    RadialGradient gradient,
  ) {
    final bounds = Rect.fromCircle(center: centre, radius: radius);
    canvas.drawCircle(
      centre,
      radius,
      Paint()..shader = gradient.createShader(bounds),
    );
  }

  /// A soft shadow just outside the disc at [centre], fading out over
  /// [spread].
  static void _shadow(
    Canvas canvas,
    Offset centre,
    double radius,
    double spread,
    Color colour,
  ) {
    final outer = radius + spread;
    final start = radius / outer;
    final bounds = Rect.fromCircle(center: centre, radius: outer);
    canvas.drawCircle(
      centre,
      outer,
      Paint()
        ..shader = RadialGradient(
          colors: [
            colour.withValues(alpha: 0),
            colour.withValues(alpha: 0),
            colour,
            colour.withValues(alpha: colour.a * 0.45),
            colour.withValues(alpha: 0),
          ],
          stops: [0, start, start, start + (1 - start) * 0.35, 1],
        ).createShader(bounds),
    );
  }

  /// The thin bright line along a disc's rim.
  static void _edge(
    Canvas canvas,
    Offset centre,
    double radius,
    double s,
    Color colour,
  ) {
    canvas.drawCircle(
      centre,
      radius - 1,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1, 2.4 * s)
        ..color = colour,
    );
  }

  @override
  bool shouldRepaint(_BackdropPainter oldDelegate) => false;
}
