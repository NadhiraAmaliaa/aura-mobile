import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:aura_mobile/app/router/routes.dart';
import 'package:aura_mobile/core/error/app_exception.dart';
import 'package:aura_mobile/core/files/attachment_file_selector.dart';
import 'package:aura_mobile/core/network/api_result.dart';
import 'package:aura_mobile/features/leave/data/models/leave_models.dart';
import 'package:aura_mobile/features/leave/data/models/leave_submission.dart';
import 'package:aura_mobile/features/leave/presentation/providers/leave_submit_notifier.dart';
import 'package:aura_mobile/features/leave/presentation/screens/leave_submit_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

const _created = LeaveRequestModel(
  id: 7,
  requestNumber: 'LR-2026-0007',
  type: 'izin',
  typeLabel: 'Izin',
  reason: 'Keperluan keluarga',
  status: 'pending',
  statusLabel: 'Menunggu',
);

const _evidenceHint = 'PDF atau gambar (jpg, jpeg, png, webp), maksimal 5 MB.';
const _months = [
  'Januari',
  'Februari',
  'Maret',
  'April',
  'Mei',
  'Juni',
  'Juli',
  'Agustus',
  'September',
  'Oktober',
  'November',
  'Desember',
];

DateTime _today() {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
}

String _fullDate(DateTime date) =>
    '${date.day} ${_months[date.month - 1]} ${date.year}';

String _shortDate(DateTime date) =>
    '${date.day} ${_months[date.month - 1].substring(0, 3)} ${date.year}';

/// Records submissions instead of calling the repository. [gate] holds the
/// response back so the in-flight state can be inspected.
class _FakeSubmitNotifier extends LeaveSubmitNotifier {
  _FakeSubmitNotifier({this.result = const Success(_created)});

  final ApiResult<LeaveRequestModel> result;
  final submissions = <LeaveSubmission>[];
  Completer<void>? gate;

  @override
  Future<ApiResult<LeaveRequestModel>> submit(
    LeaveSubmission submission,
  ) async {
    submissions.add(submission);
    await gate?.future;
    return result;
  }
}

const _pixelRatio = bool.fromEnvironment('LEAVE_PREVIEW') ? 2.0 : 1.0;

