import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/presentation/providers/auth_notifier.dart';
import '../../features/auth/presentation/providers/auth_state.dart';
import '../startup_view.dart';
import 'offline_bootstrap_provider.dart';

/// Holds the signed-in app behind an overlay until the offline bootstrap has
/// completed for the current user (see [OfflineBootstrap]).
///
/// It wraps the router's navigator (see `AuraApp`), so it covers whatever page
/// is showing: in practice Home, the only page the router allows before the
/// bootstrap is ready. While the bootstrap is not ready:
///
/// - every tap, key and screen-reader focus is kept out of the app at once,
///   from the first frame, so nothing that needs the offline data is reachable;
/// - the visible overlay (Home dimmed, a small AURA card) only appears if the
///   preparation takes a while, so a start with the data already cached never
///   shows it;
/// - a failure shows in place, over Home, with a retry. Loading wins over a
///   kept error, so a retry (manual or automatic) reads as progress.
///
/// Readiness is [isOfflineBootstrapReady] for the signed-in user, the check the
/// router and the notification deep-link handler use too. Before sign-in (the
/// splash and login) nothing is held.
class BootstrapGate extends ConsumerWidget {
  const BootstrapGate({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authProvider).asData?.value;
    final bootstrap = ref.watch(offlineBootstrapProvider);
    final holding =
        session is Authenticated &&
        !isOfflineBootstrapReady(bootstrap, userId: session.user.id);

    return StartupHold(
      holding: holding,
      overlay: StartupOverlay(
        failed: bootstrap.hasError && !bootstrap.isLoading,
        // A kept error while loading means a retry is running.
        retrying: bootstrap.hasError,
        failureTitle: 'Gagal menyiapkan data offline',
        failureMessage:
            'Periksa koneksi internet Anda lalu coba lagi. Data ini '
            'diperlukan agar aplikasi dapat digunakan tanpa koneksi.',
        onRetry: () => ref.read(offlineBootstrapProvider.notifier).retry(),
      ),
      child: child,
    );
  }
}
