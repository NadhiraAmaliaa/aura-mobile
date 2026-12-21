import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:aura_mobile/app/router/routes.dart';
import 'package:aura_mobile/core/device/trusted_time_providers.dart';
import 'package:aura_mobile/core/device/trusted_time_service.dart';
import 'package:aura_mobile/core/error/app_exception.dart';
import 'package:aura_mobile/core/files/attachment_file_selector.dart';
import 'package:aura_mobile/core/network/api_result.dart';
import 'package:aura_mobile/features/attendance/data/models/attendance_models.dart';
import 'package:aura_mobile/features/attendance/presentation/providers/attendance_dashboard_notifier.dart';
import 'package:aura_mobile/features/attendance/presentation/providers/trusted_attendance_date_provider.dart';
import 'package:aura_mobile/features/late_arrival/data/late_arrival_providers.dart';
import 'package:aura_mobile/features/late_arrival/data/models/late_arrival_models.dart';
import 'package:aura_mobile/features/late_arrival/data/models/late_arrival_submission.dart';
import 'package:aura_mobile/features/late_arrival/data/repositories/late_arrival_repository.dart';
import 'package:aura_mobile/features/late_arrival/presentation/providers/late_arrival_submit_notifier.dart';
import 'package:aura_mobile/features/late_arrival/presentation/screens/late_arrival_detail_screen.dart';
import 'package:aura_mobile/features/late_arrival/presentation/screens/late_arrival_screen.dart';
import 'package:aura_mobile/features/late_arrival/presentation/screens/late_arrival_submit_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

const _date = '2026-12-14';
const _reason =
    'Ban motor bocor di jalan menuju kantor. Sedang menunggu tambal ban, '
    'perkiraan tiba pukul 08.30.';

const _summary = MonthlySummaryModel(month: '2026-12');

const _sentNotice = LateArrivalNoticeModel(
  id: 21,
  date: _date,
  reason: _reason,
  hasAttachment: true,
  attachmentName: 'foto-ban-bocor.jpg',
  submittedAt: '2026-12-14T07:41:26+07:00',
);

final _provisional = _sentNotice.copyWith(
  id: 0,
  hasAttachment: false,
  attachmentName: null,
  submittedAt: '2026-12-14T07:41:00+07:00',
  unconfirmed: true,
);

const _history = [
  _sentNotice,
  LateArrivalNoticeModel(
    id: 14,
    date: '2026-12-03',
    reason: 'Mengantar orang tua kontrol ke rumah sakit.',
    submittedAt: '2026-12-03T07:15:02+07:00',
  ),
  LateArrivalNoticeModel(
    id: 9,
    date: '2026-11-23',
    reason: 'Hujan deras dan banjir di jalan utama.',
    hasAttachment: true,
    attachmentName: 'banjir.pdf',
    submittedAt: '2026-11-23T06:58:40+07:00',
  ),
];

AttendanceTodayModel _today({
  LateArrivalNoticeModel? notice,
  String start = '08:00',
  bool workingDay = true,
  String? checkIn,
}) => AttendanceTodayModel(
  date: _date,
  isWorkingDay: workingDay,
  workHours: WorkHoursModel(start: start, end: '17:00'),
  attendance: checkIn == null
      ? null
      : AttendanceModel(
          id: 1,
          checkInTime: checkIn,
          status: 'present',
          statusLabel: 'Hadir',
        ),
  lateArrivalNotice: notice,
);

DateTime _at(int hour, int minute, [int second = 0]) =>
    DateTime(2026, 12, 14, hour, minute, second);

/// Trusted time the test moves by hand.
class _Clock implements TrustedTimeService {
  _Clock(this.current);

  DateTime current;

  @override
  Future<DateTime> now() async => current;

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

/// The cached dashboard: [today], swapped for [refreshed] by a silent refresh.
class _Dashboard extends AttendanceDashboardNotifier {
  _Dashboard(this.today, {this.refreshed});

  final AttendanceTodayModel? today;
  final AttendanceTodayModel? refreshed;
  int refreshes = 0;

  @override
  Future<AttendanceDashboardModel> build() {
    final today = this.today;
    if (today == null) return Completer<AttendanceDashboardModel>().future;
    return Future.value(
      AttendanceDashboardModel(today: today, summary: _summary),
    );
  }

  @override
  Future<void> silentRefresh() async {
    refreshes++;
    final next = refreshed;
    if (next != null) {
      state = AsyncData(
        AttendanceDashboardModel(today: next, summary: _summary),
      );
    }
  }
}

class _Repository implements LateArrivalRepository {
  _Repository(this.pages);

