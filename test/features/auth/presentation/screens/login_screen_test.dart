import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:aura_mobile/core/error/app_exception.dart';
import 'package:aura_mobile/features/auth/data/models/university_model.dart';
import 'package:aura_mobile/features/auth/data/models/user_model.dart';
import 'package:aura_mobile/features/auth/presentation/providers/auth_notifier.dart';
import 'package:aura_mobile/features/auth/presentation/providers/auth_state.dart';
import 'package:aura_mobile/features/auth/presentation/providers/login_notifier.dart';
import 'package:aura_mobile/features/auth/presentation/providers/university_providers.dart';
import 'package:aura_mobile/features/auth/presentation/screens/login_screen.dart';
import 'package:aura_mobile/features/auth/presentation/widgets/login_backdrop.dart';
import 'package:aura_mobile/features/auth/presentation/widgets/login_glass_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _universities = [
  University(id: 1, name: 'Universitas Gadjah Mada'),
  University(id: 2, name: 'Institut Teknologi Bandung'),
];

/// A longer list, more than fits the picker at once.
const _manyUniversities = [
  ..._universities,
  University(id: 3, name: 'Universitas Indonesia'),
  University(id: 4, name: 'Institut Pertanian Bogor'),
  University(id: 5, name: 'Universitas Airlangga'),
  University(id: 6, name: 'Institut Teknologi Sepuluh Nopember'),
  University(id: 7, name: 'Universitas Diponegoro'),
  University(id: 8, name: 'Universitas Brawijaya'),
  University(id: 9, name: 'Universitas Padjadjaran'),
  University(id: 10, name: 'Universitas Sebelas Maret'),
  University(id: 11, name: 'Universitas Hasanuddin'),
  University(id: 12, name: 'Universitas Sumatera Utara'),
  University(
    id: 13,
    name: 'Universitas Pembangunan Nasional Veteran Jawa Timur',
  ),
  University(id: 14, name: 'Universitas Negeri Yogyakarta'),
  University(id: 15, name: 'Politeknik Negeri Jember'),
  University(id: 16, name: 'Universitas Jember'),
  University(id: 17, name: 'Universitas Muhammadiyah Malang'),
  University(id: 18, name: 'Universitas Islam Indonesia'),
  University(id: 19, name: 'Universitas Andalas'),
  University(id: 20, name: 'Universitas Lampung'),
];

/// Institutions as a current server lists them, with the name of each one's
/// identifier, and one from an older server without it.
const _typedUniversities = [
  University(id: 1, name: 'Universitas Gadjah Mada', identifierLabel: 'NIM'),
  University(
    id: 3,
    name: 'Pekerja Casual Regional I',
    identifierLabel: 'Nomor Pekerja',
  ),
  University(id: 2, name: 'Institut Teknologi Bandung'),
];

const _logo = 'assets/branding/aura_logo.png';
const _illustration = 'assets/images/login/login_illustration.png';
const _leaf = 'assets/images/login/login_leaf.png';

/// Records submissions instead of calling the API; stays loading when
/// [busy], and fails each submission with [failure] when given.
class _FakeLogin extends LoginNotifier {
  _FakeLogin({this.busy = false, this.failure});

  final bool busy;
  final AppException? failure;
  final submissions = <(int, String, String)>[];

  @override
  Future<void> build() async {
    if (busy) await Completer<void>().future;
  }

  @override
  Future<void> submit({
    required int universityId,
    required String nim,
    required String password,
  }) async {
    submissions.add((universityId, nim, password));
    if (failure case final failure?) {
      state = AsyncError<void>(failure, StackTrace.current);
    }
  }
}

/// The session, signed out unless [signedIn]: a signed-in user still on the
/// login page is one whose offline data is being prepared (see the router).
class _FakeAuth extends AuthNotifier {
  _FakeAuth({required this.signedIn});

  final bool signedIn;

  @override
  Future<AuthState> build() async => signedIn
      ? const AuthState.authenticated(
          UserModel(id: 7, name: 'Intern Satu', role: 'intern'),
        )
      : const AuthState.unauthenticated();
}

const _preview = bool.fromEnvironment('LOGIN_PREVIEW');
const _pixelRatio = _preview ? 2.0 : 1.0;

