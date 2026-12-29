import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:aura_mobile/features/auth/data/models/user_model.dart';
import 'package:aura_mobile/features/auth/presentation/providers/auth_notifier.dart';
import 'package:aura_mobile/features/auth/presentation/providers/auth_state.dart';
import 'package:aura_mobile/features/profile/presentation/screens/internship_info_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

const _intern = UserModel(
  id: 2,
  name: 'Bima Sakti Pratama',
  role: 'intern',
  intern: InternModel(
    id: 2,
    nim: '1301223344',
    status: 'active',
    university: 'Universitas Sumatera Utara',
    institutionType: InstitutionType.higherEducation,
    major: 'Teknik Informatika',
    program: 'Program Magang',
    division: 'Bagian Teknologi Informasi',
    startDate: '2026-02-02',
    endDate: '2026-07-31',
  ),
);

/// Long values everywhere, to check wrapping on narrow screens, and the
/// longest labels: an unknown institution type names both identifiers.
final _long = _intern.copyWith(
  name: 'Nadhira Amalia Putri dengan Nama yang Panjang',
  intern: _intern.intern!.copyWith(
    university: 'Institut Teknologi Sepuluh Nopember Surabaya',
    institutionType: null,
    major: 'Sistem Informasi dan Teknologi Komputer',
    division: 'Bagian Optimalisasi dan Pengembangan Operasional Regional',
  ),
);

class _FakeAuth extends AuthNotifier {
  _FakeAuth(this.user);

  final UserModel user;

  @override
  Future<AuthState> build() async => AuthState.authenticated(user);
}

const _pixelRatio = bool.fromEnvironment('PROFILE_PREVIEW') ? 2.0 : 1.0;

