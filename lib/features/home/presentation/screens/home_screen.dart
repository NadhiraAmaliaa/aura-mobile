import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/routes.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../../shared/theme/system_bars.dart';
import '../../../attendance/presentation/providers/attendance_dashboard_notifier.dart';
import '../../../attendance/presentation/widgets/rejected_attendance_notice.dart';
import '../../../auth/data/models/user_model.dart';
import '../../../auth/presentation/providers/auth_notifier.dart';
import '../../../auth/presentation/providers/auth_state.dart';
import '../widgets/home_artwork.dart';
import '../widgets/home_header.dart';
import '../widgets/home_layout.dart';
import '../widgets/home_menu_grid.dart';
import '../widgets/home_motivation_banner.dart';
import '../widgets/home_overview_card.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  // The supplied design is light; keep this palette local to Home.
  static final _theme = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: const Color(0xFF174B76),
      brightness: Brightness.light,
    ),
    scaffoldBackgroundColor: const Color(0xFFF5F8F8),
  );

  static const _sky = Color(0xFFE5EFFB);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(
      authProvider.select((state) {
        final session = state.asData?.value;
        return session is Authenticated ? session.user : null;
      }),
    );
    if (user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final avatarUrl = ref.watch(appEnvProvider).resolveAssetUrl(user.avatarUrl);
    final intern = user.intern;
    final gutter = HomeLayout.gutter(MediaQuery.sizeOf(context).width);
    final compact = HomeLayout.compact(context);
    final content = Padding(
      padding: EdgeInsets.fromLTRB(gutter, 8, gutter, 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: HomeLayout.maxContentWidth,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              HomeHeader(
                name: user.name,
                gutter: gutter,
                onLogout: () => ref.read(authProvider.notifier).logout(),
              ),
              HomeOverviewCard(
                name: user.name,
                avatarUrl: avatarUrl,
                nim: intern?.nim,
                identifierLabel: intern?.identifierLabel,
                division: intern?.division,
                program: intern?.program ?? intern?.university,
              ),
              SizedBox(height: compact ? 16 : 20),
              HomeMenuGrid(
                onProfile: () => context.push(RoutePaths.profile),
                onAttendance: () => context.push(RoutePaths.attendance),
                onLeave: () => context.push(RoutePaths.leave),
              ),
              SizedBox(height: compact ? 14 : 16),
              const HomeMotivationBanner(),
            ],
          ),
        ),
      ),
    );

    final page = Theme(
      data: _theme,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: auraSystemBars,
        child: Scaffold(
          body: DecoratedBox(
            decoration: const BoxDecoration(
              // Sky blue at the top, pale through the middle, and the same
              // blue again behind the plantation, where its misty mountains
              // melt into it.
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [_sky, Color(0xFFF5F8F8), _sky],
                stops: [0, 0.7, 1],
              ),
            ),
            child: SafeArea(
              // The plantation runs on under the navigation bar to the
              // screen's bottom edge. It is taller than the bar, so the
              // content above it always clears the bar.
              bottom: false,
              child: RefreshIndicator(
                // In place: the card keeps its times on screen while the pull
                // indicator shows the request, and swaps them only for new
                // data (a failed refresh keeps the last good snapshot).
                onRefresh: () => ref
                    .read(attendanceDashboardProvider.notifier)
                    .silentRefresh(),
                child: LayoutBuilder(
                  builder: (context, viewport) => SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    child: ConstrainedBox(
                      // At least a screen tall: the plantation sits on the
                      // bottom edge when everything fits, and below the
                      // content, never over it, when the page scrolls.
                      constraints: BoxConstraints(
                        minHeight: viewport.maxHeight,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Laid out exactly as inside the full safe area:
                          // it takes no measure from the navigation bar.
                          MediaQuery.removePadding(
                            context: context,
                            removeBottom: true,
                            child: content,
                          ),
                          const _Plantation(),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    // Tells about any offline capture the server rejected, over Home.
    return RejectedAttendanceNotice(child: page);
  }
}

/// The plantation landscape along the bottom of Home: decoration only, the
/// full width of the screen at the artwork's own proportions.
class _Plantation extends StatelessWidget {
  const _Plantation();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AspectRatio(
        aspectRatio: HomeArtwork.plantationPixels.aspectRatio,
        child: Image(
          image: HomeArtwork.of(context).plantation,
          fit: BoxFit.cover,
          excludeFromSemantics: true,
          filterQuality: FilterQuality.medium,
          frameBuilder: HomeArtwork.fadeInLate,
        ),
      ),
    );
  }
}