/// Pumps the login page on a [width] × [height] phone with a status bar and
/// gesture bar, in a dark app theme (the page keeps its light design).
Future<_FakeLogin> _pumpLogin(
  WidgetTester tester, {
  double width = 393,
  double height = 852,
  double textScale = 1,
  bool busy = false,
  bool signedIn = false,
  bool settle = true,
  AppException? failure,
  Future<List<University>> Function()? universities,
}) async {
  tester.view.physicalSize = Size(width * _pixelRatio, height * _pixelRatio);
  tester.view.devicePixelRatio = _pixelRatio;
  tester.view.padding = const FakeViewPadding(
    top: 32 * _pixelRatio,
    bottom: 20 * _pixelRatio,
  );
  tester.view.viewPadding = tester.view.padding;
  addTearDown(tester.view.reset);

  late _FakeLogin login;
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      retry: (_, _) => null,
      overrides: [
        universitiesProvider.overrideWith(
          (ref) => (universities ?? () async => _universities)(),
        ),
        loginProvider.overrideWith(
          () => login = _FakeLogin(busy: busy, failure: failure),
        ),
        authProvider.overrideWith(() => _FakeAuth(signedIn: signedIn)),
      ],
      child: MaterialApp(
        themeMode: ThemeMode.dark,
        darkTheme: ThemeData.dark(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: RepaintBoundary(
            key: const ValueKey('login-preview'),
            child: child,
          ),
        ),
        home: const LoginScreen(),
      ),
    ),
  );
  if (busy || signedIn || !settle) {
    // A spinner keeps frames coming, so settle by time instead.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  } else {
    await tester.pumpAndSettle();
  }
  return login;
}

/// Writes `build/login-preview/<name>.png` when run with LOGIN_PREVIEW.
Future<void> _capturePreview(WidgetTester tester, String name) async {
  if (!_preview) return;
  await tester.runAsync(() async {
    final context = tester.element(find.byType(LoginScreen));
    for (final image in tester.widgetList<Image>(find.byType(Image))) {
      await precacheImage(image.image, context);
    }
  });
  // Past any running field animation (floating labels, focus colours).
  await tester.pump(const Duration(milliseconds: 400));
  await tester.runAsync(() async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey('login-preview')),
    );
    final image = await boundary.toImage(pixelRatio: _pixelRatio);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await Directory('build/login-preview').create(recursive: true);
    await File(
      'build/login-preview/$name.png',
    ).writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

/// Images drawn from the asset at [path], resized or not.
Finder _asset(String path) => find.byWidgetPredicate((widget) {
  if (widget is! Image) return false;
  final provider = widget.image;
  final source = provider is ResizeImage ? provider.imageProvider : provider;
  return source == AssetImage(path);
});

Finder get _button => find.byType(FilledButton);

/// The field showing [name] as its placeholder.
Finder _field(String name) => find
    .ancestor(of: find.text(name), matching: find.byType(InputDecorator))
    .first;

/// How visible [name]'s placeholder is: 1 while its field is empty.
double _placeholderOpacity(WidgetTester tester, String name) => tester
    .widget<AnimatedOpacity>(
      find
          .ancestor(of: find.text(name), matching: find.byType(AnimatedOpacity))
          .first,
    )
    .opacity;

/// The University field on the page.
Finder get _university => find
    .ancestor(
      of: find.byIcon(Icons.school_outlined),
      matching: find.byType(InputDecorator),
    )
    .first;

/// The university picker's card, while it is open: the part of the screen
/// named "Pilih institusi pendidikan" for screen readers.
Finder get _picker => find.byWidgetPredicate(
  (widget) =>
      widget is Semantics &&
      widget.properties.label == 'Pilih institusi pendidikan' &&
      (widget.properties.scopesRoute ?? false),
);

Finder get _search =>
    find.descendant(of: _picker, matching: find.byType(TextField));

/// Checks the picker hangs just below the University field, as wide as it.
void _expectBelowField(WidgetTester tester, {String? reason}) {
  final field = tester.getRect(_university);
  final picker = tester.getRect(_picker);
  expect(picker.top, closeTo(field.bottom + 8, 0.5), reason: reason);
  expect(picker.left, closeTo(field.left, 0.5), reason: reason);
  expect(picker.width, closeTo(field.width, 0.5), reason: reason);
}

/// [name]'s row in the picker.
Finder _option(String name) =>
    find.descendant(of: _picker, matching: find.widgetWithText(ListTile, name));

/// The university the field shows, if any.
Finder _chosen(String name) =>
    find.descendant(of: _university, matching: find.text(name));

Future<void> _pickUniversity(WidgetTester tester, String name) async {
  await tester.tap(_university);
  await tester.pumpAndSettle();
  await tester.tap(_option(name));
  await tester.pumpAndSettle();
}

Future<void> _enterCredentials(WidgetTester tester) async {
  await tester.enterText(
    find.widgetWithText(TextFormField, 'Username (Nomor Identitas)'),
    ' 1301223344 ',
  );
  await tester.enterText(
    find.widgetWithText(TextFormField, 'Password'),
    'rahasia123',
  );
  await tester.pump();
}

Future<void> _fillForm(WidgetTester tester) async {
  await _pickUniversity(tester, 'Universitas Gadjah Mada');
  await _enterCredentials(tester);
}

