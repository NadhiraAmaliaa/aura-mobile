import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/routes.dart';
import '../../../../core/error/app_exception.dart';
import '../../../../shared/utils/indo_date.dart';
import '../../../../shared/widgets/aura_form.dart';
import '../../../../shared/widgets/aura_notice.dart';
import '../../../../shared/widgets/aura_snack_bar.dart';
import '../../../../shared/widgets/aura_state_view.dart';
import '../../../attendance/presentation/providers/attendance_dashboard_notifier.dart';
import '../../../attendance/presentation/providers/trusted_attendance_date_provider.dart';
import '../../../leave/presentation/widgets/leave_request_visuals.dart';
import '../../data/models/late_arrival_models.dart';
import '../late_arrival_today.dart';
import '../providers/late_arrival_list_notifier.dart';
import '../providers/late_arrival_submit_notifier.dart';
import '../widgets/late_arrival_clock.dart';
import '../widgets/late_arrival_visuals.dart';

/// Shown after "Perbarui Status" when the server still could not be reached.
const lateArrivalStatusNotUpdatedMessage =
    'Status belum dapat diperbarui. Pastikan perangkat terhubung ke internet.';

/// Shown after "Perbarui Status" when the server holds today's notice.
const lateArrivalConfirmedMessage = 'Izin Datang Terlambat terkonfirmasi.';

/// Izin Datang Terlambat (IDT), reached from the Izin page: today's notice
/// (send it, or its status and the check-in lock it sets) above the intern's
/// simple history (decision T4).
///
/// Today's state comes from the cached dashboard snapshot, which also carries
/// the notice for the offline check-in lock; the history is online only.
/// Pull to refresh reloads both.
class LateArrivalScreen extends ConsumerWidget {
  const LateArrivalScreen({super.key});

  /// How close to the end of the list the next history page is loaded.
  static const _loadMoreExtent = 200.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(lateArrivalListProvider);
    final inset = AuraForm.pageInset(MediaQuery.sizeOf(context).width);