  /// Results by page number.
  final Map<int, ApiResult<LateArrivalListModel>> pages;
  final listed = <int>[];
  final opened = <LateArrivalNoticeModel>[];

  @override
  Future<ApiResult<LateArrivalListModel>> list({
    int? page,
    int? perPage,
  }) async {
    listed.add(page ?? 1);
    return pages[page ?? 1]!;
  }

  @override
  Future<ApiResult<void>> openAttachment(LateArrivalNoticeModel notice) async {
    opened.add(notice);
    return const Success<void>(null);
  }

  @override
  Future<ApiResult<LateArrivalNoticeModel>> submit(
    LateArrivalSubmission submission,
  ) => throw UnimplementedError('submitted through the notifier');
}

ApiResult<LateArrivalListModel> _page(
  List<LateArrivalNoticeModel> items, {
  int page = 1,
  bool hasMore = false,
}) => Success(
  LateArrivalListModel(
    items: items,
    pagination: LateArrivalPaginationModel(
      currentPage: page,
      total: items.length,
      lastPage: hasMore ? page + 1 : page,
      hasMore: hasMore,
    ),
  ),
);

class _Submit extends LateArrivalSubmitNotifier {
  _Submit(this.result, {this.gate});

  final ApiResult<LateArrivalNoticeModel> result;
  final Completer<void>? gate;
  final submissions = <LateArrivalSubmission>[];

  @override
  Future<void> build() async {}

  @override
  Future<ApiResult<LateArrivalNoticeModel>> submit(
    LateArrivalSubmission submission,
  ) async {
    submissions.add(submission);
    await gate?.future;
    return result;
  }
}

class _Harness {
  _Harness(this.container, this.router, this.clock, this.repository);

  final ProviderContainer container;
  final GoRouter router;
  final _Clock clock;
  final _Repository repository;

  _Dashboard get dashboard =>
      container.read(attendanceDashboardProvider.notifier) as _Dashboard;