void main() {
  setUpAll(() async {
    // Real Roboto weights for previews; the test font is used otherwise.
    final fontDir = Platform.environment['LOGIN_PREVIEW_FONT_DIR'];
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

  testWidgets('follows the reference: logo, subtitle, illustration and card', (
    tester,
  ) async {
    await _pumpLogin(tester);

    expect(_asset(_logo), findsOneWidget);
    expect(find.bySemanticsLabel('AURA'), findsOneWidget);
    expect(find.text('Masuk untuk melanjutkan'), findsOneWidget);
    // Only the logo carries the name: no letter-spaced "A U R A" line.
    expect(find.textContaining('AURA'), findsNothing);
    expect(find.textContaining('A U R A'), findsNothing);

    for (final label in [
      'Institusi Pendidikan',
      'Username (Nomor Identitas)',
      'Password',
    ]) {
      expect(
        find.descendant(
          of: find.byType(LoginGlassCard),
          matching: find.text(label),
        ),
        findsOneWidget,
      );
    }
    expect(find.text('Login'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_forward_rounded), findsOneWidget);

    // The illustration rests on the card's top edge: half above, half over.
    final card = tester.getRect(find.byType(LoginGlassCard));
    final illustration = tester.getRect(_asset(_illustration));
    expect(illustration.center.dx, closeTo(card.center.dx, 0.5));
    expect(illustration.center.dy, closeTo(card.top, 1));
    // ...and clear of the first field.
    expect(
      illustration.bottom,
      lessThan(tester.getRect(find.text('Institusi Pendidikan')).top),
    );

    // The card keeps a slim margin, and the fields take most of its width.
    expect(card.left, inInclusiveRange(12, 20));
    expect(393 - card.right, closeTo(card.left, 0.5));
    final password = tester.getRect(
      find.widgetWithText(TextFormField, 'Password'),
    );
    expect(password.width, greaterThan(card.width * 0.88));

    // Each leading icon sits on a square tile, centred in its field.
    for (final icon in [
      Icons.school_outlined,
      Icons.badge_outlined,
      Icons.lock_outline_rounded,
    ]) {
      Rect nearest(Type type) => tester.getRect(
        find.ancestor(of: find.byIcon(icon), matching: find.byType(type)).first,
      );
      final tile = nearest(DecoratedBox);
      final field = nearest(InputDecorator);
      expect(tile.width, closeTo(tile.height, 0.01));
      expect(tile.center.dy, closeTo(field.center.dy, 1));
    }

    // Each field shows its name centred inside it, never as a label above,
    // at its usual height.
    for (final name in [
      'Institusi Pendidikan',
      'Username (Nomor Identitas)',
      'Password',
    ]) {
      final field = tester.getRect(_field(name));
      expect(
        tester.getRect(find.text(name)).center.dy,
        closeTo(field.center.dy, 1.5),
      );
      expect(field.height, closeTo(54, 0.01));
    }

    // Nothing decorates the logo: whatever paints over it spans the page.
    final logo = tester.getRect(_asset(_logo));
    for (final painter in find.byType(CustomPaint).evaluate()) {
      final box = painter.renderObject! as RenderBox;
      if ((box.localToGlobal(Offset.zero) & box.size).overlaps(logo)) {
        expect(box.size.width, 393);
      }
    }

    // Four decorative leaves: two by the top-left swoosh, one by the card,
    // one on the bottom waves.
    expect(_asset(_leaf), findsNWidgets(4));

    // The page keeps its light look inside a dark app.
    final theme = Theme.of(tester.element(find.byType(Form)));
    expect(theme.brightness, Brightness.light);

    await _capturePreview(tester, 'login_393');
  });

  testWidgets('validates, toggles the password and submits the form', (
    tester,
  ) async {
    final login = await _pumpLogin(tester);

    await tester.tap(_button);
    await tester.pumpAndSettle();
    expect(find.text('Pilih institusi pendidikan Anda.'), findsOneWidget);
    expect(find.text('Masukkan Nomor Identitas Anda.'), findsOneWidget);
    expect(find.text('Masukkan password Anda.'), findsOneWidget);
    expect(login.submissions, isEmpty);
    await _capturePreview(tester, 'login_errors');

    // With its message showing, the field opens the list below the message.
    await tester.tap(_university);
    await tester.pumpAndSettle();
    _expectBelowField(tester);
    await _capturePreview(tester, 'picker_error');
    await tester.tapAt(const Offset(196, 80));
    await tester.pumpAndSettle();

    await _fillForm(tester);

    EditableText password() => tester.widget<EditableText>(
      find.descendant(
        of: find.widgetWithText(TextFormField, 'Password'),
        matching: find.byType(EditableText),
      ),
    );
    expect(password().obscureText, isTrue);
    await tester.tap(find.byIcon(Icons.visibility_outlined));
    await tester.pump();
    expect(password().obscureText, isFalse);
    expect(find.byIcon(Icons.visibility_off_outlined), findsOneWidget);
    await _capturePreview(tester, 'login_filled');

    await tester.tap(_button);
    await tester.pumpAndSettle();
    expect(login.submissions, [(1, '1301223344', 'rahasia123')]);
  });

  testWidgets('keeps placeholders still when a field is focused or filled', (
    tester,
  ) async {
    await _pumpLogin(tester);

    for (final (name, preview) in [
      ('Username (Nomor Identitas)', 'login_focus_nim'),
      ('Password', 'login_focus_password'),
    ]) {
      final input = find.widgetWithText(TextFormField, name);
      final field = tester.getRect(_field(name));
      final placeholder = tester.getRect(find.text(name));

      await tester.tap(input);
      await tester.pumpAndSettle();
      // Focused but empty: the name stays where it was, fully visible.
      expect(tester.getRect(_field(name)), field);
      expect(tester.getRect(find.text(name)), placeholder);
      expect(_placeholderOpacity(tester, name), 1);
      await _capturePreview(tester, preview);

      // Typing hides it in place; the field keeps its size.
      await tester.enterText(input, 'x');
      await tester.pumpAndSettle();
      expect(_placeholderOpacity(tester, name), 0);
      expect(tester.getRect(_field(name)), field);
      await tester.enterText(input, '');
      await tester.pumpAndSettle();
    }

    // Picking a university keeps its field the same size too.
    final empty = tester.getRect(_university);
    await _pickUniversity(tester, 'Universitas Gadjah Mada');
    expect(tester.getRect(_university), empty);
    expect(_chosen('Universitas Gadjah Mada'), findsOneWidget);
  });

  testWidgets('names each field for screen readers, empty or filled', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _pumpLogin(tester);

    String label(Finder finder) => tester.getSemantics(finder).label;
    Finder input(String name) => find.descendant(
      of: find.widgetWithText(TextFormField, name),
      matching: find.byType(EditableText),
    );

    expect(
      tester.getSemantics(_university),
      isSemantics(
        label: 'Institusi Pendidikan',
        value: '',
        isButton: true,
        hasTapAction: true,
      ),
    );
    expect(
      label(input('Username (Nomor Identitas)')),
      'Username (Nomor Identitas)',
    );
    expect(label(input('Password')), 'Password');

    await _fillForm(tester);
    expect(
      tester.getSemantics(_university),
      isSemantics(
        label: 'Institusi Pendidikan',
        value: 'Universitas Gadjah Mada',
        isButton: true,
      ),
    );
    expect(
      label(input('Username (Nomor Identitas)')),
      'Username (Nomor Identitas)',
    );
    expect(label(input('Password')), 'Password');
    semantics.dispose();
  });

  testWidgets('submits from the keyboard on the password field', (
    tester,
  ) async {
    final login = await _pumpLogin(tester);
    await _fillForm(tester);

    await tester.showKeyboard(find.widgetWithText(TextFormField, 'Password'));
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    expect(login.submissions, hasLength(1));
  });

  testWidgets('locks the form and shows a spinner while logging in', (
    tester,
  ) async {
    await _pumpLogin(tester, busy: true);

    expect(tester.widget<FilledButton>(_button).onPressed, isNull);
    expect(
      find.descendant(
        of: _button,
        matching: find.byType(CircularProgressIndicator),
      ),
      findsOneWidget,
    );
    expect(find.text('Login'), findsNothing);
    for (final field in tester.widgetList<TextField>(find.byType(TextField))) {
      expect(field.enabled, isFalse);
    }
    expect(
      tester.widget<InputDecorator>(_university).decoration.enabled,
      false,
    );
    await tester.tap(_university);
    await tester.pump(const Duration(milliseconds: 400));
    expect(_picker, findsNothing);
    await _capturePreview(tester, 'login_busy');
  });

  testWidgets('stays locked after signing in, while the data is prepared', (
    tester,
  ) async {
    // Signed in, not yet sent on: the offline data is being prepared, and
    // the button keeps the spinner of the sign-in, with no other loading page.
    await _pumpLogin(tester, signedIn: true);

    expect(tester.widget<FilledButton>(_button).onPressed, isNull);
    expect(
      find.descendant(
        of: _button,
        matching: find.byType(CircularProgressIndicator),
      ),
      findsOneWidget,
    );
    expect(find.text('Login'), findsNothing);
    for (final field in tester.widgetList<TextField>(find.byType(TextField))) {
      expect(field.enabled, isFalse);
    }
  });

  testWidgets('shows a failed login in a SnackBar', (tester) async {
    await _pumpLogin(
      tester,
      failure: const ValidationException(message: 'NIM atau password salah.'),
    );
    await _fillForm(tester);

    await tester.tap(_button);
    await tester.pumpAndSettle();

    expect(find.text('NIM atau password salah.'), findsOneWidget);
    expect(
      find.widgetWithIcon(SnackBar, Icons.error_outline_rounded),
      findsOneWidget,
    );
  });

  testWidgets('offers a retry when universities fail to load', (tester) async {
    var calls = 0;
    final login = await _pumpLogin(
      tester,
      universities: () async {
        calls++;
        throw const NetworkException();
      },
    );

    expect(find.text('Gagal memuat institusi pendidikan.'), findsOneWidget);
    await _capturePreview(tester, 'login_universities_error');

    // Nothing to pick from: no picker, and no login without a university.
    await tester.tap(_university);
    await tester.pumpAndSettle();
    expect(_picker, findsNothing);
    await _enterCredentials(tester);
    await tester.tap(_button);
    await tester.pumpAndSettle();
    expect(login.submissions, isEmpty);
    expect(find.text('Gagal memuat institusi pendidikan.'), findsOneWidget);

    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(calls, 2);
  });

  testWidgets('explains when no university is open for login', (tester) async {
    var calls = 0;
    final login = await _pumpLogin(
      tester,
      universities: () async {
        calls++;
        return const <University>[];
      },
    );

    const reason = 'Belum ada institusi pendidikan yang tersedia untuk login.';
    expect(find.text(reason), findsOneWidget);
    await tester.tap(_university);
    await tester.pumpAndSettle();
    expect(_picker, findsNothing);

    // Trying to log in shows the same reason as the field's error.
    await _enterCredentials(tester);
    await tester.tap(_button);
    await tester.pumpAndSettle();
    expect(login.submissions, isEmpty);
    expect(find.text(reason), findsOneWidget);
    expect(
      tester.widget<InputDecorator>(_university).decoration.errorText,
      reason,
    );
    await _capturePreview(tester, 'login_universities_empty');

    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(calls, 2);
  });

  for (final (state, universities)
      in <(String, Future<List<University>> Function())>[
        ('a failed load', () async => throw const NetworkException()),
        ('an empty list', () async => const <University>[]),
      ]) {
    testWidgets('fits the institution field after $state on a narrow phone at '
        '2x text', (tester) async {
      var calls = 0;
      await _pumpLogin(
        tester,
        width: 320,
        height: 568,
        textScale: 2,
        universities: () {
          calls++;
          return universities();
        },
      );

      expect(tester.takeException(), isNull);
      // "Coba lagi" stays inside the field, on screen and tappable.
      final field = tester.getRect(_university);
      final retry = find.widgetWithText(TextButton, 'Coba lagi');
      final button = tester.getRect(retry);
      expect(button.left, greaterThanOrEqualTo(field.left));
      expect(button.right, lessThanOrEqualTo(field.right + 0.5));
      expect(field.right, lessThanOrEqualTo(320));
      await tester.tap(retry);
      await tester.pumpAndSettle();
      expect(calls, 2);
    });
  }

  testWidgets('does not log in without a university while the list loads', (
    tester,
  ) async {
    final login = await _pumpLogin(
      tester,
      settle: false,
      universities: () => Completer<List<University>>().future,
    );

    await _enterCredentials(tester);
    await tester.tap(_button);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(tester.takeException(), isNull);
    expect(login.submissions, isEmpty);
    expect(find.text('Pilih institusi pendidikan Anda.'), findsOneWidget);
  });

  testWidgets('shows the University field while universities load', (
    tester,
  ) async {
    await _pumpLogin(
      tester,
      settle: false,
      universities: () => Completer<List<University>>().future,
    );

    expect(
      find.descendant(
        of: _field('Institusi Pendidikan'),
        matching: find.byType(CircularProgressIndicator),
      ),
      findsOneWidget,
    );
    expect(_placeholderOpacity(tester, 'Institusi Pendidikan'), 1);
    await _capturePreview(tester, 'login_universities_loading');
  });

  testWidgets('opens the university picker without the keyboard', (
    tester,
  ) async {
    await _pumpLogin(tester);
    // Coming from the identifier field, with its keyboard up.
    final nim = find.widgetWithText(
      TextFormField,
      'Username (Nomor Identitas)',
    );
    await tester.showKeyboard(nim);
    expect(tester.testTextInput.isVisible, isTrue);
    final field = tester.getRect(_university);

    await tester.tap(_university);
    await tester.pumpAndSettle();
    expect(_picker, findsOneWidget);
    for (final university in _universities) {
      expect(_option(university.name), findsOneWidget);
    }
    // It opens right below the field, and the page stays where it was.
    expect(tester.getRect(_university), field);
    _expectBelowField(tester);
    // Nothing to scroll past: two universities fit with room to spare.
    expect(tester.getRect(_picker).height, lessThan(240));
    // Listed straight away: keyboard down, search not focused.
    EditableText input(Finder field) => tester.widget<EditableText>(
      find.descendant(of: field, matching: find.byType(EditableText)),
    );
    expect(tester.testTextInput.isVisible, isFalse);
    expect(input(_search).focusNode.hasFocus, isFalse);
    // The field it belongs to shows as active behind it.
    expect(tester.widget<InputDecorator>(_university).isFocused, isTrue);
    await _capturePreview(tester, 'picker_open');

    // Tapping the search brings the keyboard up; the list stays put.
    await tester.tap(_search);
    await tester.pump();
    expect(tester.testTextInput.isVisible, isTrue);
    _expectBelowField(tester);
    // The field's chevron points up at it meanwhile.
    AnimatedRotation chevron() => tester.widget<AnimatedRotation>(
      find.descendant(of: _university, matching: find.byType(AnimatedRotation)),
    );
    expect(chevron().turns, 0.5);

    // Picking straight from the list closes the picker and its keyboard,
    // and no field on the page takes the focus (or a keyboard) back.
    await tester.tap(_option('Institut Teknologi Bandung'));
    await tester.pumpAndSettle();
    expect(_picker, findsNothing);
    expect(tester.testTextInput.isVisible, isFalse);
    expect(input(nim).focusNode.hasFocus, isFalse);
    expect(_chosen('Institut Teknologi Bandung'), findsOneWidget);
    expect(tester.widget<InputDecorator>(_university).isFocused, isFalse);
    expect(chevron().turns, 0);
    await _capturePreview(tester, 'picker_chosen');
  });

  testWidgets('searches universities by name, ignoring case and spaces', (
    tester,
  ) async {
    final login = await _pumpLogin(
      tester,
      universities: () async => _manyUniversities,
    );
    await tester.tap(_university);
    await tester.pumpAndSettle();

    List<String> listed() => [
      for (final text in tester.widgetList<Text>(
        find.descendant(
          of: find.descendant(of: _picker, matching: find.byType(ListTile)),
          matching: find.byType(Text),
        ),
      ))
        text.data ?? text.textSpan!.toPlainText(),
    ];

    await tester.enterText(_search, '  TEKNOLOGI ');
    await tester.pump();
    expect(listed(), [
      'Institut Teknologi Bandung',
      'Institut Teknologi Sepuluh Nopember',
    ]);

    await tester.enterText(_search, 'jember');
    await tester.pump();
    expect(listed(), ['Politeknik Negeri Jember', 'Universitas Jember']);

    // With the keyboard up, the page lifts the field, and the list with it,
    // clear of the keyboard.
    tester.view.viewInsets = const FakeViewPadding(bottom: 300 * _pixelRatio);
    await tester.enterText(_search, 'gadjah   MADA');
    await tester.pumpAndSettle();
    expect(listed(), ['Universitas Gadjah Mada']);
    _expectBelowField(tester);
    expect(tester.getRect(_university).top, greaterThanOrEqualTo(32));
    final picker = tester.getRect(_picker);
    expect(picker.bottom, lessThanOrEqualTo(852 - 300 - 8 + 0.5));
    expect(picker.height, greaterThan(300));
    await _capturePreview(tester, 'picker_search');

    // Whatever the search finds, the list keeps its size and place.
    await tester.enterText(_search, 'Harvard');
    await tester.pump();
    expect(tester.getRect(_picker), picker);
    expect(listed(), isEmpty);
    expect(find.text('Institusi pendidikan tidak ditemukan'), findsOneWidget);
    expect(find.textContaining('“Harvard”'), findsOneWidget);
    await _capturePreview(tester, 'picker_no_results');

    // Clearing the search lists them all again.
    await tester.tap(find.byTooltip('Hapus pencarian'));
    await tester.pump();
    expect(tester.widget<TextField>(_search).controller!.text, isEmpty);
    expect(find.text('Institusi pendidikan tidak ditemukan'), findsNothing);
    expect(listed().take(2), [
      'Universitas Gadjah Mada',
      'Institut Teknologi Bandung',
    ]);

    // Picking a search result closes the keyboard with the picker.
    await tester.enterText(_search, 'bandung');
    await tester.pump();
    await tester.tap(_option('Institut Teknologi Bandung'));
    await tester.pumpAndSettle();
    expect(_picker, findsNothing);
    expect(tester.testTextInput.isVisible, isFalse);
    expect(_chosen('Institut Teknologi Bandung'), findsOneWidget);

    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    await _enterCredentials(tester);
    await tester.tap(_button);
    await tester.pumpAndSettle();
    expect(login.submissions, [(2, '1301223344', 'rahasia123')]);
  });

  testWidgets('keeps the previous choice when the picker is closed', (
    tester,
  ) async {
    final login = await _pumpLogin(tester);
    await _pickUniversity(tester, 'Universitas Gadjah Mada');

    final ways = <String, Future<void> Function()>{
      'tap outside': () => tester.tapAt(const Offset(196, 80)),
      'tap the field': () => tester.tapAt(tester.getCenter(_university)),
      'escape': () => tester.sendKeyEvent(LogicalKeyboardKey.escape),
      'back': () => tester.binding.handlePopRoute(),
    };
    for (final MapEntry(key: way, value: close) in ways.entries) {
      await tester.tap(_university);
      await tester.pumpAndSettle();
      // The current choice is marked.
      ListTile row(String name) => tester.widget<ListTile>(_option(name));
      expect(row('Universitas Gadjah Mada').selected, isTrue, reason: way);
      expect(row('Institut Teknologi Bandung').selected, isFalse);
      expect(
        find.descendant(
          of: _option('Universitas Gadjah Mada'),
          matching: find.byIcon(Icons.check_rounded),
        ),
        findsOneWidget,
      );
      if (way == 'tap outside') {
        await _capturePreview(tester, 'picker_selected');
      }

      // Searching, then leaving, changes nothing.
      await tester.enterText(_search, 'bandung');
      await tester.pump();
      await close();
      await tester.pumpAndSettle();
      expect(_picker, findsNothing, reason: way);
      expect(_chosen('Universitas Gadjah Mada'), findsOneWidget, reason: way);
      expect(tester.testTextInput.isVisible, isFalse, reason: way);
    }

    await _enterCredentials(tester);
    await tester.tap(_button);
    await tester.pumpAndSettle();
    expect(login.submissions, [(1, '1301223344', 'rahasia123')]);
  });

  testWidgets('opens the picker with the current choice in view', (
    tester,
  ) async {
    await _pumpLogin(tester, universities: () async => _manyUniversities);
    await tester.tap(_university);
    await tester.pumpAndSettle();
    // More than fits: the last one starts out of view.
    expect(_option('Universitas Lampung'), findsNothing);
    await tester.enterText(_search, 'lampung');
    await tester.pump();
    await tester.tap(_option('Universitas Lampung'));
    await tester.pumpAndSettle();

    await tester.tap(_university);
    await tester.pumpAndSettle();
    final row = tester.getRect(_option('Universitas Lampung'));
    expect(row.top, greaterThanOrEqualTo(tester.getRect(_search).bottom));
    expect(row.bottom, lessThanOrEqualTo(tester.getRect(_picker).bottom));
    expect(
      tester.widget<ListTile>(_option('Universitas Lampung')).selected,
      isTrue,
    );
    await _capturePreview(tester, 'picker_reveal');
  });

  for (final (width, height, textScale) in [
    (320.0, 568.0, 1.0),
    (320.0, 568.0, 2.0),
    (360.0, 640.0, 1.0),
    (393.0, 852.0, 1.3),
    (430.0, 932.0, 1.0),
    (768.0, 1024.0, 1.0),
    (852.0, 393.0, 1.0),
  ]) {
    final size = '${width.toInt()}x${height.toInt()}';
    testWidgets('fits the picker below the field on $size at ${textScale}x '
        'text, with or without the keyboard', (tester) async {
      await _pumpLogin(
        tester,
        width: width,
        height: height,
        textScale: textScale,
        universities: () async => _manyUniversities,
      );
      await tester.ensureVisible(_university);
      await tester.pumpAndSettle();
      await tester.tap(_university);
      await tester.pumpAndSettle();

      // Right below the field (the page scrolls it up a little where the
      // screen is short), clear of the status and gesture bars.
      expect(tester.takeException(), isNull);
      _expectBelowField(tester);
      final picker = tester.getRect(_picker);
      expect(picker.top, greaterThanOrEqualTo(32 + 8));
      expect(picker.bottom, lessThanOrEqualTo(height - 20 - 8 + 0.5));
      expect(picker.height, greaterThanOrEqualTo(200));
      expect(_option('Universitas Gadjah Mada'), findsOneWidget);
      final suffix = textScale == 1 ? '' : '_text${textScale.toString()}';
      await _capturePreview(tester, 'picker_$size$suffix');

      // The keyboard: the page lifts the field and its list above it, the
      // search and the first results still in view.
      final keyboard = math.min(300.0, height * 0.45);
      await tester.tap(_search);
      tester.view.viewInsets = FakeViewPadding(bottom: keyboard * _pixelRatio);
      await tester.pumpAndSettle();
      // Still typing into the search after the page moved.
      expect(tester.testTextInput.isVisible, isTrue);
      expect(
        tester
            .widget<EditableText>(
              find.descendant(of: _search, matching: find.byType(EditableText)),
            )
            .focusNode
            .hasFocus,
        isTrue,
      );
      await tester.enterText(_search, 'jember');
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final field = tester.getRect(_university);
      final shown = tester.getRect(_picker);
      expect(field.top, greaterThanOrEqualTo(32), reason: 'field in view');
      if (height > width) {
        _expectBelowField(tester);
      } else {
        // A phone on its side has too little room under the field: the list
        // reaches over the field's lower edge, never its name.
        expect(shown.top, greaterThan(field.center.dy + 10));
      }
      expect(shown.bottom, lessThanOrEqualTo(height - keyboard - 8 + 0.5));
      expect(
        tester.getRect(_search).bottom,
        lessThanOrEqualTo(height - keyboard),
      );
      expect(
        tester.getRect(_option('Politeknik Negeri Jember')).top,
        lessThan(height - keyboard),
      );
      await _capturePreview(tester, 'picker_$size${suffix}_keyboard');
    });
  }

  testWidgets('scrolls the whole page, backdrop included, above the keyboard', (
    tester,
  ) async {
    await _pumpLogin(tester, width: 360, height: 640);
    final backdrop = find.byType(LoginBackdrop);
    final password = find.widgetWithText(TextFormField, 'Password');
    final page = tester.getRect(backdrop);
    final logo = tester.getRect(_asset(_logo));
    expect(page, const Rect.fromLTWH(0, 0, 360, 640));

    tester.view.viewInsets = const FakeViewPadding(bottom: 300 * _pixelRatio);
    await tester.pumpAndSettle();
    await tester.showKeyboard(password);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(tester.getRect(password).bottom, lessThanOrEqualTo(640 - 300));
    // The page scrolled as one piece: the backdrop moved with the logo and
    // kept its full size.
    final scrolled = tester.getRect(backdrop);
    expect(scrolled.top, lessThan(0));
    expect(scrolled.size, page.size);
    expect(
      tester.getRect(_asset(_logo)).top,
      closeTo(logo.top + scrolled.top, 0.01),
    );
    await _capturePreview(tester, 'login_keyboard');

    // Dismissing the keyboard brings the page back to rest.
    FocusManager.instance.primaryFocus?.unfocus();
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    expect(tester.getRect(backdrop).top, closeTo(0, 0.01));
    expect(tester.getRect(_asset(_logo)).top, closeTo(logo.top, 0.01));
    await _capturePreview(tester, 'login_keyboard_dismissed');
  });

  for (final (width, height) in [
    (320.0, 568.0),
    (360.0, 640.0),
    (393.0, 852.0),
    (430.0, 932.0),
    (768.0, 1024.0),
  ]) {
    for (final textScale in [1.0, 1.3, 2.0]) {
      testWidgets('fits ${width.toInt()}x${height.toInt()} at ${textScale}x '
          'text', (tester) async {
        await _pumpLogin(
          tester,
          width: width,
          height: height,
          textScale: textScale,
        );
        expect(tester.takeException(), isNull);
        if (textScale != 1.3) {
          await _capturePreview(
            tester,
            'login_${width.toInt()}x${height.toInt()}'
            '${textScale == 1 ? '' : '_text${textScale.toInt()}'}',
          );
        }

        // Everything stays within the screen's width...
        for (final finder in [
          find.byType(LoginGlassCard),
          find.text('Masuk untuk melanjutkan'),
        ]) {
          final rect = tester.getRect(finder);
          expect(rect.left, greaterThanOrEqualTo(0));
          expect(rect.right, lessThanOrEqualTo(width));
        }
        // ...with a safe margin either side of the card.
        final card = tester.getRect(find.byType(LoginGlassCard));
        expect(card.left, greaterThanOrEqualTo(12));
        expect(card.right, lessThanOrEqualTo(width - 12));
        // ...and the button can be reached and tapped.
        await tester.ensureVisible(_button);
        await tester.pumpAndSettle();
        expect(_button.hitTestable(), findsOneWidget);
        expect(tester.getSize(_button).height, greaterThanOrEqualTo(48));
      });
    }
  }

  testWidgets('names the identifier after the chosen institution', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final login = await _pumpLogin(
      tester,
      universities: () async => _typedUniversities,
    );
    String spoken(String placeholder) => tester
        .getSemantics(
          find.descendant(
            of: find.widgetWithText(TextFormField, placeholder),
            matching: find.byType(EditableText),
          ),
        )
        .label;

    // Before a choice: the generic name.
    expect(find.text('Username (Nomor Identitas)'), findsOneWidget);

    await _pickUniversity(tester, 'Universitas Gadjah Mada');
    expect(find.text('Username (NIM)'), findsOneWidget);
    expect(spoken('Username (NIM)'), 'Username (NIM)');

    await _pickUniversity(tester, 'Pekerja Casual Regional I');
    expect(find.text('Username (Nomor Pekerja)'), findsOneWidget);
    expect(find.text('Username (NIM)'), findsNothing);
    expect(spoken('Username (Nomor Pekerja)'), 'Username (Nomor Pekerja)');

    // An institution sent without the name (an older server).
    await _pickUniversity(tester, 'Institut Teknologi Bandung');
    expect(find.text('Username (Nomor Identitas)'), findsOneWidget);

    expect(login.submissions, isEmpty);
    semantics.dispose();
  });

  testWidgets('a shown identifier message follows the new institution', (
    tester,
  ) async {
    final login = await _pumpLogin(
      tester,
      universities: () async => _typedUniversities,
    );
    await _pickUniversity(tester, 'Pekerja Casual Regional I');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'),
      'rahasia123',
    );
    await tester.tap(_button);
    await tester.pumpAndSettle();
    expect(find.text('Masukkan Nomor Pekerja Anda.'), findsOneWidget);

    await _pickUniversity(tester, 'Universitas Gadjah Mada');
    expect(find.text('Masukkan Nomor Pekerja Anda.'), findsNothing);
    expect(find.text('Masukkan NIM Anda.'), findsOneWidget);

    // Once filled, the next institution change clears the message, and the
    // login sends the institution and the identifier as before.
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Username (NIM)'),
      ' 00123A ',
    );
    await _pickUniversity(tester, 'Pekerja Casual Regional I');
    expect(find.textContaining('Masukkan'), findsNothing);
    await tester.tap(_button);
    await tester.pumpAndSettle();
    expect(login.submissions, [(3, '00123A', 'rahasia123')]);
  });

  testWidgets('changing the institution adds no message by itself', (
    tester,
  ) async {
    await _pumpLogin(tester, universities: () async => _typedUniversities);
    await _pickUniversity(tester, 'Universitas Gadjah Mada');
    await _pickUniversity(tester, 'Pekerja Casual Regional I');

    expect(find.textContaining('Masukkan'), findsNothing);
    expect(find.text('Username (Nomor Pekerja)'), findsOneWidget);
  });
}
