import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

// The AURA startup look, shared by the splash and offline-bootstrap pages and
// mirrored by the native launch screens (Android `colors.xml`,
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

const _logoAsset = 'assets/branding/aura_logo.png';

/// Width of the logo asset in pixels: never decoded larger than this.
const _logoAssetWidth = 480;

/// Logo size in logical pixels. Keep in sync with the native launch screens.
const _logoWidth = 153.0;
const _logoHeight = 80.0;

const _barWidth = 64.0;
const _barHeight = 3.0;

/// Space between the bottom of the logo and the progress bar.
const _barGap = 40.0;

/// How long startup may run before the progress bar appears. Quick launches go
/// straight from the logo to Login or Home without a flash of progress; slower
/// ones still get feedback. Visual only: navigation never waits on it.
const _indicatorDelay = Duration(milliseconds: 500);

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
              child: _DelayedBar(immediate: immediate),
            ),
          ],
        ),
      ),
    );
  }
}

/// A startup step that could not finish: the logo, what went wrong and a
/// retry. Scrolls when the text is large or the screen short.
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
                    FilledButton(
                      onPressed: onRetry,
                      style: FilledButton.styleFrom(
                        backgroundColor: _navy,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(160, 52),
                        padding: const EdgeInsets.symmetric(horizontal: 32),
                        shape: const StadiumBorder(),
                      ),
                      // Styled on the label, not via ButtonStyle.textStyle,
                      // so it keeps the theme's font.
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
                ),
              ),
            ),
          ),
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

class _DelayedBar extends StatefulWidget {
  const _DelayedBar({required this.immediate});

  final bool immediate;

  @override
  State<_DelayedBar> createState() => _DelayedBarState();
}

class _DelayedBarState extends State<_DelayedBar> {
  Timer? _timer;
  late bool _shown = widget.immediate;

  @override
  void initState() {
    super.initState();
    if (!_shown) {
      _timer = Timer(_indicatorDelay, () => setState(() => _shown = true));
    }
  }

  @override
  void didUpdateWidget(_DelayedBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A retry started while the bar was still pending (e.g. an automatic
    // retry after a quick failure): show it now.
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
    if (!_shown) {
      return const SizedBox(width: _barWidth, height: _barHeight);
    }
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
