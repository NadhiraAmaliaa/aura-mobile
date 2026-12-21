import 'dart:async';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/error/app_exception.dart';
import '../../../../core/files/attachment_file_selector.dart';
import '../../../../core/network/api_result.dart';
import '../../../../shared/widgets/aura_attachment_field.dart';
import '../../../../shared/widgets/aura_dialog.dart';
import '../../../../shared/widgets/aura_form.dart';
import '../../../../shared/widgets/aura_notice.dart';
import '../../../../shared/widgets/aura_snack_bar.dart';
import '../../../attendance/presentation/attendance_day.dart';
import '../../../attendance/presentation/providers/attendance_dashboard_notifier.dart';
import '../../../attendance/presentation/providers/trusted_attendance_date_provider.dart';
import '../../data/models/late_arrival_submission.dart';
import '../late_arrival_today.dart';
import '../providers/late_arrival_submit_notifier.dart';
import '../widgets/late_arrival_visuals.dart';

/// Shown once today's notice is stored.
const lateArrivalSubmittedMessage = 'Izin Datang Terlambat berhasil dikirim.';

/// The form for today's Izin Datang Terlambat notice: a required reason and
/// an optional attachment, sent after a confirmation.
///
/// Client-side checks mirror the backend `StoreLateArrivalNoticeRequest`
/// (reason 5–500 characters after trimming; a PDF or image up to 5 MB) for
/// immediate feedback; the server stays the source of truth and a 422 is
/// mapped back onto the fields. The date is the server's. A send whose outcome
/// could not be confirmed returns to the IDT page, which shows that status.
class LateArrivalSubmitScreen extends ConsumerStatefulWidget {
  const LateArrivalSubmitScreen({super.key});

  @override
  ConsumerState<LateArrivalSubmitScreen> createState() =>
      _LateArrivalSubmitScreenState();
}

