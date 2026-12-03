import 'package:aura_mobile/app/home_preparation.dart';
import 'package:aura_mobile/features/auth/data/models/user_model.dart';
import 'package:aura_mobile/features/auth/presentation/providers/auth_notifier.dart';
import 'package:aura_mobile/features/auth/presentation/providers/auth_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Home's bundled pictures: the building, the clouds (one decode for both),
/// the logo, the plantation and the three menu pictures.
const _homePictures = 7;

class _Auth extends AuthNotifier {
  _Auth(this.session);

  final AuthState session;

  @override
  Future<AuthState> build() async => session;
}

Future<void> _pumpApp(WidgetTester tester, AuthState session) =>
    tester.pumpWidget(
      ProviderScope(
        overrides: [authProvider.overrideWith(() => _Auth(session))],
        child: MaterialApp(
          builder: (context, child) => HomePreparation(child: child!),
          home: const SizedBox(),
        ),
      ),
    );

void _clearImages() => imageCache
  ..clear()
  ..clearLiveImages();

/// Pictures the image cache is loading or holds.
int get _tracked => imageCache.pendingImageCount + imageCache.currentSize;

/// Loads the asset manifest up front, as a running app has long done by then,
/// so resolving a bundled picture starts loading it straight away.
Future<void> _loadManifest(WidgetTester tester) =>
    tester.runAsync(() => AssetManifest.loadFromAssetBundle(rootBundle));

void main() {
  setUp(_clearImages);
  tearDown(_clearImages);

  testWidgets('starts only once the held first frame reaches the screen', (
    tester,
  ) async {
    await _loadManifest(tester);
    // As on a cold start: the splash holds the first frame for its logo.
    tester.binding
      ..resetFirstFrameSent()
      ..deferFirstFrame();
    await _pumpApp(tester, const AuthState.unauthenticated());
    // More frames, still held back.
    tester.binding.scheduleFrame();
    await tester.pump();
    expect(_tracked, 0);

    // The next frame after the release reaches the screen.
    tester.binding
      ..allowFirstFrame()
      ..scheduleFrame();
    await tester.pump();
    expect(_tracked, _homePictures);
  });

  testWidgets('prepares the pictures while nobody is signed in yet', (
    tester,
  ) async {
    await _loadManifest(tester);
    await _pumpApp(tester, const AuthState.unauthenticated());
    await tester.pump();

    expect(_tracked, _homePictures);
  });

  testWidgets('a photo it cannot fetch is skipped silently', (tester) async {
    await _loadManifest(tester);
    await _pumpApp(
      tester,
      const AuthState.authenticated(
        UserModel(
          id: 7,
          name: 'Nadhira Amalia',
          role: 'intern',
          avatarUrl: 'https://aura.test/storage/avatars/7.png',
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    // The test HTTP client answers every request with an error.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    // Only Home's own pictures: the failed photo is not kept.
    expect(_tracked, _homePictures);
  });
}
