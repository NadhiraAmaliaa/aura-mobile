import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/auth/presentation/providers/auth_notifier.dart';

/// Shown while the session is being resolved on cold start (token read +
/// `/auth/me` validation). The router keeps the app here until [AuthNotifier]
/// settles into authenticated/unauthenticated — and, for a restored session,
/// until the offline bootstrap has completed (see the router's redirect).
///
/// If resolving fails outright — e.g. secure storage cannot be read — the
/// session is neither signed in nor signed out, so the router keeps the app
/// here and this page offers a retry instead of an endless spinner. Nothing is
/// cleared: stored credentials stay intact for the next attempt. Loading wins
/// over error, so automatic and manual retries read as progress.
class SplashPage extends ConsumerWidget {
  const SplashPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final auth = ref.watch(authProvider);
    final failed = auth.hasError && !auth.isLoading;

    return Scaffold(
      body: Center(
        child: failed
            ? _RestoreFailure(theme: theme)
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.eco_rounded,
                    size: 64,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(height: 24),
                  const CircularProgressIndicator(),
                ],
              ),
      ),
    );
  }
}

class _RestoreFailure extends ConsumerWidget {
  const _RestoreFailure({required this.theme});

  final ThemeData theme;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Icon(
              Icons.error_outline_rounded,
              size: 64,
              color: theme.colorScheme.error,
            ),
            const SizedBox(height: 24),
            Text(
              'Gagal memuat sesi',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              'Terjadi kendala saat membaca data sesi di perangkat ini. '
              'Silakan coba lagi.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 24),
            FilledButton(
              // Re-runs the session restore; the page switches back to the
              // spinner as soon as it starts.
              onPressed: () => ref.invalidate(authProvider),
              child: const Text('Coba Lagi'),
            ),
          ],
        ),
      ),
    );
  }
}
