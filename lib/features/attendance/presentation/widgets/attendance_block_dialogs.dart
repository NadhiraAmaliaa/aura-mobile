import 'package:flutter/material.dart';

import '../../../../shared/widgets/aura_dialog.dart';

/// The action the user chose in the automatic date & time hard-block dialog.
enum AutoTimeBlockedChoice {
  /// OK — acknowledge and leave the attendance page (the clock is still manual).
  dismissed,

  /// Buka Pengaturan — open the system Date & Time settings.
  openSettings,
}

/// Shows the AGHRIS-style hard block for a manual device clock.
///
/// The dialog is non-dismissible (no barrier tap, no back button) so the user
/// must pick an action: [AutoTimeBlockedChoice.openSettings] to open the system
/// Date & Time screen, or [AutoTimeBlockedChoice.dismissed] (OK) which the
/// caller uses to navigate the user off the capture page. Attendance stays
/// blocked either way until the automatic clock (and time zone) is enabled.
Future<AutoTimeBlockedChoice> showAutoTimeBlockedDialog(BuildContext context) {
  return showDialog<AutoTimeBlockedChoice>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => PopScope(
      canPop: false,
      child: AuraAlertDialog(
        tone: AuraDialogTone.warning,
        icon: Icons.update_disabled_outlined,
        title: 'Tanggal & waktu tidak otomatis',
        message:
            'Aktifkan Tanggal & Waktu Otomatis serta Zona Waktu Otomatis '
            'untuk melakukan presensi.',
        actions: [
          AuraDialogAction(
            label: 'OK',
            style: AuraDialogActionStyle.secondary,
            onPressed: () => Navigator.of(
              dialogContext,
            ).pop(AutoTimeBlockedChoice.dismissed),
          ),
          AuraDialogAction(
            label: 'Buka Pengaturan',
            onPressed: () => Navigator.of(
              dialogContext,
            ).pop(AutoTimeBlockedChoice.openSettings),
          ),
        ],
      ),
    ),
  ).then((choice) => choice ?? AutoTimeBlockedChoice.dismissed);
}

/// Shows the hard block while no valid trusted-time anchor exists (fresh
/// install, or a post-reboot device that is still offline).
///
/// Reuses the auto-time navigation pattern: the dialog is non-dismissible (no
/// barrier tap, no back button) with a single OK action, after which the caller
/// navigates the user off the capture page. Reconnecting re-establishes the
/// anchor via the HTTP interceptor and clears the block.
Future<void> showTrustedTimeBlockedDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => PopScope(
      canPop: false,
      child: AuraAlertDialog(
        tone: AuraDialogTone.warning,
        icon: Icons.wifi_off_outlined,
        title: 'Waktu perangkat belum terverifikasi',
        message:
            'Hubungkan ke internet terlebih dahulu untuk memverifikasi waktu '
            'sebelum melakukan absensi.',
        actions: [
          AuraDialogAction(
            label: 'OK',
            onPressed: () => Navigator.of(dialogContext).pop(),
          ),
        ],
      ),
    ),
  );
}

/// Shows a blocking dialog when a mock/fake/simulated location is detected.
///
/// Reuses the trusted-time navigation pattern: the dialog is non-dismissible
/// (no barrier tap, no back button) with a single Mengerti action, after which
/// the caller navigates the user off the capture page. Attendance stays
/// blocked until a non-mocked fix succeeds.
Future<void> showMockLocationBlockedDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => PopScope(
      canPop: false,
      child: AuraAlertDialog(
        tone: AuraDialogTone.security,
        icon: Icons.gpp_bad_outlined,
        title: 'Lokasi tidak dapat diverifikasi',
        message:
            'Lokasi palsu terdeteksi. Presensi tidak dapat dilakukan '
            'karena lokasi Anda tidak dapat diverifikasi.\n\n'
            'Jika Anda menggunakan aplikasi Fake GPS atau Mock Location, '
            'nonaktifkan terlebih dahulu, lalu coba lagi.',
        actions: [
          AuraDialogAction(
            label: 'Mengerti',
            onPressed: () => Navigator.of(dialogContext).pop(),
          ),
        ],
      ),
    ),
  );
}
