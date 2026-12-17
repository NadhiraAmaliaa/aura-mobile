import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_result.dart';
import '../../../../shared/utils/indo_date.dart';
import '../../../../shared/widgets/aura_form.dart';
import '../../../../shared/widgets/aura_notice.dart';
import '../../../../shared/widgets/aura_snack_bar.dart';
import '../../../../shared/widgets/aura_state_view.dart';
import '../../../leave/presentation/widgets/leave_request_visuals.dart';
import '../../data/late_arrival_providers.dart';
import '../../data/models/late_arrival_models.dart';
import '../late_arrival_today.dart';
import '../widgets/late_arrival_visuals.dart';

/// Read-only detail of one Izin Datang Terlambat notice from the history:
/// its date, when it was sent, the reason and the attachment, opened through
/// the authorized endpoint with the device viewer (never shown inline).
///
/// The notice comes from the history page (there is no detail endpoint);
/// without one the page says so.
class LateArrivalDetailScreen extends StatelessWidget {
  const LateArrivalDetailScreen({required this.notice, super.key});

  final LateArrivalNoticeModel? notice;

  @override
  Widget build(BuildContext context) {
    final notice = this.notice;
    return AuraPageScaffold(
      title: 'Detail Izin Datang Terlambat',
      body: SafeArea(
        top: false,
        child: notice == null
            ? const _MissingView()
            : _DetailBody(notice: notice),
      ),
    );
  }
}

class _DetailBody extends StatelessWidget {
  const _DetailBody({required this.notice});

  final LateArrivalNoticeModel notice;

  @override
  Widget build(BuildContext context) {
    final inset = AuraForm.pageInset(MediaQuery.sizeOf(context).width);
    final submitted = lateArrivalServerTime(notice.submittedAt, seconds: true);
    final zone = lateArrivalZoneName(notice.submittedAt);

    return ListView(
      padding: EdgeInsets.fromLTRB(inset, 8, inset, 24),
      children: [
        LeaveCardSurface(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const MergeSemantics(
                  child: Row(
                    children: [
                      LateArrivalTile(size: 56),
                      SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Izin Datang Terlambat',
                              style: TextStyle(
                                color: AuraForm.heading,
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0,
                              ),
                            ),
                            SizedBox(height: 6),
                            LateArrivalStatusPill.sent(),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                const _Divider(),
                _Row(
                  icon: Icons.calendar_today_outlined,
                  label: 'Tanggal',
                  child: Text(
                    formatIndoDateWithWeekday(notice.date),
                    style: LateArrivalText.value,
                  ),
                ),
                const _Divider(),
                _Row(
                  icon: Icons.schedule_rounded,
                  label: 'Waktu Pengajuan',
                  child: Text(
                    submitted == null
                        ? '-'
                        : zone == null
                        ? submitted
                        : '$submitted $zone',
                    style: LateArrivalText.value,
                  ),
                ),
                const _Divider(),
                _Row(
                  icon: Icons.sms_outlined,
                  label: 'Alasan',
                  child: Text(notice.reason, style: LateArrivalText.prose),
                ),
                if (notice.hasAttachment) ...[
                  const _Divider(),
                  _Row(
                    icon: Icons.attach_file_rounded,
                    label: 'Lampiran',
                    child: _AttachmentValue(notice: notice),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        const LateArrivalNotice(
          colors: AuraNotice.info,
          icon: Icons.info_outline_rounded,
          body:
              'Tanpa persetujuan Mentor; Mentor menerima pemberitahuan email. '
              'Pengajuan tidak dapat diubah atau dibatalkan.',
        ),
      ],
    );
  }
}

/// A label over its value beside an amber icon tile, read as one by screen
/// readers.
class _Row extends StatelessWidget {
  const _Row({required this.icon, required this.label, required this.child});

  final IconData icon;
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox.square(
            dimension: 36,
            child: DecoratedBox(
              decoration: const BoxDecoration(
                color: lateArrivalAmberTint,
                borderRadius: BorderRadius.all(Radius.circular(10)),
              ),
              child: Icon(icon, size: 19, color: lateArrivalAmber),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: LateArrivalText.label),
                const SizedBox(height: 2),
                child,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Divider extends StatelessWidget {
  const _Divider();

  @override
  Widget build(BuildContext context) =>
      const Divider(height: 1, thickness: 1, color: Color(0xFFE6ECF2));
}

/// The attachment's name and a "Lihat" button that downloads it through the
/// authorized endpoint and opens it with the device viewer. The button moves
/// below the name when both do not fit on one line.
class _AttachmentValue extends ConsumerStatefulWidget {
  const _AttachmentValue({required this.notice});

  final LateArrivalNoticeModel notice;

  @override
  ConsumerState<_AttachmentValue> createState() => _AttachmentValueState();
}

class _AttachmentValueState extends ConsumerState<_AttachmentValue> {
  bool _opening = false;

  static const _buttonLabelStyle = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w700,
    letterSpacing: 0,
  );

  Future<void> _open() async {
    if (_opening) return;
    setState(() => _opening = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final result = await ref
          .read(lateArrivalRepositoryProvider)
          .openAttachment(widget.notice);
      if (result case Failure(:final exception)) {
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            auraSnackBar(exception.message, tone: AuraSnackTone.error),
          );
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.notice.attachmentName;
    final button = OutlinedButton.icon(
      onPressed: _opening ? null : _open,
      icon: _opening
          ? const SizedBox.square(
              dimension: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.visibility_outlined, size: 18),
      label: const Text('Lihat', style: _buttonLabelStyle),
      style: OutlinedButton.styleFrom(
        foregroundColor: AuraForm.navy,
        side: const BorderSide(color: AuraForm.navy),
        shape: const StadiumBorder(),
        visualDensity: VisualDensity.compact,
      ),
    );
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 4,
      children: [
        Text(
          name == null || name.isEmpty ? 'Tersedia' : name,
          style: LateArrivalText.value,
        ),
        button,
      ],
    );
  }
}

/// Shown when the page is opened without a notice (e.g. restored on its
/// own): there is no endpoint to load one by id.
class _MissingView extends StatelessWidget {
  const _MissingView();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(32),
      children: const [
        SizedBox(height: 160),
        AuraStateIcon.empty(Icons.inbox_outlined),
        SizedBox(height: 16),
        Text(
          'Data Izin Datang Terlambat tidak ditemukan. Buka kembali dari '
          'riwayat pengajuan.',
          textAlign: TextAlign.center,
          style: AuraStateText.quiet,
        ),
      ],
    );
  }
}
