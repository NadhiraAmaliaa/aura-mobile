import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/providers/core_providers.dart';
import '../features/auth/presentation/providers/auth_notifier.dart';
import '../features/auth/presentation/providers/auth_state.dart';
import '../features/home/presentation/widgets/home_artwork.dart';

/// Gets Home's pictures ready while startup is busy with other things, so
/// Home opens complete instead of filling in picture by picture.
///
/// Sits above the router (see `AuraApp`), around every page:
///
/// - once the app's first frame is on screen, it starts decoding Home's
///   bundled artwork for this screen ([HomeArtwork.precache]);
/// - once a session is signed in (restored on a cold start, or right after a
///   fresh login), it starts fetching the user's photo too.
///
/// Both run alongside what startup waits for anyway (the session check and
/// the offline data), on the engine's background threads. Nothing waits for
/// them: Home opens as soon as startup is ready, and a picture still loading
/// then fades in there.
class HomePreparation extends ConsumerStatefulWidget {
  const HomePreparation({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<HomePreparation> createState() => _HomePreparationState();
}

class _HomePreparationState extends ConsumerState<HomePreparation> {
  bool _artworkStarted = false;

  /// The photo whose fetch was started last.
  String? _photoStarted;

  @override
  Widget build(BuildContext context) {
    final avatarPath = ref.watch(
      authProvider.select(
        (state) => switch (state.asData?.value) {
          Authenticated(:final user) => user.avatarUrl,
          _ => null,
        },
      ),
    );
    final photo = ref.watch(appEnvProvider).resolveAssetUrl(avatarPath);

    if (!_artworkStarted) {
      _artworkStarted = true;
      _onScreen(() => HomeArtwork.precache(context));
    }
    if (photo != null && photo != _photoStarted) {
      _photoStarted = photo;
      _onScreen(() => HomeArtwork.precacheAvatar(context, photo));
    }
    return widget.child;
  }

  /// Runs [start] after the current frame, and only once frames reach the
  /// screen: the splash holds back the app's first frame until its logo is
  /// decoded, and this must never compete with that.
  void _onScreen(Future<void> Function() start) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (!RendererBinding.instance.sendFramesToEngine) {
        // Still held back: the frame that releases it comes next.
        _onScreen(start);
        return;
      }
      unawaited(start());
    });
  }
}
