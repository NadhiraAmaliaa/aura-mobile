import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

// The AURA startup look: the splash page and the overlay that holds the app
// while the offline bootstrap finishes.
//
// The splash mirrors the native launch screens (Android `colors.xml`,
// `launch_background.xml` and `splash_icon.xml`; iOS `LaunchScreen.storyboard`
// and `LaunchImage`): the same pale blue and the same logo, at the same size,
// centred on the full screen. The native splash therefore hands over to
// Flutter's first frame without any visible change.
//
// Light whatever the device theme, like Login and Home: the logo's navy
// lettering is not legible on a dark background.

const _background = Color(0xFFE6F0FC);
const _navy = Color(0xFF17487C);
const _track = Color(0xFFD3E2F1);
const _ink = Color(0xFF1C2B45);
const _body = Color(0xFF3A4D6D);

/// Dims the app behind the overlay card: AURA's deep navy, lightly.
const _scrim = Color(0x420B2545);

const _logoAsset = 'assets/branding/aura_logo.png';

/// Width of the logo asset in pixels: never decoded larger than this.
const _logoAssetWidth = 480;

/// Logo size in logical pixels. Keep in sync with the native launch screens.
const _logoWidth = 153.0;
const _logoHeight = 80.0;

/// Logo width on the overlay card.
const _cardLogoWidth = 104.0;

const _barWidth = 64.0;
const _barHeight = 3.0;

/// Space between the bottom of the logo and the progress bar on the splash.
const _barGap = 40.0;

/// How long a startup step may run before its progress shows. Quick ones go
/// straight on without a flash of progress; slower ones still get feedback.
/// Visual only: navigation never waits on it.
const _indicatorDelay = Duration(milliseconds: 500);

/// How quickly the overlay comes and goes.
const _overlayFade = Duration(milliseconds: 150);

final _theme = ThemeData(
  useMaterial3: true,
  colorScheme: ColorScheme.fromSeed(seedColor: _navy).copyWith(primary: _navy),
  scaffoldBackgroundColor: _background,
);

/// The frame of a startup page: the AURA background, dark status-bar icons and
/// a fixed light theme.
class StartupScaffold extends StatelessWidget {
  const StartupScaffold({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: _theme,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark.copyWith(
          statusBarColor: Colors.transparent,
        ),
        child: Scaffold(backgroundColor: _background, body: child),
      ),
    );
  }
}

/// The AURA logo alone at the centre of the screen, exactly where the native
/// launch screen draws it, with a slim progress bar under it once startup has
/// taken longer than half a second.
///
/// [immediate] shows the bar at once: used while a retry runs, when the user
/// is knowingly waiting and feedback should not lag.
class StartupProgress extends StatelessWidget {
  const StartupProgress({super.key, this.immediate = false});

  final bool immediate;

