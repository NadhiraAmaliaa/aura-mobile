import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/auth/presentation/providers/auth_notifier.dart';
import 'startup_view.dart';

/// Shown while the session is being resolved on cold start (token read +
/// `/auth/me` validation). The router keeps the app here until [AuthNotifier]
/// settles into authenticated/unauthenticated — and, for a restored session,
/// until the offline bootstrap has completed (see the router's redirect).
///
/// It continues the native launch screen: the same centred AURA logo on the
/// same background, plus a slim progress bar only if startup runs long (see
/// [StartupProgress]).
///
/// If resolving fails outright — e.g. secure storage cannot be read — the
/// session is neither signed in nor signed out, so the router keeps the app
/// here and this page offers a retry instead of an endless wait. Nothing is
/// cleared: stored credentials stay intact for the next attempt. Loading wins
/// over error, so automatic and manual retries read as progress.
class SplashPage extends ConsumerWidget {
  const SplashPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    final failed = auth.hasError && !auth.isLoading;

    return StartupScaffold(
      child: failed
          ? StartupFailure(
              title: 'Gagal memuat sesi',
              message:
                  'Terjadi kendala saat membaca data sesi di perangkat ini. '
                  'Silakan coba lagi.',
              // Re-runs the session restore; the page shows progress again as
              // soon as it starts.
              onRetry: () => ref.invalidate(authProvider),
            )
          // A kept error while loading means a retry is running.
          : StartupProgress(immediate: auth.hasError),
    );
  }
}