class _LateArrivalSubmitScreenState
    extends ConsumerState<LateArrivalSubmitScreen> {
  static const _minReason = 5;
  static const _maxReason = 500;
  static const _maxAttachmentBytes = 5 * 1024 * 1024; // 5 MB, as the backend.

  final _formKey = GlobalKey<FormState>();
  final _reasonController = TextEditingController();

  XFile? _attachment;
  int _attachmentSize = 0;
  String? _attachmentError;

  // Field-keyed messages from a server 422, mirroring Laravel's shape.
  Map<String, List<String>> _serverErrors = {};

  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    // Sending again after an unconfirmed outcome starts from the same reason;
    // the attachment has to be picked again.
    final notice = ref
        .read(attendanceDashboardProvider)
        .value
        ?.today
        .lateArrivalNotice;
    if (notice != null && notice.unconfirmed) {
      _reasonController.text = notice.reason;
    }
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  String? _serverError(String field) {
    final messages = _serverErrors[field];
    return (messages == null || messages.isEmpty) ? null : messages.first;
  }

  void _clearServerError(String field) {
    if (_serverErrors.containsKey(field)) {
      setState(() => _serverErrors.remove(field));
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuraFormPage(
      title: 'Ajukan Izin Datang Terlambat',
      formKey: _formKey,
      children: [
        LateArrivalNotice(
          colors: AuraNotice.warning,
          icon: Icons.lock_clock_outlined,
          body:
              'Setelah pengajuan dikirim, Check In hanya dapat dilakukan '
              'setelah ${_startPhrase()}. Pengajuan tidak dapat dibatalkan.',
        ),
        const SizedBox(height: AuraForm.sectionGap),

        AuraLabeledField(
          label: 'Alasan Keterlambatan',
          isRequired: true,
          child: TextFormField(
            controller: _reasonController,
            enabled: !_isSubmitting,
            maxLines: 4,
            maxLength: _maxReason,
            textInputAction: TextInputAction.newline,
            style: AuraForm.inputStyle,
            decoration: const InputDecoration(
              hintText: 'Jelaskan alasan keterlambatan Anda',
            ),
            onChanged: (_) => _clearServerError('reason'),
            validator: (value) {
              final text = value?.trim() ?? '';
              if (text.isEmpty) return 'Alasan keterlambatan wajib diisi.';
              if (text.length < _minReason) {
                return 'Alasan keterlambatan minimal $_minReason karakter.';
              }
              if (text.length > _maxReason) {
                return 'Alasan keterlambatan maksimal $_maxReason karakter.';
              }
              return _serverError('reason');
            },
          ),
        ),
        const SizedBox(height: AuraForm.counterGap),

        // The label sits outside the panel, as on the other fields; the panel
        // keeps its own buttons, so the two are not merged for screen readers.
        const AuraFieldLabel('Lampiran (opsional)'),
        const SizedBox(height: AuraForm.labelGap),
        AuraAttachmentField(
          title: 'Bukti Pendukung',
          fileName: _attachment?.name,
          fileSize: _attachmentSize,
          errorText: _attachmentError ?? _serverError('attachment'),
          isRequired: false,
          enabled: !_isSubmitting,
          onPick: _pickAttachment,
          onRemove: () => setState(() {
            unawaited(discardAttachmentCopy(_attachment));
            _attachment = null;
            _attachmentSize = 0;
            _attachmentError = null;
            _serverErrors.remove('attachment');
          }),
        ),
        const SizedBox(height: AuraForm.sectionGap),

        AuraSubmitButton(
          label: 'Kirim Izin Datang Terlambat',
          icon: Icons.send_rounded,
          onPressed: _submit,
          isBusy: _isSubmitting,
        ),
      ],
    );
  }

  /// "pukul 08:00" from today's Master Absensi start, or "jam masuk" when it
  /// is not known on the device.
  String _startPhrase() {
    final today = ref.watch(attendanceDashboardProvider).value?.today;
    final currentDate = ref.watch(trustedAttendanceDateProvider).value;
    final start = today == null || isOtherAttendanceDay(today.date, currentDate)
        ? null
        : lateArrivalWorkStart(today);
    return start == null
        ? 'jam masuk'
        : 'pukul ${lateArrivalClockLabel(start)}';
  }

  Future<void> _pickAttachment() async {
    const typeGroup = XTypeGroup(
      label: 'Lampiran',
      extensions: ['pdf', 'jpg', 'jpeg', 'png', 'webp'],
      mimeTypes: ['application/pdf', 'image/jpeg', 'image/png', 'image/webp'],
      uniformTypeIdentifiers: [
        'com.adobe.pdf',
        'public.jpeg',
        'public.png',
        'org.webmproject.webp',
      ],
    );
    final XFile? file;
    final int size;
    try {
      file = await openFile(acceptedTypeGroups: [typeGroup]);
      if (file == null || !mounted) return;
      size = await file.length();
    } on Object {
      // Unreadable (a cloud document that cannot be downloaded, revoked
      // access): nothing is attached, and the user can pick again.
      if (mounted) {
        setState(() => _attachmentError = attachmentUnreadableMessage);
      }
      return;
    }
    if (!mounted) return;
    if (size > _maxAttachmentBytes) {
      setState(() => _attachmentError = 'Ukuran lampiran maksimal 5 MB.');
      return;
    }
    final replaced = _attachment;
    if (replaced != null && replaced.path != file.path) {
      unawaited(discardAttachmentCopy(replaced));
    }
    setState(() {
      _attachment = file;
      _attachmentSize = size;
      _attachmentError = null;
      _serverErrors.remove('attachment');
    });
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    // A rejected pick (too large) was never attached, so it does not block:
    // the attachment is optional.
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final confirmed = await _confirm();
    if (!confirmed || !mounted) return;

    final submission = LateArrivalSubmission(
      reason: _reasonController.text.trim(),
      attachment: _attachment == null ? null : File(_attachment!.path),
    );

    setState(() => _isSubmitting = true);
    try {
      final result = await ref
          .read(lateArrivalSubmitProvider.notifier)
          .submit(submission);
      if (!mounted) return;

      switch (result) {
        case Success():
          // Sent: the copy picked for it is no longer needed.
          unawaited(discardAttachmentCopy(_attachment));
          _showSnack(lateArrivalSubmittedMessage, tone: AuraSnackTone.success);
          context.pop();
        case Failure(:final exception):
          _onFailure(exception);
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  void _onFailure(AppException error) {
    if (error is ValidationException) {
      // A copy: entries are removed as fields change, and a 422 without
      // field errors carries an unmodifiable empty map.
      setState(() => _serverErrors = Map.of(error.errors));
      _formKey.currentState?.validate();
    }
    if (error.message == lateArrivalUnconfirmedMessage) {
      // Possibly stored: the IDT page shows the unconfirmed status, with
      // "Perbarui Status" and a resend.
      _showSnack(error.message, tone: AuraSnackTone.warning);
      // A resend starts from a new pick, so this copy is no longer needed.
      unawaited(discardAttachmentCopy(_attachment));
      context.pop();
      return;
    }
    _showSnack(error.message, tone: AuraSnackTone.error);
  }

  Future<bool> _confirm() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AuraAlertDialog(
        tone: AuraDialogTone.confirmation,
        icon: Icons.more_time_rounded,
        title: 'Kirim Izin Datang Terlambat?',
        message:
            'Pastikan informasi pengajuan sudah benar. Pengajuan tidak dapat '
            'dibatalkan.',
        actions: [
          AuraDialogAction(
            label: 'Batal',
            style: AuraDialogActionStyle.secondary,
            onPressed: () => Navigator.of(dialogContext).pop(false),
          ),
          AuraDialogAction(
            label: 'Kirim',
            onPressed: () => Navigator.of(dialogContext).pop(true),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  void _showSnack(String message, {required AuraSnackTone tone}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(auraSnackBar(message, tone: tone));
  }
}
