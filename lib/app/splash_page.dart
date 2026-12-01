import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/auth/presentation/providers/auth_notifier.dart';
import '../features/auth/presentation/providers/auth_state.dart';
import 'bootstrap/offline_bootstrap_provider.dart';
import 'startup_view.dart';

/// The splash: the AURA logo on the AURA backdrop, continuing the native launch
/// screen, for as long as startup needs before the first real page.
///
/// The router keeps the app here while the session is resolved on cold start
/// (token read + `/auth/me` validation) and, for a signed-in user, while the
/// offline bootstrap prepares their data (usually an instant cache hit; see
/// the router's redirect). Nothing on it moves or counts down: no status text
/// and no progress bar, just the logo until the next page fades in.
///
/// When one of those steps fails for good, the splash says so and offers a
/// retry, instead of an endless wait:
///
/// - the session could not be read (e.g. unreadable secure storage): nothing
///   is cleared, stored credentials stay intact for the next attempt;
/// - the offline data could not be prepared (typically offline on a fresh
///   login): the router brings the app here from Login or holds it here on a
///   cold start.
///
/// Riverpod retries a failed step automatically a couple of times first; the
/// splash keeps showing the plain logo meanwhile, so a failure that recovers
/// on its own never flashes on screen. A retry the user asked for keeps the
/// failure in place with a busy button until it settles.
class SplashPage extends ConsumerStatefulWidget {
  const SplashPage({super.key});

  /// Whether the plain splash (the logo alone, not a failure) is on screen:
  /// the startup page replacing it then takes over by dissolving a copy of it
  /// ([StartupReveal]) rather than by a cross-fade.
  static bool get showsPlainLogo => _SplashPageState._plainLogoOnScreen;

  @override
  ConsumerState<SplashPage> createState() => _SplashPageState();
}

/// A startup step the splash can report as failed.
enum _Step { session, preparation }

class _SplashPageState extends ConsumerState<SplashPage> {
  /// See [SplashPage.showsPlainLogo].
  static bool _plainLogoOnScreen = false;

  /// The step whose retry the user asked for last.
  _Step? _retried;

  @override
  void dispose() {
    _plainLogoOnScreen = false;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);

    // The step in trouble, if any, with its current state. A failed step
    // keeps its error while it is retried (automatically or on request).
    final (_Step, AsyncValue<Object?>)? failed;
    if (auth.hasError) {
      failed = (_Step.session, auth);
    } else if (auth.value is Authenticated) {
      final bootstrap = ref.watch(offlineBootstrapProvider);
      failed = bootstrap.hasError ? (_Step.preparation, bootstrap) : null;
    } else {
      failed = null;
    }

    final Widget content;
    switch (failed) {
      case (final step, final state) when !state.isLoading || _retried == step:
        content = switch (step) {
          _Step.session => StartupFailure(
            title: 'Gagal memuat sesi',
            message:
                'Terjadi kendala saat membaca data sesi di perangkat ini. '
                'Silakan coba lagi.',
            busy: state.isLoading,
            onRetry: () => _retry(step),
          ),
          _Step.preparation => StartupFailure(
            title: 'Gagal menyiapkan data offline',
            message:
                'Periksa koneksi internet Anda lalu coba lagi. Data ini '
                'diperlukan agar aplikasi dapat digunakan tanpa koneksi.',
            busy: state.isLoading,
            onRetry: () => _retry(step),
          ),
        };
      default:
        content = const StartupLogo();
    }
    _plainLogoOnScreen = content is StartupLogo;

    return StartupScaffold(child: content);
  }

  void _retry(_Step step) {
    setState(() => _retried = step);
    switch (step) {
      case _Step.session:
        // Re-runs the session restore. Once per attempt: two taps landing
        // before the button turns busy must not restart it.
        if (ref.read(authProvider).isLoading) return;
        ref.invalidate(authProvider);
      case _Step.preparation:
        // Ignores a tap while an attempt is already in flight.
        ref.read(offlineBootstrapProvider.notifier).retry();
    }
  }
}
