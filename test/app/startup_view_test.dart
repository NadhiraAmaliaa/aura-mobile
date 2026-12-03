import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:aura_mobile/app/bootstrap/offline_bootstrap_provider.dart';
import 'package:aura_mobile/app/splash_page.dart';
import 'package:aura_mobile/app/startup_view.dart';
import 'package:aura_mobile/features/auth/presentation/providers/auth_notifier.dart';
import 'package:aura_mobile/features/auth/presentation/providers/auth_state.dart';
import 'package:aura_mobile/shared/theme/system_bars.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'startup_test_support.dart';

// The startup presentation (SplashPage on the AURA backdrop), with the session
// and the bootstrap scripted. Routing and the real providers are covered end
// to end in router/app_router_test.dart.

const _preview = bool.fromEnvironment('STARTUP_PREVIEW');
const _pixelRatio = _preview ? 2.0 : 1.0;

/// The background shared with the native launch screens.
const _background = Color(0xFFE4F2FC);
const _logoSize = Size(160, 160 * 251 / 480);

/// The logo, the only image on a startup page. Not found by semantics label:
/// the page holds back the app's first frame until the logo is decoded, which
/// never happens under the test's fake clock, and semantics are only flushed
/// with a frame that has been released.
final _logo = find.byType(Image);
final _progress = find.byWidgetPredicate(
  (widget) => widget is ProgressIndicator,
);
const _retry = 'Coba Lagi';

/// The backdrop's fade, the only one inside a startup page.
final _backdropFade = find.descendant(
  of: find.byType(StartupScaffold),
  matching: find.byType(FadeTransition),
);

const _phones = [
  Size(320, 568), // small, 16:9
  Size(360, 640), // the reference's own 9:16
  Size(360, 800), // long, 20:9
  Size(393, 852),
  Size(412, 915),
  Size(430, 932),
];

/// Beyond phones: a tablet and a phone on its side.
const _otherScreens = [Size(800, 1280), Size(852, 393)];

/// A session restore driven by the test: each build (the first load, then
/// every retry) waits on the next completer.
class _ScriptedAuth extends AuthNotifier {
  _ScriptedAuth(this.attempts);

  final List<Completer<AuthState>> attempts;
  int builds = 0;

  @override
  Future<AuthState> build() => attempts[builds++].future;
}

/// An offline bootstrap driven by the test.
class _ScriptedBootstrap extends OfflineBootstrap {
  _ScriptedBootstrap(this.first);

  final Completer<int?> first;
  int retries = 0;

  @override
  Future<int?> build() => first.future;

  @override
  Future<void> retry() async {
    retries++;
    state = const AsyncLoading();
  }
}

Exception get _storageFailure =>
    PlatformException(code: 'BadPaddingException', message: 'keystore');

/// The splash with the session still resolving.
List<Override> _resolving() => [
  authProvider.overrideWith(() => _ScriptedAuth([Completer()])),
];

/// The splash for a signed-in user whose data [bootstrap] prepares.
List<Override> _signedIn(_ScriptedBootstrap bootstrap) => [
  authProvider.overrideWith(
    () => _ScriptedAuth([
      Completer()..complete(const AuthState.authenticated(startupUser)),
    ]),
  ),
  offlineBootstrapProvider.overrideWith(() => bootstrap),
];

/// Pumps [page] on a [size] screen with a status bar, with the device in dark
/// mode: the startup pages must stay light regardless.
Future<void> _pump(
  WidgetTester tester,
  Widget page, {
  required List<Override> overrides,
  Size size = const Size(393, 852),
  double textScale = 1,
}) async {
  tester.view.physicalSize = size * _pixelRatio;
  tester.view.devicePixelRatio = _pixelRatio;
  tester.view.padding = const FakeViewPadding(
    top: 24 * _pixelRatio,
    bottom: 16 * _pixelRatio,
  );
  tester.view.viewPadding = tester.view.padding;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      retry: (_, _) => null,
      overrides: overrides,
      child: MaterialApp(
        theme: ThemeData.light(),
        darkTheme: ThemeData.dark(),
        themeMode: ThemeMode.dark,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: RepaintBoundary(
            key: const ValueKey('startup-preview'),
            child: child!,
          ),
        ),
        home: page,
      ),
    ),
  );
}