void _setViewport(WidgetTester tester, double width, double height) {
  tester.view.physicalSize = Size(width * _pixelRatio, height * _pixelRatio);
  tester.view.devicePixelRatio = _pixelRatio;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// Pumps the form at `/leave/submit`, above a stub landing page so a
/// successful submission can pop back to it.
Future<_FakeSubmitNotifier> _pumpForm(
  WidgetTester tester, {
  double width = 393,
  double height = 852,
  double textScale = 1,
  _FakeSubmitNotifier? notifier,
}) async {
  _setViewport(tester, width, height);
  final fake = notifier ?? _FakeSubmitNotifier();
  final router = GoRouter(
    initialLocation: '${RoutePaths.leave}/${RoutePaths.leaveSubmit}',
    routes: [
      GoRoute(
        path: RoutePaths.leave,
        name: RouteNames.leave,
        builder: (_, _) => const Scaffold(body: Text('Landing')),
        routes: [
          GoRoute(
            path: RoutePaths.leaveSubmit,
            name: RouteNames.leaveSubmit,
            builder: (_, _) => const LeaveSubmitScreen(),
          ),
        ],
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [leaveSubmitProvider.overrideWith(() => fake)],
      child: MaterialApp.router(
        routerConfig: router,
        // The form keeps its light design whatever the app theme.
        themeMode: ThemeMode.dark,
        darkTheme: ThemeData.dark(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: RepaintBoundary(
            key: const ValueKey('leave-preview'),
            child: child,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return fake;
}

/// Writes `build/leave-preview/<name>.png` when run with LEAVE_PREVIEW, for
/// visual comparison against the design reference.
Future<void> _capturePreview(WidgetTester tester, String name) async {
  if (!const bool.fromEnvironment('LEAVE_PREVIEW')) return;
  await tester.runAsync(() async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey('leave-preview')),
    );
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await Directory('build/leave-preview').create(recursive: true);
    await File(
      'build/leave-preview/$name.png',
    ).writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

/// The page's own scroll view; every text field adds a nested Scrollable.
final _pageScroll = find
    .descendant(
      of: find.byType(LeaveSubmitScreen),
      matching: find.byType(Scrollable),
    )
    .first;

/// Tappable surface of the empty date field at [index] (0 = Tanggal Mulai).
Finder _dateBox(int index) => find
    .ancestor(
      of: find.text('Pilih tanggal').at(index),
      matching: find.byType(InkWell),
    )
    .first;

/// Both empty date fields stack, Tanggal Mulai first, each as wide as the
/// text fields.
void _expectStackedDates(WidgetTester tester) {
  final reason = tester.getRect(find.byType(TextField).first);
  final start = tester.getRect(_dateBox(0));
  final end = tester.getRect(_dateBox(1));
  expect(end.top, greaterThan(start.bottom));
  for (final box in [start, end]) {
    expect(box.left, reason.left);
    expect(box.right, reason.right);
  }
}

/// Opens the first empty date field and accepts the picker's initial date,
/// the earliest one allowed.
Future<void> _pickFirstEmptyDate(WidgetTester tester) async {
  final field = find.text('Pilih tanggal').first;
  await tester.ensureVisible(field);
  await tester.pumpAndSettle();
  await tester.tap(field);
  await tester.pumpAndSettle();
  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
}

/// Opens the date picker from [field], types [date] in its input mode and
/// accepts it.
Future<void> _enterDate(
  WidgetTester tester,
  Finder field,
  DateTime date,
) async {
  await tester.ensureVisible(field);
  await tester.pumpAndSettle();
  await tester.tap(field);
  await tester.pumpAndSettle();
  await tester.tap(find.byIcon(Icons.edit_outlined));
  await tester.pumpAndSettle();
  await tester.enterText(
    find.descendant(
      of: find.byType(DatePickerDialog),
      matching: find.byType(TextField),
    ),
    '${date.month.toString().padLeft(2, '0')}/'
    '${date.day.toString().padLeft(2, '0')}/${date.year}',
  );
  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
}

Future<void> _tapSubmit(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Kirim Pengajuan'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Kirim Pengajuan'));
}

void main() {
  setUpAll(() async {
    // Real Roboto weights for previews; the test font is used otherwise.
    final fontDir = Platform.environment['LEAVE_PREVIEW_FONT_DIR'];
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

  testWidgets('keeps the AURA header, the selector and outside labels', (
    tester,
  ) async {
    await _pumpForm(tester);
    final appBar = tester.widget<AppBar>(find.byType(AppBar));
    expect(appBar.backgroundColor, Colors.transparent);
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.text('Ajukan Izin / Sakit'),
      ),
      findsOneWidget,
    );

    // Same two-segment control, Izin selected, recoloured pastel yellow.
    final selector = tester.widget<SegmentedButton<String>>(
      find.byType(SegmentedButton<String>),
    );
    expect(selector.selected, {'izin'});
    expect(selector.showSelectedIcon, isTrue);
    expect(
      selector.style!.backgroundColor!.resolve({WidgetState.selected}),
      const Color(0xFFFFEBC4),
    );
    expect(selector.style!.backgroundColor!.resolve({}), Colors.white);

    // Labels sit above the inputs, not inside their outline. Required fields
    // carry a "*"; the always-filled selector and optional fields carry none.
    for (final label in [
      'Jenis Pengajuan',
      'Alasan *',
      'Tanggal Mulai *',
      'Tanggal Selesai *',
      'Nomor Kontak',
      'Alamat Selama Izin',
    ]) {
      expect(find.text(label), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(InputDecorator),
          matching: find.text(label),
        ),
        findsNothing,
      );
    }
    expect(find.textContaining('opsional'), findsNothing);
    final error = ColorScheme.fromSeed(
      seedColor: const Color(0xFF174B76),
    ).error;
    for (final label in ['Alasan *', 'Tanggal Mulai *', 'Tanggal Selesai *']) {
      final span = tester.widget<Text>(find.text(label)).textSpan! as TextSpan;
      final marker = span.children!.single as TextSpan;
      expect(marker.text, ' *');
      expect(marker.style!.color, error);
    }
    for (final hint in [
      'Jelaskan alasan pengajuan Anda',
      'Masukkan nomor kontak',
      'Masukkan alamat selama izin',
    ]) {
      expect(find.text(hint), findsOneWidget);
    }
    expect(find.text('Lampiran Bukti'), findsOneWidget);
    expect(find.text(_evidenceHint), findsOneWidget);
    expect(find.text('Pilih Berkas'), findsOneWidget);
  });

  testWidgets('outside labels still name the inputs for screen readers', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    try {
      await _pumpForm(tester);
      final fields = find.byType(TextField);
      for (final (index, label) in [
        'Alasan',
        'Nomor Kontak',
        'Alamat Selama Izin',
      ].indexed) {
        final node = tester.getSemantics(fields.at(index));
        expect(node, isSemantics(isTextField: true));
        expect(node.label, contains(label));
      }
      for (final label in ['Tanggal Mulai', 'Tanggal Selesai']) {
        final node = tester.getSemantics(find.text('$label *'));
        expect(node, isSemantics(isButton: true, hasTapAction: true));
        expect(node.label, contains(label));
        expect(node.label, contains('Pilih tanggal'));
      }
    } finally {
      handle.dispose();
    }
  });

  testWidgets('empty submission shows the existing errors per type', (
    tester,
  ) async {
    final notifier = await _pumpForm(tester);
    await _tapSubmit(tester);
    await tester.pumpAndSettle();
    expect(find.text('Alasan wajib diisi.'), findsOneWidget);
    expect(find.text('Tanggal awal wajib diisi.'), findsOneWidget);
    expect(find.text('Tanggal akhir wajib diisi.'), findsOneWidget);
    // Evidence stays optional for izin.
    expect(
      find.text('Lampiran bukti wajib untuk pengajuan sakit.'),
      findsNothing,
    );
    expect(find.text('Lampiran Bukti'), findsOneWidget);

    await tester.ensureVisible(find.text('Sakit'));
    await tester.tap(find.text('Sakit'));
    await tester.pumpAndSettle();
    // Required marker for sakit.
    expect(find.text('Lampiran Bukti *'), findsOneWidget);
    await _tapSubmit(tester);
    await tester.pumpAndSettle();
    expect(
      find.text('Lampiran bukti wajib untuk pengajuan sakit.'),
      findsOneWidget,
    );
    expect(notifier.submissions, isEmpty);
  });

  testWidgets('date picker keeps its limits in AURA colours', (tester) async {
    await _pumpForm(tester);
    final tomorrow = _today().add(const Duration(days: 1));

    await tester.tap(find.text('Pilih tanggal').first);
    await tester.pumpAndSettle();
    final dialog = find.byType(DatePickerDialog);
    // Izin starts at H-1.
    expect(tester.widget<DatePickerDialog>(dialog).firstDate, tomorrow);
    expect(
      Theme.of(tester.element(dialog)).colorScheme.primary,
      ColorScheme.fromSeed(seedColor: const Color(0xFF174B76)).primary,
    );
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    // Shown in full while it fits, as on the Surat form.
    expect(find.text(_fullDate(tomorrow)), findsOneWidget);
    expect(find.text(_shortDate(tomorrow)), findsNothing);

    // Sakit may start today.
    await tester.tap(find.text('Sakit'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(_fullDate(tomorrow)));
    await tester.pumpAndSettle();
    expect(tester.widget<DatePickerDialog>(dialog).firstDate, _today());
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
  });

  testWidgets('keeps the character limits, counting only Alasan', (
    tester,
  ) async {
    await _pumpForm(tester);
    final fields = find.byType(TextField);
    expect(
      tester
          .widgetList<TextField>(fields)
          .map((field) => (field.maxLength, field.maxLines)),
      [(1000, 4), (30, 1), (500, 2)],
    );
    expect(find.text('0/1000'), findsOneWidget);
    expect(find.text('0/30'), findsNothing);
    expect(find.text('0/500'), findsNothing);

    // The hidden counters' limits still cut input off.
    for (final (index, limit) in [(1, 30), (2, 500)]) {
      await tester.enterText(fields.at(index), '1' * (limit + 10));
      await tester.pump();
      expect(
        tester.widget<TextField>(fields.at(index)).controller!.text,
        hasLength(limit),
      );
    }
  });

  testWidgets('restores the original input heights', (tester) async {
    await _pumpForm(tester);
    // Alasan's box ends where its counter line starts: M3 leaves a 4dp gap
    // between the outline and the counter text.
    final reason = tester.getRect(find.byType(TextField).first);
    expect(tester.getRect(find.text('0/1000')).top - 4 - reason.top, 128);
    // Without a counter, the other text fields are just their box.
    expect(tester.getSize(find.byType(TextField).at(1)).height, 56);
    expect(tester.getSize(find.byType(TextField).at(2)).height, 80);
    expect(tester.getSize(_dateBox(0)).height, 56);
    expect(tester.getSize(_dateBox(1)).height, 56);
  });

  testWidgets('puts the calendar icons on a light-blue badge', (tester) async {
    await _pumpForm(tester);
    final icons = find.byIcon(Icons.calendar_today_outlined);
    expect(icons, findsNWidgets(2));
    for (var index = 0; index < 2; index++) {
      final icon = icons.at(index);
      expect(tester.widget<Icon>(icon).color, const Color(0xFF0B2559));
      final badge = find
          .ancestor(of: icon, matching: find.byType(DecoratedBox))
          .first;
      expect(
        (tester.widget<DecoratedBox>(badge).decoration as BoxDecoration).color,
        const Color(0xFFE3EEFF),
      );
      // The attachment badge's 40dp square and 22dp icon, inside the 56dp
      // field 8dp from its top, bottom and end, with the icon centred on it.
      final box = tester.getRect(badge);
      final field = tester.getRect(_dateBox(index));
      expect(box.size, const Size.square(40));
      expect(tester.widget<Icon>(icon).size, 22);
      expect(box.top - field.top, 8);
      expect(field.bottom - box.bottom, 8);
      expect(field.right - box.right, 8);
      expect(tester.getCenter(icon), box.center);
    }
  });

  // At 320dp with 2x text a full date such as "11 November 2026" does not fit
  // on one line, with Roboto or the 1em-wide test font.
  testWidgets('shortens the month only when the full date does not fit', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    try {
      await _pumpForm(tester, width: 320, height: 568, textScale: 2);
      final tomorrow = _today().add(const Duration(days: 1));
      await _pickFirstEmptyDate(tester);
      expect(find.text(_shortDate(tomorrow)), findsOneWidget);
      expect(find.text(_fullDate(tomorrow)), findsNothing);
      expect(tester.takeException(), isNull);
      // Screen readers still hear the full date.
      expect(
        tester.getSemantics(find.text('Tanggal Mulai *')).label,
        contains(_fullDate(tomorrow)),
      );
    } finally {
      handle.dispose();
    }
  });

  // At 768 even the 1em-wide test font keeps "Pilih tanggal" on one line at
  // every scale, as Roboto does on phones.
  for (final scale in [1.0, 1.3, 2.0]) {
    testWidgets('date fields grow like Nomor Kontak at text scale $scale', (
      tester,
    ) async {
      await _pumpForm(tester, width: 768, height: 1024, textScale: scale);
      final contact = tester.getSize(find.byType(TextField).at(1)).height;
      expect(tester.getSize(_dateBox(0)).height, moreOrLessEquals(contact));
      expect(tester.getSize(_dateBox(1)).height, moreOrLessEquals(contact));
    });
  }

  // At 320dp with 2x text the Alasan error shares its line with the counter,
  // and the 1em-wide test font wraps "Kirim Pengajuan" (Roboto keeps it on
  // one line, which must look as before).
  testWidgets('wraps errors and the button label readably at 320dp, 2x', (
    tester,
  ) async {
    await _pumpForm(tester, width: 320, height: 568, textScale: 2);
    await _tapSubmit(tester);
    await tester.pumpAndSettle();

    final error = find.text('Alasan wajib diisi.');
    await tester.ensureVisible(error);
    await tester.pumpAndSettle();
    expect(
      tester.renderObject<RenderParagraph>(error).didExceedMaxLines,
      isFalse,
    );
    expect(
      tester.getRect(error).right,
      lessThanOrEqualTo(tester.getRect(find.text('0/1000')).left),
    );

    final label = find.text('Kirim Pengajuan');
    await tester.ensureVisible(label);
    await tester.pumpAndSettle();
    await _capturePreview(tester, 'submit_320x568@2.0_button');
    expect(tester.widget<Text>(label).textAlign, TextAlign.center);
    // Centred, and the pill grows around every line.
    final text = tester.getRect(label);
    final button = tester.getRect(find.byType(FilledButton));
    expect(text.center.dx, moreOrLessEquals(button.center.dx));
    expect(text.top, greaterThanOrEqualTo(button.top));
    expect(text.bottom, lessThanOrEqualTo(button.bottom));
    expect(tester.takeException(), isNull);
  });

  testWidgets('submits the same payload, shows progress, then returns', (
    tester,
  ) async {
    final notifier = _FakeSubmitNotifier()..gate = Completer<void>();
    await _pumpForm(tester, notifier: notifier);
    final tomorrow = _today().add(const Duration(days: 1));

    await tester.enterText(
      find.byType(TextFormField).at(0),
      '  Keperluan keluarga  ',
    );
    await _pickFirstEmptyDate(tester);
    await _pickFirstEmptyDate(tester);
    await tester.enterText(find.byType(TextFormField).at(1), '0812345678');
    await _tapSubmit(tester);
    await tester.pump();

    final submission = notifier.submissions.single;
    expect(submission.type, 'izin');
    expect(submission.reason, 'Keperluan keluarga');
    expect(submission.startDate, tomorrow);
    expect(submission.endDate, tomorrow);
    expect(submission.contactPhone, '0812345678');
    expect(submission.address, isNull);
    expect(submission.evidence, isNull);

    // In flight: spinner, button and inputs disabled.
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    expect(
      tester.widget<TextField>(find.byType(TextField).first).enabled,
      isFalse,
    );

    notifier.gate!.complete();
    await tester.pumpAndSettle();
    expect(find.text('Pengajuan berhasil dikirim.'), findsOneWidget);
    expect(
      find.widgetWithIcon(SnackBar, Icons.check_circle_outline_rounded),
      findsOneWidget,
    );
    expect(find.text('Landing'), findsOneWidget);
  });

  group('evidence', () {
    /// The picker answers with [path], or a document that cannot be read.
    void picker(WidgetTester tester, {String? path, bool fails = false}) {
      const channel = MethodChannel('plugins.flutter.io/file_selector');
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) async {
        if (fails) throw PlatformException(code: 'read_failed');
        return path == null ? null : [path];
      });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );
    }

    Future<void> pick(WidgetTester tester) async {
      await tester.ensureVisible(find.text('Pilih Berkas'));
      await tester.tap(find.text('Pilih Berkas'));
      for (var i = 0; i < 3; i++) {
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
      }
      await tester.pumpAndSettle();
    }

    File copyIn(Directory cache, int bytes) =>
        File(
            [
              cache.path,
              attachmentCopyFolder,
              'k9',
              'surat-dokter.pdf',
            ].join(Platform.pathSeparator),
          )
          ..createSync(recursive: true)
          ..writeAsBytesSync(Uint8List(bytes));

    testWidgets('a picked file is sent as before, then its copy deleted', (
      tester,
    ) async {
      final cache = Directory.systemTemp.createTempSync('leave-cache');
      addTearDown(() => cache.deleteSync(recursive: true));
      final copy = copyIn(cache, 1258291);
      picker(tester, path: copy.path);
      final notifier = await _pumpForm(tester);

      await pick(tester);
      expect(find.text('surat-dokter.pdf'), findsOneWidget);
      expect(find.text('1.2 MB'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).at(0), 'Keluarga');
      await _pickFirstEmptyDate(tester);
      await _pickFirstEmptyDate(tester);
      await _tapSubmit(tester);
      await tester.pumpAndSettle();
      // The deletion is real file I/O started under the fake clock.
      for (var i = 0; i < 4; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump();
      }

      expect(notifier.submissions.single.evidence?.path, copy.path);
      expect(find.text('Landing'), findsOneWidget);
      expect(copy.existsSync(), isFalse);
    });

    testWidgets('a file over 5 MB is refused with the existing message', (
      tester,
    ) async {
      final cache = Directory.systemTemp.createTempSync('leave-cache');
      addTearDown(() => cache.deleteSync(recursive: true));
      picker(tester, path: copyIn(cache, 5 * 1024 * 1024 + 1).path);
      await _pumpForm(tester);

      await pick(tester);
      expect(find.text('Ukuran lampiran maksimal 5 MB.'), findsOneWidget);
      expect(find.text('surat-dokter.pdf'), findsNothing);
    });

    testWidgets('an unreadable pick says so and attaches nothing', (
      tester,
    ) async {
      picker(tester, fails: true);
      await _pumpForm(tester);

      await pick(tester);
      expect(find.text(attachmentUnreadableMessage), findsOneWidget);
      expect(find.text('Pilih Berkas'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a cancelled pick changes nothing', (tester) async {
      picker(tester);
      await _pumpForm(tester);

      await pick(tester);
      expect(find.text('Pilih Berkas'), findsOneWidget);
      expect(find.text(attachmentUnreadableMessage), findsNothing);
      expect(find.text('Ukuran lampiran maksimal 5 MB.'), findsNothing);
    });
  });

  testWidgets('maps a 422 back onto its field', (tester) async {
    final notifier = _FakeSubmitNotifier(
      result: const Failure(
        ValidationException(
          message: 'Data tidak valid.',
          errors: {
            'start_date': ['Tanggal bentrok dengan pengajuan lain.'],
          },
        ),
      ),
    );
    await _pumpForm(tester, notifier: notifier);
    await tester.enterText(find.byType(TextFormField).at(0), 'Sakit gigi');
    await _pickFirstEmptyDate(tester);
    await _pickFirstEmptyDate(tester);
    await _tapSubmit(tester);
    await tester.pumpAndSettle();

    expect(notifier.submissions, hasLength(1));
    expect(find.text('Tanggal bentrok dengan pengajuan lain.'), findsOneWidget);
    expect(find.text('Data tidak valid.'), findsOneWidget);
    expect(find.byType(LeaveSubmitScreen), findsOneWidget);
  });

  // The error mapper gives a 422 without an "errors" map a const empty map;
  // changing any input afterwards used to throw while clearing its entry.
  testWidgets('keeps taking input after a 422 without field errors', (
    tester,
  ) async {
    final notifier = _FakeSubmitNotifier(
      result: const Failure(ValidationException(message: 'Data tidak valid.')),
    );
    await _pumpForm(tester, notifier: notifier);
    await tester.enterText(find.byType(TextFormField).at(0), 'Acara keluarga');
    await _pickFirstEmptyDate(tester);
    await _pickFirstEmptyDate(tester);
    await _tapSubmit(tester);
    await tester.pumpAndSettle();
    expect(notifier.submissions, hasLength(1));
    expect(find.text('Data tidak valid.'), findsOneWidget);

    // A later start date clears the end date, which is picked again.
    final tomorrow = _today().add(const Duration(days: 1));
    final dayAfter = tomorrow.add(const Duration(days: 1));
    await _enterDate(tester, find.text(_fullDate(tomorrow)).first, dayAfter);
    expect(find.text(_fullDate(dayAfter)), findsOneWidget);
    expect(find.text('Pilih tanggal'), findsOneWidget);
    await _pickFirstEmptyDate(tester);
    await tester.enterText(find.byType(TextFormField).at(1), '0812345678');
    await _tapSubmit(tester);
    await tester.pumpAndSettle();
    expect(notifier.submissions, hasLength(2));
    expect(notifier.submissions.last.startDate, dayAfter);
    expect(notifier.submissions.last.endDate, dayAfter);
    expect(notifier.submissions.last.contactPhone, '0812345678');

    // Switching the type clears its entry too.
    await tester.ensureVisible(find.text('Sakit'));
    await tester.tap(find.text('Sakit'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<SegmentedButton<String>>(find.byType(SegmentedButton<String>))
          .selected,
      {'sakit'},
    );
    expect(find.text('Lampiran Bukti *'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('validates Alasan even after it scrolls out of view', (
    tester,
  ) async {
    final notifier = await _pumpForm(tester);
    // Valid dates, so only the empty reason should block the submission.
    await _pickFirstEmptyDate(tester);
    await _pickFirstEmptyDate(tester);

    // A short viewport leaves Alasan far above the visible area once the
    // submit button is scrolled into view.
    _setViewport(tester, 393, 300);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Kirim Pengajuan'),
      100,
      scrollable: _pageScroll,
    );
    await tester.tap(find.text('Kirim Pengajuan'));
    await tester.pumpAndSettle();

    expect(
      notifier.submissions.map((submission) => submission.reason),
      isEmpty,
    );
    expect(find.text('Alasan wajib diisi.', skipOffstage: false), findsOne);
  });

  // The FlutterTest font draws every glyph 1em wide, far wider than Roboto,
  // so the measured upload layout falls back earlier here than on a device.
  // A wide page fits the action beside the copy even with that font; phone
  // widths are covered by the LEAVE_PREVIEW captures with real Roboto.
  testWidgets('stacks the dates on a wide page, pairs the upload action', (
    tester,
  ) async {
    await _pumpForm(tester, width: 768, height: 1024);
    _expectStackedDates(tester);
    expect(
      tester.getRect(find.text('Pilih Berkas')).left,
      greaterThan(tester.getRect(find.text(_evidenceHint)).right),
    );
  });

  testWidgets('captures previews of the filled and error states', (
    tester,
  ) async {
    await _pumpForm(tester, height: 1100);
    await _capturePreview(tester, 'submit_393');
    await _tapSubmit(tester);
    await tester.pumpAndSettle();
    await tester.drag(_pageScroll, const Offset(0, 2000));
    await tester.pumpAndSettle();
    await _capturePreview(tester, 'submit_393_errors');
    await tester.enterText(find.byType(TextFormField).at(0), 'Acara keluarga');
    await _pickFirstEmptyDate(tester);
    await _pickFirstEmptyDate(tester);
    await tester.drag(_pageScroll, const Offset(0, 2000));
    await tester.pumpAndSettle();
    await _capturePreview(tester, 'submit_393_filled');
    expect(tester.takeException(), isNull);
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
          await _pumpForm(
            tester,
            width: viewport.width,
            height: viewport.height,
            textScale: scale,
          );
          final name =
              'submit_${viewport.width.round()}x${viewport.height.round()}'
              '@$scale';
          await _capturePreview(tester, name);

          // Sakit with nothing filled in: every error on screen at once.
          await tester.tap(find.text('Sakit'));
          await tester.pumpAndSettle();
          await _tapSubmit(tester);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          // Shown in full, never cut off beside its counter.
          expect(
            tester
                .renderObject<RenderParagraph>(
                  find.text('Alasan wajib diisi.', skipOffstage: false),
                )
                .didExceedMaxLines,
            isFalse,
          );
          await _capturePreview(tester, '${name}_errors');

          // Every control stays inside the page gutters.
          for (final control in [
            find.byType(SegmentedButton<String>),
            ...List.generate(3, (index) => find.byType(TextField).at(index)),
            _dateBox(0),
            _dateBox(1),
            find.text('Pilih Berkas'),
            find.byType(FilledButton),
          ]) {
            final rect = tester.getRect(control);
            expect(rect.left, greaterThanOrEqualTo(16));
            expect(rect.right, lessThanOrEqualTo(viewport.width - 16));
          }

          _expectStackedDates(tester);

          // Picked dates, in full or shortened, never overflow either.
          await _pickFirstEmptyDate(tester);
          await _pickFirstEmptyDate(tester);
          expect(find.text('Pilih tanggal'), findsNothing);
          expect(tester.takeException(), isNull);
          await _capturePreview(tester, '${name}_dates');
        },
      );
    }
  }
}