  _Submit get submitter =>
      container.read(lateArrivalSubmitProvider.notifier) as _Submit;
}

const _idtPath = '/leave/izin-datang-terlambat';

Future<_Harness> _pump(
  WidgetTester tester, {
  AttendanceTodayModel? today,
  AttendanceTodayModel? refreshed,
  DateTime? now,
  Map<int, ApiResult<LateArrivalListModel>>? pages,
  ApiResult<LateArrivalNoticeModel> submitResult = const Success(_sentNotice),
  Completer<void>? submitGate,
  String location = _idtPath,
  Object? extra,
  double width = 393,
  double height = 852,
  double textScale = 1,
}) async {
  const pixelRatio = bool.fromEnvironment('LEAVE_PREVIEW') ? 2.0 : 1.0;
  tester.view.physicalSize = Size(width * pixelRatio, height * pixelRatio);
  tester.view.devicePixelRatio = pixelRatio;
  addTearDown(tester.view.reset);

  final clock = _Clock(now ?? _at(7, 40));
  final repository = _Repository(pages ?? {1: _page(_history)});
  final container = ProviderContainer(
    retry: (_, _) => null,
    overrides: [
      attendanceDashboardProvider.overrideWith(
        () => _Dashboard(today, refreshed: refreshed),
      ),
      trustedAttendanceDateProvider.overrideWithValue(const AsyncData(_date)),
      trustedTimeServiceProvider.overrideWith((ref) async => clock),
      lateArrivalRepositoryProvider.overrideWithValue(repository),
      lateArrivalSubmitProvider.overrideWith(
        () => _Submit(submitResult, gate: submitGate),
      ),
    ],
  );
  addTearDown(container.dispose);

  final router = GoRouter(
    initialLocation: '/leave',
    routes: [
      GoRoute(
        path: '/leave',
        name: RouteNames.leave,
        builder: (_, _) => const Scaffold(body: Text('Halaman Izin')),
        routes: [
          GoRoute(
            path: RoutePaths.leaveLateArrival,
            name: RouteNames.leaveLateArrival,
            builder: (_, _) => const LateArrivalScreen(),
            routes: [
              GoRoute(
                path: RoutePaths.leaveLateArrivalSubmit,
                name: RouteNames.leaveLateArrivalSubmit,
                builder: (_, _) => const LateArrivalSubmitScreen(),
              ),
              GoRoute(
                path: RoutePaths.leaveLateArrivalDetail,
                name: RouteNames.leaveLateArrivalDetail,
                builder: (_, state) => LateArrivalDetailScreen(
                  notice: switch (state.extra) {
                    final LateArrivalNoticeModel notice => notice,
                    _ => null,
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        routerConfig: router,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: RepaintBoundary(
            key: const ValueKey('idt-preview'),
            child: child!,
          ),
        ),
      ),
    ),
  );
  // Pushed as the app does (Izin page -> IDT -> form/detail).
  router.go(_idtPath);
  await _settle(tester);
  if (location != _idtPath) {
    unawaited(router.push(location, extra: extra));
    await _settle(tester);
  }
  return _Harness(container, router, clock, repository);
}

/// Lets async providers and the trusted clock resolve, and transitions end.
/// A loading spinner never settles, so time is advanced explicitly.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Writes `build/leave-preview/<name>.png` when run with LEAVE_PREVIEW.
Future<void> _capture(WidgetTester tester, String name) async {
  if (!const bool.fromEnvironment('LEAVE_PREVIEW')) return;
  await tester.runAsync(() async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey('idt-preview')),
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

Finder _button(String label) => find.ancestor(
  of: find.text(label),
  matching: find.byWidgetPredicate((widget) => widget is ButtonStyleButton),
);

VoidCallback? _onPressed(WidgetTester tester, String label) =>
    tester.widget<ButtonStyleButton>(_button(label).first).onPressed;

const _submitLabel = 'Ajukan Izin Datang Terlambat';
const _sendLabel = 'Kirim Izin Datang Terlambat';
const _formNotice =
    'Setelah pengajuan dikirim, Check In hanya dapat dilakukan setelah pukul '
    '08:00. Pengajuan tidak dapat dibatalkan.';

/// Answers the file picker with [path] (or a cancel when null).
void _pickerReturns(WidgetTester tester, String? path) {
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    const MethodChannel('plugins.flutter.io/file_selector'),
    (call) async => call.method == 'openFile' && path != null ? [path] : null,
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/file_selector'),
      null,
    ),
  );
}

/// Answers the file picker with a document that cannot be read.
void _pickerFails(WidgetTester tester) {
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    const MethodChannel('plugins.flutter.io/file_selector'),
    (call) async => throw PlatformException(code: 'read_failed'),
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/file_selector'),
      null,
    ),
  );
}

/// A copy as the Android attachment reader makes it, in its own folder.
File _readerCopy(Directory cache, String id, String name, int bytes) =>
    File(
        [
          cache.path,
          attachmentCopyFolder,
          id,
          name,
        ].join(Platform.pathSeparator),
      )
      ..createSync(recursive: true)
      ..writeAsBytesSync(Uint8List(bytes));

/// Lets the picker answer, then the picked file's size be read from disk
/// (real I/O, outside the fake clock).
Future<void> _pickedFileRead(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
  }
  await _settle(tester);
}

void main() {
  setUpAll(() async {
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

  group('IDT page, before sending', () {
    testWidgets('shows the date, the start and the action only', (
      tester,
    ) async {
      await _pump(tester, today: _today());
      await _capture(tester, 'idt_open');

      expect(find.text('Hari ini'), findsOneWidget);
      expect(find.text('Senin, 14 Desember 2026'), findsOneWidget);
      expect(
        find.textContaining('Jam masuk', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('Jam masuk  08:00', findRichText: true), findsOneWidget);
      expect(_onPressed(tester, _submitLabel), isNotNull);
      // No "Belum diajukan" badge and no blue information box.
      expect(find.text('Belum diajukan'), findsNothing);
      expect(find.byIcon(Icons.info_outline_rounded), findsNothing);
      expect(find.textContaining('Ajukan sebelum pukul'), findsNothing);
    });

    testWidgets('opens the form, then returns', (tester) async {
      final app = await _pump(tester, today: _today());
      await tester.tap(find.text(_submitLabel));
      await _settle(tester);
      expect(find.byType(LateArrivalSubmitScreen), findsOneWidget);
      expect(find.text(_formNotice), findsOneWidget);
      app.router.pop();
      await _settle(tester);
      expect(find.text(_submitLabel), findsOneWidget);
    });

    testWidgets('closes on its own once the start has passed', (tester) async {
      final app = await _pump(tester, today: _today(), now: _at(7, 59, 58));
      expect(_onPressed(tester, _submitLabel), isNotNull);

      app.clock.current = _at(8, 0, 1);
      await tester.pump(const Duration(seconds: 4));
      await _settle(tester);
      expect(find.text('Tidak tersedia'), findsOneWidget);
      expect(
        find.text(
          'Batas pengajuan adalah pukul 08:00. Silakan lakukan Check In '
          'seperti biasa.',
        ),
        findsOneWidget,
      );
      expect(_onPressed(tester, _submitLabel), isNull);
    });

    testWidgets('follows the Master Absensi start', (tester) async {
      await _pump(
        tester,
        today: _today(start: '07:30'),
        now: _at(7, 10),
      );
      expect(find.text('Jam masuk  07:30', findRichText: true), findsOneWidget);
    });

    for (final (name, today, reason) in [
      (
        'after the start',
        _today(),
        'Batas pengajuan adalah pukul 08:00. Silakan lakukan Check In '
            'seperti biasa.',
      ),
      (
        'on a non-working day',
        _today(workingDay: false),
        'Hari ini bukan hari kerja, sehingga Izin Datang Terlambat tidak '
            'diperlukan.',
      ),
      (
        'once checked in',
        _today(checkIn: '07:05'),
        lateArrivalAlreadyCheckedInMessage,
      ),
    ]) {
      testWidgets('is unavailable $name', (tester) async {
        await _pump(
          tester,
          today: today,
          now: name == 'after the start' ? _at(9, 15) : _at(7, 20),
        );
        if (name == 'after the start') await _capture(tester, 'idt_closed');
        expect(find.text('Tidak tersedia'), findsOneWidget);
        expect(find.text(reason), findsOneWidget);
        expect(_onPressed(tester, _submitLabel), isNull);
      });
    }

    testWidgets('a missing snapshot of today offers a reload', (tester) async {
      final app = await _pump(
        tester,
        today: _today().copyWith(date: '2026-12-13'),
      );
      expect(
        find.text(
          'Jadwal hari ini belum tersedia di perangkat. Sambungkan ke '
          'internet, lalu tarik layar ke bawah untuk memuat ulang.',
        ),
        findsOneWidget,
      );
      expect(_onPressed(tester, _submitLabel), isNull);
      await tester.tap(find.text('Muat Ulang'));
      await _settle(tester);
      expect(app.dashboard.refreshes, 1);
    });
  });

  group('IDT page, after sending', () {
    testWidgets('shows Terkirim and the check-in lock, without an action', (
      tester,
    ) async {
      await _pump(tester, today: _today(notice: _sentNotice));
      await _capture(tester, 'idt_sent');

      expect(find.text('Terkirim'), findsOneWidget);
      expect(find.text('Check In dibuka setelah pukul 08:00'), findsOneWidget);
      expect(
        find.text(
          'Diajukan pukul 07:41. Check In hanya dapat dilakukan setelah '
          'pukul 08:00 dengan status Terlambat (mode Dinas tetap Hadir).',
        ),
        findsOneWidget,
      );
      // The information names Check In only.
      expect(find.textContaining('Check Out'), findsNothing);
      expect(find.text(_submitLabel), findsNothing);
      expect(find.text('Kirim Ulang Pengajuan'), findsNothing);
    });

    testWidgets('an unconfirmed send offers a status update and a resend', (
      tester,
    ) async {
      final app = await _pump(
        tester,
        today: _today(notice: _provisional),
        refreshed: _today(notice: _sentNotice),
      );
      await _capture(tester, 'idt_unconfirmed');

      expect(find.text('Belum terkonfirmasi'), findsOneWidget);
      expect(find.text('Status pengajuan belum terkonfirmasi'), findsOneWidget);
      expect(_onPressed(tester, 'Kirim Ulang Pengajuan'), isNotNull);

      await tester.tap(find.text('Perbarui Status'));
      await _settle(tester);
      expect(app.dashboard.refreshes, 1);
      expect(find.text('Izin Datang Terlambat terkonfirmasi.'), findsOneWidget);
      expect(find.text('Terkirim'), findsOneWidget);
      expect(find.text('Kirim Ulang Pengajuan'), findsNothing);
    });

    testWidgets('a status update that cannot reach the server says so', (
      tester,
    ) async {
      await _pump(tester, today: _today(notice: _provisional));
      await tester.tap(find.text('Perbarui Status'));
      await _settle(tester);
      expect(
        find.text(
          'Status belum dapat diperbarui. Pastikan perangkat terhubung ke '
          'internet.',
        ),
        findsOneWidget,
      );
      expect(find.text('Belum terkonfirmasi'), findsOneWidget);
    });

    testWidgets('a notice the server never stored is cleared', (tester) async {
      await _pump(
        tester,
        today: _today(notice: _provisional),
        refreshed: _today(),
      );
      await tester.tap(find.text('Perbarui Status'));
      await _settle(tester);
      expect(find.text(lateArrivalNotStoredMessage), findsOneWidget);
      expect(_onPressed(tester, _submitLabel), isNotNull);
    });

    testWidgets('a resend starts from the same reason', (tester) async {
      await _pump(tester, today: _today(notice: _provisional));
      await tester.tap(find.text('Kirim Ulang Pengajuan'));
      await _settle(tester);
      expect(find.text(_reason), findsOneWidget);
    });

    testWidgets('no resend once the start has passed', (tester) async {
      await _pump(
        tester,
        today: _today(notice: _provisional),
        now: _at(8, 0, 1),
      );
      expect(_onPressed(tester, 'Kirim Ulang Pengajuan'), isNull);
    });
  });

  group('history', () {
    testWidgets('lists notices newest first and opens the detail', (
      tester,
    ) async {
      await _pump(tester, today: _today(notice: _sentNotice));
      await tester.scrollUntilVisible(find.text('Senin, 23 Nov 2026'), 120);
      await tester.pump();
      expect(find.text('Senin, 14 Des 2026'), findsOneWidget);
      expect(find.text('Kamis, 3 Des 2026'), findsOneWidget);
      expect(
        find.textContaining('Diajukan 07:15', findRichText: true),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.attach_file_rounded), findsNWidgets(2));

      await tester.tap(find.text('Kamis, 3 Des 2026'));
      await _settle(tester);
      expect(find.byType(LateArrivalDetailScreen), findsOneWidget);
      expect(
        find.text('Mengantar orang tua kontrol ke rumah sakit.'),
        findsOneWidget,
      );
      expect(find.text('07:15:02 WIB'), findsOneWidget);
      // No attachment, no Lampiran row.
      expect(find.text('Lihat'), findsNothing);
    });

    testWidgets('an empty history says so', (tester) async {
      await _pump(tester, today: _today(), pages: {1: _page(const [])});
      await tester.scrollUntilVisible(
        find.text('Belum ada riwayat Izin Datang Terlambat.'),
        120,
      );
      expect(find.text('Riwayat Pengajuan'), findsOneWidget);
      await _capture(tester, 'idt_empty');
    });

    testWidgets('a failed history offers a retry', (tester) async {
      final app = await _pump(
        tester,
        today: _today(),
        pages: {1: const Failure(NetworkException())},
      );
      final message = find.text(
        'Riwayat belum dapat dimuat. Periksa koneksi internet Anda, lalu '
        'coba lagi.',
      );
      await tester.scrollUntilVisible(message, 120);
      app.repository.pages[1] = _page(_history);
      await tester.tap(find.text('Coba lagi'));
      await _settle(tester);
      expect(message, findsNothing);
      expect(app.repository.listed, [1, 1]);
    });

    testWidgets('loads the next page near the end', (tester) async {
      final more = [
        for (var day = 1; day <= 6; day++)
          LateArrivalNoticeModel(
            id: 100 + day,
            date: '2026-10-${day.toString().padLeft(2, '0')}',
            reason: 'Alasan ke-$day',
            submittedAt: '2026-10-0${day}T07:00:00+07:00',
          ),
      ];
      final app = await _pump(
        tester,
        today: _today(),
        pages: {
          1: _page([..._history, ...more], hasMore: true),
          2: _page(const [
            LateArrivalNoticeModel(
              id: 3,
              date: '2026-09-28',
              reason: 'Halaman kedua',
              submittedAt: '2026-09-28T07:00:00+07:00',
            ),
          ], page: 2),
        },
      );
      await tester.scrollUntilVisible(find.text('Halaman kedua'), 200);
      expect(app.repository.listed, [1, 2]);
    });
  });

  group('detail', () {
    testWidgets('shows the notice and opens its attachment', (tester) async {
      final app = await _pump(
        tester,
        today: _today(notice: _sentNotice),
        location: '$_idtPath/detail',
        extra: _sentNotice,
      );
      await _capture(tester, 'idt_detail');
      expect(find.text('Detail Izin Datang Terlambat'), findsOneWidget);
      expect(find.text('Senin, 14 Desember 2026'), findsOneWidget);
      expect(find.text('07:41:26 WIB'), findsOneWidget);
      expect(find.text(_reason), findsOneWidget);
      expect(find.text('foto-ban-bocor.jpg'), findsOneWidget);
      expect(find.text('Terkirim'), findsOneWidget);
      // The reason reads as plain text; the other values keep their weight.
      FontWeight? weight(String text) =>
          tester.widget<Text>(find.text(text)).style?.fontWeight;
      expect(weight(_reason), FontWeight.w400);
      expect(weight('Senin, 14 Desember 2026'), FontWeight.w600);
      expect(weight('07:41:26 WIB'), FontWeight.w600);

      await tester.tap(find.text('Lihat'));
      await _settle(tester);
      expect(app.repository.opened, [_sentNotice]);
    });

    testWidgets('without a notice it says so', (tester) async {
      await _pump(tester, today: _today(), location: '$_idtPath/detail');
      expect(
        find.text(
          'Data Izin Datang Terlambat tidak ditemukan. Buka kembali dari '
          'riwayat pengajuan.',
        ),
        findsOneWidget,
      );
    });
  });

  group('form', () {
    Future<_Harness> openForm(
      WidgetTester tester, {
      AttendanceTodayModel? today,
      ApiResult<LateArrivalNoticeModel> result = const Success(_sentNotice),
      Completer<void>? gate,
    }) => _pump(
      tester,
      today: today ?? _today(),
      submitResult: result,
      submitGate: gate,
      location: '$_idtPath/ajukan',
    );

    testWidgets('states the lock with the dynamic start, then the fields', (
      tester,
    ) async {
      await openForm(tester);
      await _capture(tester, 'idt_form');
      expect(find.text('Ajukan Izin Datang Terlambat'), findsOneWidget);
      expect(find.text(_formNotice), findsOneWidget);
      // No title, no Terlambat/Dinas explanation in the box.
      expect(find.text('Check In dan Check Out akan terkunci'), findsNothing);
      expect(find.textContaining('Dinas'), findsNothing);
      expect(
        find.text('Alasan Keterlambatan *', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('Lampiran (opsional)'), findsOneWidget);
      expect(find.text('Bukti Pendukung'), findsOneWidget);
      expect(find.text(_sendLabel), findsOneWidget);
    });

    testWidgets('the box follows the Master Absensi start', (tester) async {
      await openForm(tester, today: _today(start: '07:30'));
      expect(
        find.text(
          'Setelah pengajuan dikirim, Check In hanya dapat dilakukan setelah '
          'pukul 07:30. Pengajuan tidak dapat dibatalkan.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('checks the reason before confirming', (tester) async {
      final app = await openForm(tester);
      await tester.ensureVisible(find.text(_sendLabel));
      await tester.tap(find.text(_sendLabel));
      await _settle(tester);
      expect(find.text('Alasan keterlambatan wajib diisi.'), findsOneWidget);
      expect(find.text('Kirim Izin Datang Terlambat?'), findsNothing);

      await tester.enterText(find.byType(TextFormField), '  abc  ');
      await tester.ensureVisible(find.text(_sendLabel));
      await tester.tap(find.text(_sendLabel));
      await _settle(tester);
      expect(
        find.text('Alasan keterlambatan minimal 5 karakter.'),
        findsOneWidget,
      );
      expect(find.text('Kirim Izin Datang Terlambat?'), findsNothing);
      expect(app.submitter.submissions, isEmpty);
    });

    testWidgets('confirms, sends the trimmed reason and returns', (
      tester,
    ) async {
      final app = await openForm(tester);
      await tester.enterText(find.byType(TextFormField), '  $_reason  ');
      await tester.ensureVisible(find.text(_sendLabel));
      await tester.tap(find.text(_sendLabel));
      await _settle(tester);
      await _capture(tester, 'idt_confirm');

      expect(find.text('Kirim Izin Datang Terlambat?'), findsOneWidget);
      expect(
        find.text(
          'Pastikan informasi pengajuan sudah benar. Pengajuan tidak dapat '
          'dibatalkan.',
        ),
        findsOneWidget,
      );
      expect(find.text('Batal'), findsOneWidget);

      // Cancelling sends nothing.
      await tester.tap(find.text('Batal'));
      await _settle(tester);
      expect(app.submitter.submissions, isEmpty);

      await tester.tap(find.text(_sendLabel));
      await _settle(tester);
      await tester.tap(find.text('Kirim'));
      await _settle(tester);
      final [submission] = app.submitter.submissions;
      expect(submission.reason, _reason);
      expect(submission.attachment, isNull);
      expect(find.text(lateArrivalSubmittedMessage), findsOneWidget);
      expect(find.byType(LateArrivalSubmitScreen), findsNothing);
      expect(find.byType(LateArrivalScreen), findsOneWidget);
    });

    testWidgets('busy while sending: one submission only', (tester) async {
      final gate = Completer<void>();
      final app = await openForm(tester, gate: gate);
      await tester.enterText(find.byType(TextFormField), _reason);
      await tester.ensureVisible(find.text(_sendLabel));
      await tester.tap(find.text(_sendLabel));
      await _settle(tester);
      await tester.tap(find.text('Kirim'));
      await tester.pump();
      expect(find.text(_sendLabel), findsNothing); // spinner in its place
      expect(
        tester.widget<TextFormField>(find.byType(TextFormField)).enabled,
        isFalse,
      );
      gate.complete();
      await _settle(tester);
      expect(app.submitter.submissions, hasLength(1));
    });

    testWidgets('attaches an optional file and removes it', (tester) async {
      final dir = Directory.systemTemp.createTempSync('idt-form');
      addTearDown(() => dir.deleteSync(recursive: true));
      final file = File(
        '${dir.path}${Platform.pathSeparator}foto-ban-bocor.jpg',
      )..writeAsBytesSync(Uint8List(1258291));
      _pickerReturns(tester, file.path);

      final app = await openForm(tester);
      await tester.ensureVisible(find.text('Pilih Berkas'));
      await tester.tap(find.text('Pilih Berkas'));
      await _pickedFileRead(tester);
      expect(find.text('foto-ban-bocor.jpg'), findsOneWidget);
      expect(find.text('1.2 MB'), findsOneWidget);
      await _capture(tester, 'idt_form_attachment');

      // Removed, then picked again.
      await tester.tap(find.byTooltip('Hapus lampiran'));
      await _settle(tester);
      expect(find.text('foto-ban-bocor.jpg'), findsNothing);
      await tester.ensureVisible(find.text('Pilih Berkas'));
      await tester.tap(find.text('Pilih Berkas'));
      await _pickedFileRead(tester);
      expect(find.text('foto-ban-bocor.jpg'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField), _reason);
      await tester.ensureVisible(find.text(_sendLabel));
      await tester.tap(find.text(_sendLabel));
      await _settle(tester);
      await tester.tap(find.text('Kirim'));
      await _settle(tester);
      expect(app.submitter.submissions.single.attachment?.path, file.path);
    });

    testWidgets('a file over 5 MB is refused but never blocks sending', (
      tester,
    ) async {
      final dir = Directory.systemTemp.createTempSync('idt-form');
      addTearDown(() => dir.deleteSync(recursive: true));
      final file = File('${dir.path}${Platform.pathSeparator}besar.pdf')
        ..writeAsBytesSync(Uint8List(5 * 1024 * 1024 + 1));
      _pickerReturns(tester, file.path);

      final app = await openForm(tester);
      await tester.ensureVisible(find.text('Pilih Berkas'));
      await tester.tap(find.text('Pilih Berkas'));
      await _pickedFileRead(tester);
      expect(find.text('Ukuran lampiran maksimal 5 MB.'), findsOneWidget);
      expect(find.text('besar.pdf'), findsNothing);
      expect(find.text('Pilih Berkas'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField), _reason);
      await tester.ensureVisible(find.text(_sendLabel));
      await tester.tap(find.text(_sendLabel));
      await _settle(tester);
      await tester.tap(find.text('Kirim'));
      await _settle(tester);
      expect(app.submitter.submissions.single.attachment, isNull);
    });

    testWidgets('an unreadable pick says so, attaches nothing, and the form '
        'still sends', (tester) async {
      _pickerFails(tester);

      final app = await openForm(tester);
      await tester.ensureVisible(find.text('Pilih Berkas'));
      await tester.tap(find.text('Pilih Berkas'));
      await _pickedFileRead(tester);
      expect(find.text(attachmentUnreadableMessage), findsOneWidget);
      expect(find.text('Pilih Berkas'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.enterText(find.byType(TextFormField), _reason);
      await tester.ensureVisible(find.text(_sendLabel));
      await tester.tap(find.text(_sendLabel));
      await _settle(tester);
      await tester.tap(find.text('Kirim'));
      await _settle(tester);
      expect(app.submitter.submissions.single.attachment, isNull);
    });

    testWidgets('a copy is deleted once replaced, removed or sent, and kept '
        'until then', (tester) async {
      final cache = Directory.systemTemp.createTempSync('idt-cache');
      addTearDown(() => cache.deleteSync(recursive: true));
      final first = _readerCopy(cache, 'a1', 'foto.jpg', 1000);
      final second = _readerCopy(cache, 'b2', 'surat.pdf', 2000);
      final third = _readerCopy(cache, 'c3', 'bukti.png', 3000);
      Future<void> pick(File file) async {
        _pickerReturns(tester, file.path);
        await tester.ensureVisible(find.text('Pilih Berkas'));
        await tester.tap(find.text('Pilih Berkas'));
        await _pickedFileRead(tester);
      }

      // Real file I/O started under the fake clock: let it run and land.
      Future<void> io() async {
        for (var i = 0; i < 4; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 100)),
          );
          await tester.pump();
        }
      }

      final app = await openForm(tester);
      await pick(first);
      // Replaced by another pick.
      await tester.tap(find.byTooltip('Hapus lampiran'));
      await _settle(tester);
      await io();
      expect(first.existsSync(), isFalse);

      await pick(second);
      expect(find.text('surat.pdf'), findsOneWidget);
      await tester.tap(find.byTooltip('Hapus lampiran'));
      await _settle(tester);
      await io();
      expect(second.existsSync(), isFalse);

      await pick(third);
      await tester.enterText(find.byType(TextFormField), _reason);
      await tester.ensureVisible(find.text(_sendLabel));
      await tester.tap(find.text(_sendLabel));
      await _settle(tester);
      // Still there while it is being sent.
      expect(third.existsSync(), isTrue);
      await tester.tap(find.text('Kirim'));
      await _settle(tester);
      await io();
      expect(app.submitter.submissions.single.attachment?.path, third.path);
      expect(third.existsSync(), isFalse);
    });

    testWidgets('maps a 422 back onto the reason', (tester) async {
      await openForm(
        tester,
        result: const Failure(
          ValidationException(
            message: 'Alasan keterlambatan maksimal 500 karakter.',
            errors: {
              'reason': ['Alasan keterlambatan maksimal 500 karakter.'],
            },
          ),
        ),
      );
      await tester.enterText(find.byType(TextFormField), _reason);
      await tester.ensureVisible(find.text(_sendLabel));
      await tester.tap(find.text(_sendLabel));
      await _settle(tester);
      await tester.tap(find.text('Kirim'));
      await _settle(tester);
      // Under the field and in the snackbar; the form stays.
      expect(
        find.text('Alasan keterlambatan maksimal 500 karakter.'),
        findsNWidgets(2),
      );
      expect(find.byType(LateArrivalSubmitScreen), findsOneWidget);
    });

    testWidgets('a server refusal stays on the form with its message', (
      tester,
    ) async {
      await openForm(
        tester,
        result: const Failure(
          ServerException(
            message: lateArrivalPendingAttendanceMessage,
            statusCode: 409,
          ),
        ),
      );
      await tester.enterText(find.byType(TextFormField), _reason);
      await tester.ensureVisible(find.text(_sendLabel));
      await tester.tap(find.text(_sendLabel));
      await _settle(tester);
      await tester.tap(find.text('Kirim'));
      await _settle(tester);
      expect(find.text(lateArrivalPendingAttendanceMessage), findsOneWidget);
      expect(find.byType(LateArrivalSubmitScreen), findsOneWidget);
    });

    testWidgets('an unconfirmed outcome returns to the status page', (
      tester,
    ) async {
      await openForm(
        tester,
        result: const Failure(
          NetworkException(message: lateArrivalUnconfirmedMessage),
        ),
      );
      await tester.enterText(find.byType(TextFormField), _reason);
      await tester.ensureVisible(find.text(_sendLabel));
      await tester.tap(find.text(_sendLabel));
      await _settle(tester);
      await tester.tap(find.text('Kirim'));
      await _settle(tester);
      expect(find.text(lateArrivalUnconfirmedMessage), findsOneWidget);
      expect(find.byType(LateArrivalSubmitScreen), findsNothing);
      expect(find.byType(LateArrivalScreen), findsOneWidget);
    });
  });

  group('responsive layout', () {
    for (final width in [320.0, 360.0, 393.0, 430.0]) {
      for (final textScale in [1.0, 1.3, 2.0]) {
        final size = '${width.round()}@$textScale';
        for (final (state, today) in [
          ('open', _today()),
          ('sent', _today(notice: _sentNotice)),
          ('unconfirmed', _today(notice: _provisional)),
        ]) {
          testWidgets('IDT page ($state) fits $size', (tester) async {
            await _pump(
              tester,
              today: today,
              width: width,
              height: 900,
              textScale: textScale,
            );
            expect(tester.takeException(), isNull);
            if (state == 'unconfirmed') {
              await _capture(tester, 'idt_${state}_$size');
            }
          });
        }

        testWidgets('form fits $size', (tester) async {
          await _pump(
            tester,
            today: _today(),
            location: '$_idtPath/ajukan',
            width: width,
            height: 900,
            textScale: textScale,
          );
          expect(tester.takeException(), isNull);
          await _capture(tester, 'idt_form_$size');
          await tester.ensureVisible(find.text(_sendLabel));
          await _settle(tester);
          expect(tester.takeException(), isNull);
        });

        testWidgets('detail fits $size', (tester) async {
          await _pump(
            tester,
            today: _today(),
            location: '$_idtPath/detail',
            extra: _sentNotice,
            width: width,
            height: 900,
            textScale: textScale,
          );
          expect(tester.takeException(), isNull);
          await _capture(tester, 'idt_detail_$size');
        });
      }
    }
  });
}