  @override
  Widget build(BuildContext context) {
    // The logo alone decides the centre; the bar hangs below it, so showing
    // it never moves the logo.
    return Center(
      child: SizedBox(
        width: _logoWidth,
        height: _logoHeight,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            const _Logo(),
            Positioned(
              top: _logoHeight + _barGap,
              left: (_logoWidth - _barWidth) / 2,
              child: _DelayedReveal(
                immediate: immediate,
                placeholder: const SizedBox(
                  width: _barWidth,
                  height: _barHeight,
                ),
                child: const _Bar(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A startup step that could not finish, as a page: the logo, what went wrong
/// and a retry. Scrolls when the text is large or the screen short.
class StartupFailure extends StatelessWidget {
  const StartupFailure({
    super.key,
    required this.title,
    required this.message,
    required this.onRetry,
  });

  final String title;
  final String message;
  final VoidCallback onRetry;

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
                child: _FailureContent(
                  title: title,
                  message: message,
                  onRetry: onRetry,
                  logoWidth: _logoWidth,
                  logoGap: 40,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Holds [child] (the app) behind [overlay] while [holding]: taps, keyboard
/// focus and screen readers are kept out of it from the very first frame. The
/// overlay fades away once released, without holding taps while it does.
class StartupHold extends StatelessWidget {
  const StartupHold({
    super.key,
    required this.holding,
    required this.overlay,
    required this.child,
  });

  final bool holding;
  final Widget overlay;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // The same structure whether holding or not, so [child] (the navigator)
    // is never rebuilt from scratch when the hold starts or ends.
    return Stack(
      fit: StackFit.expand,
      children: [
        ExcludeSemantics(
          excluding: holding,
          child: ExcludeFocus(excluding: holding, child: child),
        ),
        AnimatedSwitcher(
          duration: _overlayFade,
          transitionBuilder: (overlay, animation) => FadeTransition(
            opacity: animation,
            child: _ReleaseWhenLeaving(animation: animation, child: overlay),
          ),
          child: holding ? overlay : const SizedBox.shrink(),
        ),
      ],
    );
  }
}

/// What holds the app while a startup step finishes behind it (see
/// [StartupHold]): a barrier that blocks every tap at once and, only once the
/// step has taken half a second (at once for a failure or a retry), a dimmed
/// screen with a small AURA card: the progress bar, or what went wrong and a
/// retry.
class StartupOverlay extends StatelessWidget {
  const StartupOverlay({
    super.key,
    required this.failed,
    required this.retrying,
    required this.failureTitle,
    required this.failureMessage,
    required this.onRetry,
  });

  /// The step failed for good: show [failureTitle], [failureMessage] and a
  /// retry.
  final bool failed;

  /// A retry is running: show its progress at once.
  final bool retrying;

  final String failureTitle;
  final String failureMessage;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: _theme,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Blocks every tap behind it (and hides the app from screen readers)
          // before anything is visible.
          const ModalBarrier(dismissible: false),
          _DelayedReveal(
            immediate: failed || retrying,
            fadeIn: true,
            child: ColoredBox(
              color: _scrim,
              child: SafeArea(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: _OverlayCard(
                      child: failed
                          ? _FailureContent(
                              title: failureTitle,
                              message: failureMessage,
                              onRetry: onRetry,
                              logoWidth: _cardLogoWidth,
                              logoGap: 24,
                            )
                          : const Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _Logo(width: _cardLogoWidth),
                                SizedBox(height: 20),
                                _Bar(),
                              ],
                            ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The white card at the centre of the overlay.
class _OverlayCard extends StatelessWidget {
  const _OverlayCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 340),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.all(Radius.circular(24)),
          boxShadow: [
            BoxShadow(
              color: Color(0x2E0B2545),
              blurRadius: 32,
              offset: Offset(0, 12),
            ),
          ],
        ),
        // Gives the text its theme style and the button its ink.
        child: Material(
          type: MaterialType.transparency,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(28, 28, 28, 26),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// The logo, what went wrong and a retry.
class _FailureContent extends StatelessWidget {
  const _FailureContent({
    required this.title,
    required this.message,
    required this.onRetry,
    required this.logoWidth,
    required this.logoGap,
  });

  final String title;
  final String message;
  final VoidCallback onRetry;
  final double logoWidth;
  final double logoGap;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _Logo(width: logoWidth),
        SizedBox(height: logoGap),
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
          style: const TextStyle(color: _body, fontSize: 15, height: 1.45),
        ),
        const SizedBox(height: 28),
        FilledButton(
          onPressed: onRetry,
          style: FilledButton.styleFrom(
            backgroundColor: _navy,
            foregroundColor: Colors.white,
            minimumSize: const Size(160, 52),
            padding: const EdgeInsets.symmetric(horizontal: 32),
            shape: const StadiumBorder(),
          ),
          // Styled on the label, not via ButtonStyle.textStyle, so it keeps
          // the theme's font.
          child: const Text(
            'Coba Lagi',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.2,
            ),
          ),
        ),
      ],
    );
  }
}

/// The logo image, decoded at the size it is drawn (capped at the asset's own
/// width, so it is never upscaled while decoding).
ImageProvider _logoImage(BuildContext context, double width) =>
    ResizeImage.resizeIfNeeded(
      (width * MediaQuery.devicePixelRatioOf(context)).ceil().clamp(
        1,
        _logoAssetWidth,
      ),
      null,
      const AssetImage(_logoAsset),
    );

class _Logo extends StatefulWidget {
  const _Logo({this.width = _logoWidth});

  final double width;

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
        _logoImage(context, widget.width),
        context,
      ).whenComplete(binding.allowFirstFrame),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Image(
      image: _logoImage(context, widget.width),
      width: widget.width,
      height: widget.width * _logoHeight / _logoWidth,
      fit: BoxFit.contain,
      gaplessPlayback: true,
      semanticLabel: 'AURA',
    );
  }
}

/// The slim AURA progress bar.
class _Bar extends StatelessWidget {
  const _Bar();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      width: _barWidth,
      child: LinearProgressIndicator(
        minHeight: _barHeight,
        color: _navy,
        backgroundColor: _track,
        borderRadius: BorderRadius.all(Radius.circular(_barHeight / 2)),
        semanticsLabel: 'Memuat',
      ),
    );
  }
}

/// Shows [child] once [_indicatorDelay] has passed, or at once when
/// [immediate] (including if it becomes so while still waiting). Until then it
/// shows [placeholder].
class _DelayedReveal extends StatefulWidget {
  const _DelayedReveal({
    required this.immediate,
    required this.child,
    this.placeholder = const SizedBox.shrink(),
    this.fadeIn = false,
  });

  final bool immediate;
  final Widget child;
  final Widget placeholder;

  /// Fade [child] in quickly instead of showing it at once.
  final bool fadeIn;

  @override
  State<_DelayedReveal> createState() => _DelayedRevealState();
}

class _DelayedRevealState extends State<_DelayedReveal> {
  Timer? _timer;
  late bool _shown = widget.immediate;

  @override
  void initState() {
    super.initState();
    if (!_shown) {
      _timer = Timer(_indicatorDelay, () {
        // An overlay already on its way out never shows its card.
        if (_Releasing.of(context)) return;
        setState(() => _shown = true);
      });
    }
  }

  @override
  void didUpdateWidget(_DelayedReveal oldWidget) {
    super.didUpdateWidget(oldWidget);
    // E.g. a retry, or a failure, while still waiting: show it now.
    if (widget.immediate && !_shown) {
      _timer?.cancel();
      _shown = true;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_shown) return widget.placeholder;
    if (!widget.fadeIn) return widget.child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: _overlayFade,
      builder: (context, opacity, child) =>
          Opacity(opacity: opacity, child: child),
      child: widget.child,
    );
  }
}

/// Lets taps through an overlay that is fading away, and marks it as leaving.
class _ReleaseWhenLeaving extends AnimatedWidget {
  const _ReleaseWhenLeaving({
    required Animation<double> animation,
    required this.child,
  }) : super(listenable: animation);

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final status = (listenable as Animation<double>).status;
    final leaving =
        status == AnimationStatus.reverse ||
        status == AnimationStatus.dismissed;
    // The same structure either way, so the overlay keeps its state.
    return IgnorePointer(
      ignoring: leaving,
      child: _Releasing(releasing: leaving, child: child),
    );
  }
}

/// Whether the overlay below is fading away (see [_ReleaseWhenLeaving]).
class _Releasing extends InheritedWidget {
  const _Releasing({required this.releasing, required super.child});

  final bool releasing;

  /// Read without depending on it: checked when a delayed reveal is due.
  static bool of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_Releasing>()?.releasing ?? false;

  @override
  bool updateShouldNotify(_Releasing oldWidget) => false;
}