/// Pumps the page above a stub Profil page, as the app opens it.
Future<void> _pumpPage(
  WidgetTester tester, {
  UserModel user = _intern,
  double width = 393,
  double height = 852,
  double textScale = 1,
}) async {
  tester.view.physicalSize = Size(width * _pixelRatio, height * _pixelRatio);
  tester.view.devicePixelRatio = _pixelRatio;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final router = GoRouter(
    initialLocation: '/profile',
    routes: [
      GoRoute(
        path: '/profile',
        builder: (_, _) => const Scaffold(body: Text('Profil')),
      ),
      GoRoute(
        path: '/internship',
        builder: (_, _) => const InternshipInfoScreen(),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [authProvider.overrideWith(() => _FakeAuth(user))],
      child: MaterialApp.router(
        routerConfig: router,
        // The page keeps its light design whatever the app theme.
        themeMode: ThemeMode.dark,
        darkTheme: ThemeData.dark(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: RepaintBoundary(
            key: const ValueKey('internship-preview'),
            child: child,
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  unawaited(router.push('/internship'));
  await tester.pumpAndSettle();
}

/// Writes `build/profile-preview/<name>.png` when run with PROFILE_PREVIEW.
Future<void> _capturePreview(WidgetTester tester, String name) async {
  if (!const bool.fromEnvironment('PROFILE_PREVIEW')) return;
  await tester.runAsync(() async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey('internship-preview')),
    );
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await Directory('build/profile-preview').create(recursive: true);
    await File(
      'build/profile-preview/$name.png',
    ).writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

/// The white card holding [text].
Rect _cardRect(WidgetTester tester, String text) => tester.getRect(
  find
      .ancestor(
        of: find.text(text, skipOffstage: false),
        matching: find.byType(Material),
      )
      .first,
);

/// Scrolls the page down until [finder] is on screen.
Future<void> _reveal(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    120,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    // Real Roboto weights for previews; the test font is used otherwise.
    final fontDir = Platform.environment['PROFILE_PREVIEW_FONT_DIR'];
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

  testWidgets('shows every internship detail in two titled sections', (
    tester,
  ) async {
    await _pumpPage(tester);

    expect(find.text('Informasi Magang'), findsOneWidget);
    expect(find.byType(BackButton), findsOneWidget);
    for (final (label, value) in [
      ('Nama', 'Bima Sakti Pratama'),
      ('NIM', '1301223344'),
      ('Institusi Pendidikan', 'Universitas Sumatera Utara'),
      ('Program Studi', 'Teknik Informatika'),
      ('Program Magang', 'Program Magang'),
      ('Divisi', 'Bagian Teknologi Informasi'),
      ('Periode Magang', '2 Februari 2026 – 31 Juli 2026'),
      ('Status', 'Aktif'),
    ]) {
      final finder = find.text(value, skipOffstage: false);
      await _reveal(tester, finder.last);
      expect(find.text(label, skipOffstage: false), findsWidgets);
      expect(finder, findsWidgets, reason: label);
    }

    // Participant data first, the internship itself second.
    expect(find.text('Data Peserta'), findsOneWidget);
    expect(find.text('Detail Magang', skipOffstage: false), findsOneWidget);
    expect(
      _cardRect(tester, 'NIM').bottom,
      lessThan(_cardRect(tester, 'Divisi').top),
    );
    await _reveal(tester, find.textContaining('read-only'));
    expect(find.textContaining('data resmi dari admin'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'a school participant: NISN with its leading zeros, and Jurusan',
    (tester) async {
      await _pumpPage(
        tester,
        user: _intern.copyWith(
          intern: _intern.intern!.copyWith(
            nim: '0012345678',
            university: 'SMK Negeri 1 Medan',
            institutionType: InstitutionType.school,
            major: 'Akuntansi',
          ),
        ),
      );
      for (final (label, value) in [
        ('NISN', '0012345678'),
        ('Institusi Pendidikan', 'SMK Negeri 1 Medan'),
        ('Jurusan', 'Akuntansi'),
      ]) {
        expect(find.text(label, skipOffstage: false), findsOneWidget);
        expect(find.text(value, skipOffstage: false), findsOneWidget);
        expect(
          find.bySemanticsLabel(RegExp('^$label\\n$value\$')),
          findsOneWidget,
        );
      }
      expect(find.text('NIM', skipOffstage: false), findsNothing);
      expect(find.text('Program Studi', skipOffstage: false), findsNothing);
    },
  );

  testWidgets('nothing on the page can be edited', (tester) async {
    await _pumpPage(tester);
    expect(find.byType(EditableText, skipOffstage: false), findsNothing);
    expect(find.byIcon(Icons.edit_outlined, skipOffstage: false), findsNothing);
    expect(find.byIcon(Icons.lock_outline, skipOffstage: false), findsOne);
  });

  testWidgets('a type without study programs leaves out that row', (
    tester,
  ) async {
    await _pumpPage(
      tester,
      user: _intern.copyWith(
        intern: _intern.intern!.copyWith(
          nim: '00123A',
          university: 'Pekerja Casual Regional I',
          institutionType: 'pekerja_casual',
          major: null,
          serverIdentifierLabel: 'Nomor Pekerja',
          usesStudyProgram: false,
        ),
      ),
    );
    expect(find.text('Nomor Pekerja'), findsOneWidget);
    expect(find.text('00123A'), findsOneWidget);
    for (final name in ['Program Studi', 'Jurusan', 'Prodi/Jurusan']) {
      expect(find.text(name, skipOffstage: false), findsNothing);
    }
    expect(
      find.byIcon(Icons.menu_book_outlined, skipOffstage: false),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('another type with study programs calls them Prodi/Jurusan', (
    tester,
  ) async {
    await _pumpPage(
      tester,
      user: _intern.copyWith(
        intern: _intern.intern!.copyWith(
          nim: 'REG-0001',
          institutionType: 'lembaga_pelatihan',
          major: 'Mekanisasi Pertanian',
          serverIdentifierLabel: 'Nomor Registrasi',
          usesStudyProgram: true,
          serverStudyProgramLabel: 'Prodi/Jurusan',
        ),
      ),
    );
    expect(find.text('Nomor Registrasi'), findsOneWidget);
    expect(find.text('Prodi/Jurusan', skipOffstage: false), findsOneWidget);
    expect(
      find.text('Mekanisasi Pertanian', skipOffstage: false),
      findsOneWidget,
    );
  });

  testWidgets('a profile cached before the type names keeps NIM and Program '
      'Studi', (tester) async {
    // _intern has the type code only, as the current app cached it.
    await _pumpPage(tester);
    expect(find.text('NIM'), findsOneWidget);
    expect(find.text('Program Studi', skipOffstage: false), findsOneWidget);
    expect(
      find.text('Teknik Informatika', skipOffstage: false),
      findsOneWidget,
    );
  });

  testWidgets('missing details read as a dash', (tester) async {
    await _pumpPage(
      tester,
      user: const UserModel(id: 3, name: 'Aurelia Safanisa', role: 'intern'),
    );
    expect(find.text('Aurelia Safanisa'), findsOneWidget);
    // Nomor Identitas, Institusi Pendidikan, Program Studi/Jurusan, Program,
    // Divisi, Periode and Status.
    expect(find.text('-', skipOffstage: false), findsNWidgets(7));
    expect(find.text('Nomor Identitas', skipOffstage: false), findsOneWidget);
    expect(
      find.text('Program Studi/Jurusan', skipOffstage: false),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('a period with one known end shows a dash for the other', (
    tester,
  ) async {
    await _pumpPage(
      tester,
      user: _intern.copyWith(intern: _intern.intern!.copyWith(endDate: null)),
    );
    final period = find.text('2 Februari 2026 – -', skipOffstage: false);
    await _reveal(tester, period);
    expect(period, findsOneWidget);
  });

  for (final (status, label) in [
    ('active', 'Aktif'),
    ('upcoming', 'Akan Datang'),
    ('completed', 'Selesai'),
  ]) {
    testWidgets('status $status reads "$label", in a pill', (tester) async {
      await _pumpPage(
        tester,
        user: _intern.copyWith(
          intern: _intern.intern!.copyWith(status: status),
        ),
      );
      final pill = find.text(label, skipOffstage: false);
      await _reveal(tester, pill);
      expect(pill, findsOneWidget);
      // Read with its label by screen readers.
      expect(
        find.bySemanticsLabel(RegExp('^Status\\n$label\$')),
        findsOneWidget,
      );
    });
  }

  testWidgets('a legacy inactive status, no longer sent, reads "-"', (
    tester,
  ) async {
    await _pumpPage(
      tester,
      user: _intern.copyWith(
        intern: _intern.intern!.copyWith(status: 'inactive'),
      ),
    );
    final pill = find.text('-', skipOffstage: false);
    await _reveal(tester, pill);
    expect(pill, findsOneWidget);
    expect(find.text('Non Aktif', skipOffstage: false), findsNothing);
  });

  for (final viewport in [
    (width: 320.0, height: 568.0),
    (width: 360.0, height: 640.0),
    (width: 393.0, height: 852.0),
    (width: 430.0, height: 932.0),
    (width: 768.0, height: 1024.0),
  ]) {
    for (final scale in [1.0, 1.3, 2.0]) {
      testWidgets(
        'fits ${viewport.width}x${viewport.height} at text scale $scale',
        (tester) async {
          await _pumpPage(
            tester,
            user: _long,
            width: viewport.width,
            height: viewport.height,
            textScale: scale,
          );
          expect(tester.takeException(), isNull);

          // Cards keep inside the page gutters, centred on tablets.
          final card = _cardRect(tester, 'Nama');
          expect(card.left, greaterThanOrEqualTo(16));
          expect(card.right, lessThanOrEqualTo(viewport.width - 16));
          expect(card.center.dx, closeTo(viewport.width / 2, 0.5));
          // Long values wrap in full: nothing is cut short.
          expect(find.text(_long.name), findsOneWidget);
          expect(find.text('Nomor Identitas'), findsOneWidget);
          expect(
            find.text('Program Studi/Jurusan', skipOffstage: false),
            findsOneWidget,
          );
          await _capturePreview(
            tester,
            'internship_${viewport.width.toInt()}x${viewport.height.toInt()}'
            '@$scale',
          );

          final hint = find.textContaining('read-only');
          await _reveal(tester, hint);
          expect(
            tester.getRect(hint).bottom,
            lessThanOrEqualTo(viewport.height),
          );
          expect(tester.takeException(), isNull);
          await _capturePreview(
            tester,
            'internship_${viewport.width.toInt()}x${viewport.height.toInt()}'
            '@${scale}_end',
          );
        },
      );
    }
  }

  testWidgets('normal-length details (preview)', (tester) async {
    await _pumpPage(tester, width: 320, height: 568);
    await _capturePreview(tester, 'internship_320x568_normal');
    await _pumpPage(tester, height: 852);
    await _capturePreview(tester, 'internship_393x852_normal');
    expect(tester.takeException(), isNull);
  });
}
