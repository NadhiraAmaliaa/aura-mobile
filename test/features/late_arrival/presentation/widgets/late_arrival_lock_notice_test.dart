import 'package:aura_mobile/core/device/trusted_time_providers.dart';
import 'package:aura_mobile/core/device/trusted_time_service.dart';
import 'package:aura_mobile/features/attendance/data/models/attendance_models.dart';
import 'package:aura_mobile/features/late_arrival/data/models/late_arrival_models.dart';
import 'package:aura_mobile/features/late_arrival/presentation/widgets/late_arrival_lock_notice.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Trusted time the test moves by hand.
class _Clock implements TrustedTimeService {
  _Clock(this.current);

  DateTime current;

  @override
  Future<DateTime> now() async => current;

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

const _notice = LateArrivalNoticeModel(
  id: 3,
  date: '2026-12-14',
  reason: 'Ban motor bocor.',
  submittedAt: '2026-12-14T07:41:26+07:00',
);

AttendanceTodayModel _today({
  LateArrivalNoticeModel? notice = _notice,
  String date = '2026-12-14',
  String start = '08:00',
}) => AttendanceTodayModel(
  date: date,
  isWorkingDay: true,
  workHours: WorkHoursModel(start: start, end: '17:00'),
  lateArrivalNotice: notice,
);

Future<_Clock> _pump(
  WidgetTester tester,
  AttendanceTodayModel? today, {
  required DateTime at,
}) async {
  final clock = _Clock(at);
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        trustedTimeServiceProvider.overrideWith((ref) async => clock),
      ],
      child: MaterialApp(
        home: Scaffold(body: LateArrivalLockNotice(today: today)),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
  return clock;
}

const _activeTitle = 'Izin Datang Terlambat aktif';
const _activeBody = 'Check In hanya dapat dilakukan setelah pukul 08:00.';
const _unconfirmedTitle = 'Izin Datang Terlambat belum terkonfirmasi';

void main() {
  testWidgets('a notice locks: Check In opens after the start', (tester) async {
    await _pump(tester, _today(), at: DateTime(2026, 12, 14, 7, 45));
    expect(find.text(_activeTitle), findsOneWidget);
    expect(find.text(_activeBody), findsOneWidget);
    // Information only: it names Check In, not Check Out.
    expect(find.textContaining('Check Out'), findsNothing);
  });

  testWidgets('follows the Master Absensi start', (tester) async {
    await _pump(
      tester,
      _today(start: '07:30'),
      at: DateTime(2026, 12, 14, 7, 10),
    );
    expect(
      find.text('Check In hanya dapat dilakukan setelah pukul 07:30.'),
      findsOneWidget,
    );
  });

  testWidgets('a provisional notice says it is unconfirmed', (tester) async {
    await _pump(
      tester,
      _today(notice: _notice.copyWith(id: 0, unconfirmed: true)),
      at: DateTime(2026, 12, 14, 7, 45),
    );
    expect(find.text(_unconfirmedTitle), findsOneWidget);
    expect(
      find.text(
        'Check In dikunci sampai lewat pukul 08:00, atau sambungkan ke '
        'internet untuk memperbarui status.',
      ),
      findsOneWidget,
    );
    expect(find.text(_activeTitle), findsNothing);
  });

  testWidgets('shown through 08:00:00, gone on its own at 08:00:01', (
    tester,
  ) async {
    final clock = await _pump(
      tester,
      _today(),
      at: DateTime(2026, 12, 14, 7, 59, 58),
    );
    expect(find.text(_activeTitle), findsOneWidget);

    // Still 08:00:00 when an early timer fires: the lock holds.
    clock.current = DateTime(2026, 12, 14, 8);
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
    expect(find.text(_activeTitle), findsOneWidget);

    clock.current = DateTime(2026, 12, 14, 8, 0, 1);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(find.text(_activeTitle), findsNothing);
  });

  testWidgets('nothing after the start, without a notice, or for another '
      'day\'s snapshot', (tester) async {
    await _pump(tester, _today(), at: DateTime(2026, 12, 14, 8, 0, 1));
    expect(find.text(_activeTitle), findsNothing);

    await _pump(tester, _today(notice: null), at: DateTime(2026, 12, 14, 7));
    expect(find.text(_activeTitle), findsNothing);

    await _pump(tester, _today(), at: DateTime(2026, 12, 15, 7));
    expect(find.text(_activeTitle), findsNothing);

    await _pump(tester, null, at: DateTime(2026, 12, 14, 7));
    expect(find.byType(Text), findsNothing);
  });
}