/// Renders the page as it is on screen, the logo decoded and the backdrop
/// fully in.
Future<ui.Image> _render(WidgetTester tester, {double pixelRatio = 1}) async {
  await tester.runAsync(() async {
    final context = tester.element(find.byType(Scaffold).first);
    for (final image in tester.widgetList<Image>(find.byType(Image))) {
      await precacheImage(image.image, context);
    }
  });
  await tester.pump(const Duration(milliseconds: 500));
  final image = await tester.runAsync(
    () => tester
        .renderObject<RenderRepaintBoundary>(
          find.byKey(const ValueKey('startup-preview')),
        )
        .toImage(pixelRatio: pixelRatio),
  );
  return image!;
}

/// Writes `build/startup-preview/<name>.png` when run with STARTUP_PREVIEW.
Future<void> _capturePreview(WidgetTester tester, String name) async {
  if (!_preview) return;
  final image = await _render(tester, pixelRatio: _pixelRatio);
  await tester.runAsync(() async {
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await Directory('build/startup-preview').create(recursive: true);
    await File(
      'build/startup-preview/$name.png',
    ).writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

void _expectStartupLook(WidgetTester tester) {
  expect(
    tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
    _background,
  );
  final overlay = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
    find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
  );
  // Clear bars with dark icons, as on the native launch screen and Home.
  expect(overlay.value, auraSystemBars);
}

/// The logo sits at the centre of the whole screen (not of the safe area),
/// at the native launch screen's size.
void _expectCentredLogo(WidgetTester tester, Size screen) {
  expect(tester.widget<Image>(_logo).semanticLabel, 'AURA');
  expect(tester.getSize(_logo), _logoSize);
  expect(tester.getCenter(_logo), Offset(screen.width / 2, screen.height / 2));
}

double _backdropOpacity(WidgetTester tester) =>
    tester.widget<FadeTransition>(_backdropFade).opacity.value;

void main() {
  setUpAll(() async {
    // Real Roboto for previews; the test font is used otherwise.
    final fontDir = Platform.environment['STARTUP_PREVIEW_FONT_DIR'];
    if (fontDir == null) return;
    final roboto = FontLoader('Roboto');
    for (final weight in ['regular', 'medium', 'bold']) {
      roboto.addFont(
        File(
          '$fontDir/roboto-$weight.ttf',
        ).readAsBytes().then(ByteData.sublistView),
      );
    }
    await roboto.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(
        File(
          '$fontDir/materialicons-regular.otf',
        ).readAsBytes().then(ByteData.sublistView),
      );
    await icons.load();
  });

  group('SplashPage', () {
    // Must stay the first test to show a startup page: only the app run's
    // first one continues the native launch screen.
    testWidgets('on Android the backdrop is in place from the first frame', (
      tester,
    ) async {
      await _pump(tester, const SplashPage(), overrides: _resolving());

      // The launch screen dissolves into it natively (MainActivity): the
      // logo in place, and the curves already drawn under the launch
      // screen, rather than fading in behind it unseen.
      expect(_backdropOpacity(tester), 1);
      _expectCentredLogo(tester, const Size(393, 852));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(_backdropOpacity(tester), 1);
    });

    // The first page to fade it in: Android never does.
    testWidgets(
      'elsewhere it fades in once, over the launch screen blue',
      (tester) async {
        await _pump(tester, const SplashPage(), overrides: _resolving());

        // The first frame is the native launch screen exactly: the plain blue
        // and the logo, already in place and fully drawn.
        expect(_backdropOpacity(tester), 0);
        expect(find.ancestor(of: _logo, matching: _backdropFade), findsNothing);
        _expectCentredLogo(tester, const Size(393, 852));

        // It starts with the next frame and takes under half a second.
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(_backdropOpacity(tester), allOf(greaterThan(0), lessThan(1)));
        await tester.pump(const Duration(milliseconds: 300));
        expect(_backdropOpacity(tester), 1);

        // Any later startup page (e.g. a failure after signing in) has it at
        // once.
        await _pump(tester, const SplashPage(), overrides: _resolving());
        expect(_backdropOpacity(tester), 1);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets('continues the launch screen: only the centred logo', (
      tester,
    ) async {
      for (final screen in _phones) {
        await _pump(
          tester,
          const SplashPage(),
          size: screen,
          overrides: _resolving(),
        );

        _expectStartupLook(tester);
        _expectCentredLogo(tester, screen);
        // No status text and no progress, now or later.
        expect(find.byType(Text), findsNothing);
        expect(_progress, findsNothing);
        await tester.pump(const Duration(seconds: 3));
        expect(_progress, findsNothing);
        _expectCentredLogo(tester, screen);

        await _capturePreview(
          tester,
          'splash_${screen.width.toInt()}x${screen.height.toInt()}',
        );
      }
    });

    testWidgets('the backdrop keeps to the corners, clear of the logo', (
      tester,
    ) async {
      for (final screen in [..._phones, ..._otherScreens]) {
        await _pump(
          tester,
          const SplashPage(),
          size: screen,
          overrides: _resolving(),
        );
        final image = await _render(tester);
        final pixels = (await tester.runAsync(
          () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
        ))!;
        int red(int x, int y) => pixels.getUint8((y * image.width + x) * 4);

        final where = '${screen.width.toInt()}x${screen.height.toInt()}';
        // Around the logo only the base blue and its light glow: no curve,
        // shadow or swell comes near it.
        final logo = tester.getRect(_logo);
        final around = logo.inflate(40);
        var darkest = 255;
        for (var y = around.top.floor(); y < around.bottom.ceil(); y++) {
          for (var x = around.left.floor(); x < around.right.ceil(); x++) {
            if (logo.inflate(4).contains(Offset(x + 0.5, y + 0.5))) continue;
            darkest = red(x, y) < darkest ? red(x, y) : darkest;
          }
        }
        expect(darkest, greaterThanOrEqualTo(0xE2), reason: where);
        // The blue swell fills the bottom right corner.
        expect(
          red(image.width - 3, image.height - 3),
          lessThanOrEqualTo(0xD6),
          reason: where,
        );
        image.dispose();
        if (_otherScreens.contains(screen)) {
          await _capturePreview(
            tester,
            'splash_${screen.width.toInt()}x${screen.height.toInt()}',
          );
        }
      }
    });

    testWidgets('a failed restore explains, and its retry stays in place', (
      tester,
    ) async {
      final attempts = [Completer<AuthState>(), Completer<AuthState>()];
      final auth = _ScriptedAuth(attempts);
      await _pump(
        tester,
        const SplashPage(),
        overrides: [
          authProvider.overrideWith(() => auth),
          offlineBootstrapProvider.overrideWith(
            () => _ScriptedBootstrap(Completer()),
          ),
        ],
      );

      attempts[0].completeError(_storageFailure);
      await tester.pump();

      _expectStartupLook(tester);
      expect(_logo, findsOneWidget);
      expect(find.text('Gagal memuat sesi'), findsOneWidget);
      expect(
        find.text(
          'Terjadi kendala saat membaca data sesi di perangkat ini. '
          'Silakan coba lagi.',
        ),
        findsOneWidget,
      );
      expect(_progress, findsNothing);
      await _capturePreview(tester, 'splash_failure');

      await tester.tap(find.text(_retry));
      await tester.pump();

      // The page stays; the button spins and takes no more taps.
      expect(auth.builds, 2);
      expect(find.text('Gagal memuat sesi'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(FilledButton),
          matching: find.byType(CircularProgressIndicator),
        ),
        findsOneWidget,
      );
      expect(find.text(_retry), findsNothing);
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      await _capturePreview(tester, 'splash_retrying');

      // Failing again settles back to the failure, ready to retry.
      attempts[1].completeError(_storageFailure);
      await tester.pump();
      expect(find.text(_retry), findsOneWidget);
    });

    testWidgets('a retry it did not ask for keeps the plain logo', (
      tester,
    ) async {
      final attempts = [Completer<AuthState>(), Completer<AuthState>()];
      await _pump(
        tester,
        const SplashPage(),
        overrides: [authProvider.overrideWith(() => _ScriptedAuth(attempts))],
      );
      attempts[0].completeError(_storageFailure);
      await tester.pump();
      expect(find.text('Gagal memuat sesi'), findsOneWidget);

      // As Riverpod's automatic retry does: the step runs again, keeping its
      // error meanwhile. Nothing failed for good yet, so nothing to explain.
      ProviderScope.containerOf(
        tester.element(find.byType(SplashPage)),
      ).invalidate(authProvider);
      await tester.pump();

      expect(find.text('Gagal memuat sesi'), findsNothing);
      expect(_progress, findsNothing);
      _expectCentredLogo(tester, const Size(393, 852));
    });

    testWidgets('a failed preparation explains, and retries in place', (
      tester,
    ) async {
      final first = Completer<int?>();
      final bootstrap = _ScriptedBootstrap(first);
      await _pump(tester, const SplashPage(), overrides: _signedIn(bootstrap));
      await tester.pump();
      // Signed in, data still being prepared: the plain logo.
      expect(find.byType(StartupFailure), findsNothing);
      _expectCentredLogo(tester, const Size(393, 852));

      first.completeError(const SocketException('offline'));
      await tester.pump();
      await tester.pump();

      expect(find.text('Gagal menyiapkan data offline'), findsOneWidget);
      expect(
        find.text(
          'Periksa koneksi internet Anda lalu coba lagi. Data ini '
          'diperlukan agar aplikasi dapat digunakan tanpa koneksi.',
        ),
        findsOneWidget,
      );
      await _capturePreview(tester, 'splash_bootstrap_failure');

      await tester.tap(find.text(_retry));
      await tester.pump();

      expect(bootstrap.retries, 1);
      expect(find.text('Gagal menyiapkan data offline'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(FilledButton),
          matching: find.byType(CircularProgressIndicator),
        ),
        findsOneWidget,
      );
    });

    testWidgets('the failure fits small phones and large text', (tester) async {
      for (final screen in _phones) {
        for (final scale in [1.0, 1.3, 2.0]) {
          final first = Completer<int?>();
          final bootstrap = _ScriptedBootstrap(first);
          await _pump(
            tester,
            const SplashPage(),
            size: screen,
            textScale: scale,
            overrides: _signedIn(bootstrap),
          );
          await tester.pump();
          first.completeError(const SocketException('offline'));
          await tester.pump();
          await tester.pump();

          final where = '${screen.width}dp at ${scale}x';
          expect(tester.takeException(), isNull, reason: where);
          if (screen.width == 320 && scale == 2.0) {
            await _capturePreview(tester, 'splash_failure_320_x2');
          }

          // Reachable (scrolling if needed) and working.
          await tester.ensureVisible(find.text(_retry));
          await tester.pump();
          await tester.tap(find.text(_retry));
          expect(bootstrap.retries, 1, reason: where);
        }
      }
    });
  });

  group('StartupReveal', () {
    final copy = find.descendant(
      of: find.byType(StartupReveal),
      matching: find.byType(StartupScaffold),
    );
    double copyOpacity(WidgetTester tester) => tester
        .widget<FadeTransition>(
          find.ancestor(of: copy, matching: find.byType(FadeTransition)).first,
        )
        .opacity
        .value;

    testWidgets('the page is in place and usable at once, under the copy', (
      tester,
    ) async {
      var taps = 0;
      await _pump(
        tester,
        StartupReveal(
          child: Center(
            child: TextButton(
              onPressed: () => taps++,
              child: const Text('Halaman'),
            ),
          ),
        ),
        overrides: const [],
      );

      // The splash, exactly, with the page already built beneath it.
      expect(copyOpacity(tester), 1);
      expect(find.text('Halaman'), findsOneWidget);
      await tester.tap(find.text('Halaman'), warnIfMissed: false);
      expect(taps, 1);

      // The dissolve waits out the page's first frames, then takes about a
      // third of a second.
      await tester.pump();
      expect(copyOpacity(tester), 1);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      expect(copyOpacity(tester), allOf(greaterThan(0), lessThan(1)));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump();
      expect(copy, findsNothing);
      expect(find.text('Halaman'), findsOneWidget);
    });

    testWidgets('with animations turned off, the copy simply goes', (
      tester,
    ) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await _pump(
        tester,
        const StartupReveal(child: Text('Halaman')),
        overrides: const [],
      );
      expect(copy, findsOneWidget);

      await tester.pump();
      await tester.pump();
      expect(copy, findsNothing);
      expect(find.text('Halaman'), findsOneWidget);
    });
  });
}
