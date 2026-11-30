import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:aura_mobile/app/bootstrap/bootstrap_page.dart';
import 'package:aura_mobile/app/bootstrap/offline_bootstrap_provider.dart';
import 'package:aura_mobile/app/splash_page.dart';
import 'package:aura_mobile/features/auth/presentation/providers/auth_notifier.dart';
import 'package:aura_mobile/features/auth/presentation/providers/auth_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

// The startup pages' presentation (SplashPage, BootstrapPage), with the
// session and the bootstrap scripted. Routing and the real providers are
// covered end to end in router/app_router_test.dart.

const _preview = bool.fromEnvironment('STARTUP_PREVIEW');
const _pixelRatio = _preview ? 2.0 : 1.0;

/// The background shared with the native launch screens.
const _background = Color(0xFFE6F0FC);
const _logoSize = Size(153, 80);

/// The logo, the only image on a startup page. Not found by semantics label:
/// the page holds back the app's first frame until the logo is decoded, which
/// never happens under the test's fake clock, and semantics are only flushed
/// with a frame that has been released.
final _logo = find.byType(Image);
final _progressBar = find.byType(LinearProgressIndicator);
const _retry = 'Coba Lagi';

const _phones = [
  Size(320, 568),
  Size(360, 800),
  Size(393, 852),
  Size(430, 932),
];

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

/// Pumps [page] on a [size] phone with a status bar, with the device in dark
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
            child: child,
          ),
        ),
        home: page,
      ),
    ),
  );
}

/// Writes `build/startup-preview/<name>.png` when run with STARTUP_PREVIEW.
Future<void> _capturePreview(WidgetTester tester, String name) async {
  if (!_preview) return;
  await tester.runAsync(() async {
    final context = tester.element(find.byType(Scaffold));
    for (final image in tester.widgetList<Image>(find.byType(Image))) {
      await precacheImage(image.image, context);
    }
  });
  await tester.pump();
  await tester.runAsync(() async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey('startup-preview')),
    );
    final image = await boundary.toImage(pixelRatio: _pixelRatio);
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
  expect(overlay.value.statusBarIconBrightness, Brightness.dark);
}

/// The logo sits at the centre of the whole screen (not of the safe area),
/// at the native launch screen's size.
void _expectCentredLogo(WidgetTester tester, Size screen) {
  expect(tester.widget<Image>(_logo).semanticLabel, 'AURA');
  expect(tester.getSize(_logo), _logoSize);
  expect(tester.getCenter(_logo), Offset(screen.width / 2, screen.height / 2));
}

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
  });

  group('SplashPage', () {
    testWidgets('continues the launch screen: only the centred logo', (
      tester,
    ) async {
      for (final screen in _phones) {
        await _pump(
          tester,
          const SplashPage(),
          size: screen,
          overrides: [
            authProvider.overrideWith(() => _ScriptedAuth([Completer()])),
          ],
        );

        _expectStartupLook(tester);
        _expectCentredLogo(tester, screen);
        // No status text and, at first, no progress either.
        expect(find.byType(Text), findsNothing);
        expect(_progressBar, findsNothing);
      }
      await _capturePreview(tester, 'splash_logo');
    });

    testWidgets('shows the bar only after half a second, below the logo', (
      tester,
    ) async {
      const screen = Size(393, 852);
      await _pump(
        tester,
        const SplashPage(),
        overrides: [
          authProvider.overrideWith(() => _ScriptedAuth([Completer()])),
        ],
      );
      final logo = tester.getRect(_logo);

      await tester.pump(const Duration(milliseconds: 499));
      expect(_progressBar, findsNothing);

      await tester.pump(const Duration(milliseconds: 1));
      expect(_progressBar, findsOneWidget);

      // The logo has not moved; the slim bar hangs centred below it.
      expect(tester.getRect(_logo), logo);
      final bar = tester.getRect(_progressBar);
      expect(bar.size, const Size(64, 3));
      expect(bar.center.dx, screen.width / 2);
      expect(bar.top, logo.bottom + 40);
      // Mid-sweep, so the preview shows the moving segment too.
      await tester.pump(const Duration(milliseconds: 700));
      await _capturePreview(tester, 'splash_bar');
    });

    testWidgets('a quick startup never shows the bar', (tester) async {
      await _pump(
        tester,
        const SplashPage(),
        overrides: [
          authProvider.overrideWith(() => _ScriptedAuth([Completer()])),
        ],
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(_progressBar, findsNothing);

      // Navigated away before the delay: nothing lingers (no pending timer).
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets(
      'a failed restore explains and retries, with progress at once',
      (tester) async {
        final attempts = [Completer<AuthState>(), Completer<AuthState>()];
        final auth = _ScriptedAuth(attempts);
        await _pump(
          tester,
          const SplashPage(),
          overrides: [authProvider.overrideWith(() => auth)],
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
        expect(_progressBar, findsNothing);
        await _capturePreview(tester, 'splash_failure');

        await tester.tap(find.text(_retry));
        await tester.pump();

        expect(auth.builds, 2);
        expect(find.text('Gagal memuat sesi'), findsNothing);
        expect(_progressBar, findsOneWidget);
        _expectCentredLogo(tester, const Size(393, 852));
      },
    );
  });

  group('BootstrapPage', () {
    testWidgets('looks like the splash while preparing', (tester) async {
      const screen = Size(393, 852);
      await _pump(
        tester,
        const BootstrapPage(),
        overrides: [
          offlineBootstrapProvider.overrideWith(
            () => _ScriptedBootstrap(Completer()),
          ),
        ],
      );

      _expectStartupLook(tester);
      _expectCentredLogo(tester, screen);
      expect(find.byType(Text), findsNothing);
      expect(_progressBar, findsNothing);

      await tester.pump(const Duration(milliseconds: 500));
      expect(_progressBar, findsOneWidget);
    });

    testWidgets('a failure explains and retries, with progress at once', (
      tester,
    ) async {
      final first = Completer<int?>();
      final bootstrap = _ScriptedBootstrap(first);
      await _pump(
        tester,
        const BootstrapPage(),
        overrides: [offlineBootstrapProvider.overrideWith(() => bootstrap)],
      );

      first.completeError(const SocketException('offline'));
      await tester.pump();

      expect(_logo, findsOneWidget);
      expect(find.text('Gagal menyiapkan data offline'), findsOneWidget);
      expect(_progressBar, findsNothing);
      await _capturePreview(tester, 'bootstrap_failure');

      await tester.tap(find.text(_retry));
      await tester.pump();

      expect(bootstrap.retries, 1);
      expect(find.text('Gagal menyiapkan data offline'), findsNothing);
      expect(_progressBar, findsOneWidget);
    });

    testWidgets('the failure fits small phones and large text', (tester) async {
      for (final screen in _phones) {
        for (final scale in [1.0, 1.3, 2.0]) {
          final first = Completer<int?>();
          final bootstrap = _ScriptedBootstrap(first);
          await _pump(
            tester,
            const BootstrapPage(),
            size: screen,
            textScale: scale,
            overrides: [offlineBootstrapProvider.overrideWith(() => bootstrap)],
          );
          first.completeError(const SocketException('offline'));
          await tester.pump();

          final where = '${screen.width}dp at ${scale}x';
          expect(tester.takeException(), isNull, reason: where);
          if (screen.width == 320 && scale == 2.0) {
            await _capturePreview(tester, 'bootstrap_failure_320_x2');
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
}