    return AuraPageScaffold(
      title: 'Izin Datang Terlambat',
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          onRefresh: () => _refresh(ref),
          child: NotificationListener<ScrollNotification>(
            onNotification: (notification) {
              final metrics = notification.metrics;
              final state = list.value;
              if (state != null &&
                  state.hasMore &&
                  !state.isLoadingMore &&
                  state.loadMoreError == null &&
                  metrics.pixels >= metrics.maxScrollExtent - _loadMoreExtent) {
                ref.read(lateArrivalListProvider.notifier).loadMore();
              }
              return false;
            },
            child: ListView(
              // Pull to refresh also works while everything fits on screen.
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(inset, 8, inset, 24),
              children: [
                const _TodayCard(),
                const SizedBox(height: 24),
                const LateArrivalSectionHeading('Riwayat Pengajuan'),
                const SizedBox(height: 12),
                ..._history(ref, list),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Reloads today's snapshot in place (the card never flashes a spinner)
  /// and the history.
  static Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(lateArrivalListProvider);
    await Future.wait([
      ref.read(attendanceDashboardProvider.notifier).silentRefresh(),
      ref
          .read(lateArrivalListProvider.future)
          .then<void>((_) {}, onError: (Object _) {}),
    ]);
  }

  List<Widget> _history(WidgetRef ref, AsyncValue<LateArrivalListState> list) {
    final state = list.value;
    if (state == null) {
      if (list.hasError && !list.isLoading) {
        return [
          _HistoryError(
            message: _historyErrorMessage(list.error),
            onRetry: () => ref.invalidate(lateArrivalListProvider),
          ),
        ];
      }
      return const [_HistoryProgress()];
    }
    if (state.isEmpty) return const [_HistoryEmpty()];
    return [
      for (final (index, notice) in state.items.indexed) ...[
        if (index > 0) const SizedBox(height: 12),
        _HistoryCard(notice: notice),
      ],
      if (state.isLoadingMore)
        const _HistoryProgress()
      else if (state.loadMoreError != null)
        Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Center(
            child: AuraRetryButton(
              onPressed: () =>
                  ref.read(lateArrivalListProvider.notifier).loadMore(),
            ),
          ),
        ),
    ];
  }

  static String _historyErrorMessage(Object? error) => switch (error) {
    NetworkException() || RequestTimeoutException() =>
      'Riwayat belum dapat dimuat. Periksa koneksi internet Anda, lalu coba '
          'lagi.',
    AppException(:final message) => message,
    _ => 'Gagal memuat riwayat Izin Datang Terlambat.',
  };
}

/// Today's notice: the date and the Master Absensi start, then the action or
/// the status, as [lateArrivalToday] decides. Updates itself at the start.
class _TodayCard extends ConsumerStatefulWidget {
  const _TodayCard();

  @override
  ConsumerState<_TodayCard> createState() => _TodayCardState();
}

class _TodayCardState extends ConsumerState<_TodayCard> {
  bool _updating = false;

  @override
  Widget build(BuildContext context) {
    final dashboard = ref.watch(attendanceDashboardProvider);
    final currentDate = ref.watch(trustedAttendanceDateProvider).value;
    final today = dashboard.value?.today;

    if (today == null && dashboard.isLoading) {
      return const LeaveCardSurface(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 40),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }

    final start = today == null ? null : lateArrivalWorkStart(today);
    return LateArrivalClock(
      changesAt: start?.add(const Duration(seconds: 1)),
      builder: (context, now) => _content(
        lateArrivalToday(
          today: today,
          currentDate: currentDate,
          now: now,
          alreadyCheckedInMessage: lateArrivalAlreadyCheckedInMessage,
        ),
        now,
      ),
    );
  }

  Widget _content(LateArrivalToday view, DateTime now) {
    final startLabel = view.startLabel;
    final date = view.date;

    final Widget? pill = switch (view.status) {
      LateArrivalTodayStatus.sent => const LateArrivalStatusPill.sent(),
      LateArrivalTodayStatus.unconfirmed =>
        const LateArrivalStatusPill.unconfirmed(),
      LateArrivalTodayStatus.closed =>
        const LateArrivalStatusPill.unavailable(),
      LateArrivalTodayStatus.open || LateArrivalTodayStatus.unknown => null,
    };

    final Widget? notice = switch (view.status) {
      LateArrivalTodayStatus.open => null,
      LateArrivalTodayStatus.sent => LateArrivalNotice(
        colors: AuraNotice.warning,
        icon: Icons.lock_clock_outlined,
        title: 'Check In dibuka setelah pukul $startLabel',
        body: _sentBody(view.notice, startLabel),
      ),
      LateArrivalTodayStatus.unconfirmed => LateArrivalNotice(
        colors: AuraNotice.warning,
        icon: Icons.sync_problem_rounded,
        title: 'Status pengajuan belum terkonfirmasi',
        body:
            'Koneksi terputus sebelum server menjawab. Untuk sementara Check '
            'In dan Check Out dikunci sampai lewat pukul $startLabel.',
        action: 'Perbarui Status',
        onAction: _updateStatus,
        isBusy: _updating,
      ),
      LateArrivalTodayStatus.closed => LateArrivalNotice(
        colors: AuraNotice.info,
        icon: Icons.info_outline_rounded,
        body: view.closedReason!,
      ),
      LateArrivalTodayStatus.unknown => LateArrivalNotice(
        colors: AuraNotice.info,
        icon: Icons.info_outline_rounded,
        body: lateArrivalUnknownTodayMessage,
        action: 'Muat Ulang',
        onAction: _reload,
        isBusy: _updating,
      ),
    };

    final canSubmit = view.canSubmitAt(now);
    final Widget? button = switch (view.status) {
      LateArrivalTodayStatus.sent => null,
      LateArrivalTodayStatus.unconfirmed => AuraSubmitButton(
        label: 'Kirim Ulang Pengajuan',
        icon: Icons.refresh_rounded,
        onPressed: canSubmit ? _openForm : null,
      ),
      _ => AuraSubmitButton(
        label: 'Ajukan Izin Datang Terlambat',
        icon: Icons.more_time_rounded,
        onPressed: canSubmit ? _openForm : null,
      ),
    };

    return LeaveCardSurface(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MergeSemantics(
              child: Row(
                children: [
                  const LateArrivalTile(),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Hari ini', style: LateArrivalText.label),
                        const SizedBox(height: 2),
                        Text(
                          date == null ? '-' : formatIndoDateWithWeekday(date),
                          style: LateArrivalText.value,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            // The pill follows the start on its line, at the far end, and
            // moves below it when both do not fit (narrow phones, large text).
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                MergeSemantics(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.login_rounded,
                        size: 18,
                        color: AuraForm.navy,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text.rich(
                          TextSpan(
                            text: 'Jam masuk  ',
                            style: LateArrivalText.label,
                            children: [
                              TextSpan(
                                text: startLabel,
                                style: LateArrivalText.value,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                ?pill,
              ],
            ),
            if (notice != null) ...[const SizedBox(height: 14), notice],
            if (button != null) ...[const SizedBox(height: 16), button],
          ],
        ),
      ),
    );
  }

  static String _sentBody(LateArrivalNoticeModel? notice, String startLabel) {
    final submitted = lateArrivalServerTime(notice?.submittedAt);
    final lock =
        'Check In dan Check Out dapat dilakukan setelah pukul $startLabel '
        'dengan status Terlambat (mode Dinas tetap Hadir).';
    return submitted == null ? lock : 'Diajukan pukul $submitted. $lock';
  }

  void _openForm() => context.pushNamed(RouteNames.leaveLateArrivalSubmit);

  /// Asks the server for today's notice: it confirms a provisional one, or
  /// clears it when the notice was never stored.
  Future<void> _updateStatus() async {
    final messenger = ScaffoldMessenger.of(context);
    await _reload();
    if (!mounted) return;
    final notice = ref
        .read(attendanceDashboardProvider)
        .value
        ?.today
        .lateArrivalNotice;
    final (message, tone) = switch (notice) {
      null => (lateArrivalNotStoredMessage, AuraSnackTone.warning),
      LateArrivalNoticeModel(unconfirmed: true) => (
        lateArrivalStatusNotUpdatedMessage,
        AuraSnackTone.warning,
      ),
      _ => (lateArrivalConfirmedMessage, AuraSnackTone.success),
    };
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(auraSnackBar(message, tone: tone));
  }

  /// Reloads today's snapshot in place, and the history.
  Future<void> _reload() async {
    if (_updating) return;
    setState(() => _updating = true);
    try {
      await ref.read(attendanceDashboardProvider.notifier).silentRefresh();
      ref.invalidate(lateArrivalListProvider);
    } finally {
      if (mounted) setState(() => _updating = false);
    }
  }
}

/// One past notice: its date, when it was sent (and whether it has an
/// attachment) and the start of its reason. Opens the detail.
class _HistoryCard extends StatelessWidget {
  const _HistoryCard({required this.notice});

  final LateArrivalNoticeModel notice;

  @override
  Widget build(BuildContext context) {
    final submitted = lateArrivalServerTime(notice.submittedAt);
    return LeaveCardSurface(
      child: InkWell(
        borderRadius: LeaveCardSurface.borderRadius,
        onTap: () =>
            context.pushNamed(RouteNames.leaveLateArrivalDetail, extra: notice),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 8, 14),
          child: Row(
            children: [
              const LateArrivalTile(size: 44),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      lateArrivalShortDate(notice.date),
                      style: LateArrivalText.value,
                    ),
                    const SizedBox(height: 2),
                    Text.rich(
                      TextSpan(
                        text: submitted == null
                            ? 'Terkirim'
                            : 'Diajukan $submitted',
                        children: [
                          if (notice.hasAttachment) ...[
                            const TextSpan(text: '  ·  '),
                            const WidgetSpan(
                              alignment: PlaceholderAlignment.middle,
                              child: Icon(
                                Icons.attach_file_rounded,
                                size: 14,
                                color: AuraForm.bodyMuted,
                              ),
                            ),
                            const TextSpan(text: 'Lampiran'),
                          ],
                        ],
                      ),
                      style: LateArrivalText.label,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      notice.reason,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: LateArrivalText.label.copyWith(
                        color: AuraForm.heading,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                size: 28,
                color: AuraForm.navy,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HistoryProgress extends StatelessWidget {
  const _HistoryProgress();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 24),
      child: Center(child: CircularProgressIndicator()),
    );
  }
}

class _HistoryEmpty extends StatelessWidget {
  const _HistoryEmpty();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 24, horizontal: 16),
      child: Column(
        children: [
          AuraStateIcon.empty(Icons.inbox_outlined),
          SizedBox(height: 16),
          Text(
            'Belum ada riwayat Izin Datang Terlambat.',
            textAlign: TextAlign.center,
            style: AuraStateText.quiet,
          ),
        ],
      ),
    );
  }
}

class _HistoryError extends StatelessWidget {
  const _HistoryError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
      child: Column(
        children: [
          const AuraStateIcon.error(Icons.cloud_off_outlined),
          const SizedBox(height: 16),
          Text(
            message,
            textAlign: TextAlign.center,
            style: AuraStateText.message,
          ),
          const SizedBox(height: 16),
          AuraRetryButton(onPressed: onRetry),
        ],
      ),
    );
  }
}
