import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../startup_view.dart';
import 'offline_bootstrap_provider.dart';

/// Shown after a successful login while the minimum offline dataset is being
/// fetched and persisted for the authenticated user (see [OfflineBootstrap]),
/// and after a cold start whose preparation failed.
///
/// While preparing it looks exactly like the splash: the AURA logo, and a slim
/// progress bar only if it takes a while. If it fails — typically because the
/// device is offline on a fresh login — it explains why and offers a retry
/// here, during the login/bootstrap stage, rather than letting the user
/// discover it later inside the Attendance flow.
///
/// Loading wins over error: Riverpod keeps the last error while a retry (manual
/// or automatic) is in flight, and that attempt must read as progress.
class BootstrapPage extends ConsumerWidget {
  const BootstrapPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bootstrap = ref.watch(offlineBootstrapProvider);
    final failed = bootstrap.hasError && !bootstrap.isLoading;

    return StartupScaffold(
      child: failed
          ? StartupFailure(
              title: 'Gagal menyiapkan data offline',
              message:
                  'Periksa koneksi internet Anda lalu coba lagi. Data ini '
                  'diperlukan agar aplikasi dapat digunakan tanpa koneksi.',
              onRetry: () =>
                  ref.read(offlineBootstrapProvider.notifier).retry(),
            )
          // A kept error while loading means a retry is running.
          : StartupProgress(immediate: bootstrap.hasError),
    );
  }
}
