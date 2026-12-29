import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/utils/indo_date.dart';
import '../../../attendance/data/models/attendance_models.dart';
import '../../../attendance/presentation/attendance_day.dart';
import '../../../attendance/presentation/providers/attendance_dashboard_notifier.dart';
import '../../../attendance/presentation/providers/attendance_queue_controller.dart';
import '../../../attendance/presentation/providers/trusted_attendance_date_provider.dart';
import '../providers/home_dashboard_snapshot_provider.dart';
import 'home_artwork.dart';
import 'home_layout.dart';

class HomeOverviewCard extends StatelessWidget {
  const HomeOverviewCard({
    required this.name,
    required this.avatarUrl,
    required this.nim,
    required this.identifierLabel,
    required this.division,
    required this.program,
    super.key,
  });

  final String name;
  final String? avatarUrl;
  final String? nim;

  /// What [nim] is called at the participant's institution: NIM, NISN, the
  /// name its type sets, or "Nomor Identitas" while unknown.
  final String? identifierLabel;
  final String? division;
  final String? program;

  @override
  Widget build(BuildContext context) {
    final details = [
      if (nim != null && nim!.trim().isNotEmpty)
        '${identifierLabel ?? 'Nomor Identitas'}: $nim',
      if (division != null && division!.trim().isNotEmpty) division!,
      if (program != null && program!.trim().isNotEmpty) program!,
    ];
    final sizes = _CardSizes.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(sizes.radius),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2C6898), Color(0xFF194875)],
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x25224F78),
            blurRadius: 18,
            offset: Offset(0, 9),
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.all(sizes.padding),
        child: DefaultTextStyle(
          style: Theme.of(context).textTheme.bodyMedium!.copyWith(
            color: Colors.white,
            fontSize: sizes.detail,
            height: 1.3,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LayoutBuilder(
                builder: (context, constraints) {
                  final identity = Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: _maxLines,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: sizes.name,
                          fontWeight: FontWeight.w700,
                          height: 1.25,
                        ),
                      ),
                      for (final detail in details) ...[
                        const SizedBox(height: 2),
                        Text(
                          detail,
                          maxLines: _maxLines,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Color(0xFFDCEAF6)),
                        ),
                      ],
                    ],
                  );
                  final avatar = _Avatar(url: avatarUrl, size: sizes.avatar);
                  // Beside the details while they keep a readable width.
                  final besideWidth =
                      sizes.avatar + sizes.avatarGap + _minIdentityWidth;
                  if (constraints.maxWidth < besideWidth ||
                      HomeLayout.largeText(context)) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [avatar, const SizedBox(height: 12), identity],
                    );
                  }
                  return Row(
                    children: [
                      avatar,
                      SizedBox(width: sizes.avatarGap),
                      Expanded(child: identity),
                    ],
                  );
                },
              ),
              Padding(
                padding: EdgeInsets.symmetric(vertical: sizes.section),
                child: const Divider(height: 1, color: Color(0x337FAACB)),
              ),
              const _AttendanceSummary(),
              const _PendingNotice(),
            ],
          ),
        ),
      ),
    );
  }
}

/// Narrowest the name and details get beside the avatar before it moves above
/// them.
const _minIdentityWidth = 180.0;

/// Lines the name and each detail may take, normal and compact alike; a longer
/// one ends in an ellipsis (the full data is on the Profile screen).
const _maxLines = 2;

/// The card's sizes: the normal Home's, or a step smaller in Home's compact
/// composition ([HomeLayout.compact]), which keeps the same layout on narrow
/// phones instead of stacking it.
final class _CardSizes {
  const _CardSizes._({
    required this.padding,
    required this.radius,
    required this.avatar,
    required this.avatarGap,
    required this.name,
    required this.detail,
    required this.section,
    required this.dateGlyph,
    required this.dateIcon,
    required this.date,
    required this.timeGlyph,
    required this.timeIcon,
    required this.time,
    required this.label,
    required this.timeGap,
    required this.rule,
    required this.ruleMargin,
  });

  factory _CardSizes.of(BuildContext context) =>
      HomeLayout.compact(context) ? _compact : _normal;

  static const _normal = _CardSizes._(
    padding: 16,
    radius: 24,
    avatar: HomeArtwork.avatarSize,
    avatarGap: 14,
    name: 16,
    detail: 13,
    section: 12,
    dateGlyph: 15,
    dateIcon: 18,
    date: 14,
    timeGlyph: 18,
    timeIcon: 22,
    time: 22,
    label: 12,
    timeGap: 10,
    rule: 44,
    ruleMargin: 12,
  );

  static const _compact = _CardSizes._(
    padding: 14,
    radius: 22,
    avatar: 56,
    avatarGap: 12,
    name: 15,
    detail: 12.5,
    section: 10,
    dateGlyph: 14,
    dateIcon: 17,
    date: 13.5,
    timeGlyph: 16,
    timeIcon: 19,
    time: 20,
    label: 11.5,
    timeGap: 8,
    rule: 38,
    ruleMargin: 8,
  );

  final double padding;
  final double radius;
  final double avatar;
  final double avatarGap;
  final double name;
  final double detail;

  /// Space above and below the divider, and below the date.
  final double section;

  /// Radius of the date's disc, and its icon's size.
  final double dateGlyph;
  final double dateIcon;
  final double date;

  /// Radius of a time's disc, and its icon's size.
  final double timeGlyph;
  final double timeIcon;
  final double time;
  final double label;

  /// Between a time's disc and its text.
  final double timeGap;

  /// Height of the rule between the two times, and the space either side.
  final double rule;
  final double ruleMargin;
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.url, required this.size});

  final String? url;
  final double size;

  @override
  Widget build(BuildContext context) {
    final fallback = Icon(
      Icons.person,
      // 46dp at the normal size, in proportion when smaller.
      size: size * 46 / HomeArtwork.avatarSize,
      color: const Color(0xFF3F7296),
    );
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        clipBehavior: Clip.antiAlias,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: Color(0xFFE4EFF8),
        ),
        child: url == null
            ? fallback
            : Image(
                image: HomeArtwork.of(context).avatar(url!),
                width: size,
                height: size,
                fit: BoxFit.cover,
                frameBuilder: HomeArtwork.fadeInLate,
                errorBuilder: (_, _, _) => fallback,
              ),
      ),
    );
  }
}

class _AttendanceSummary extends ConsumerWidget {
  const _AttendanceSummary();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashboard = ref.watch(attendanceDashboardProvider);
    final trustedDate = ref.watch(trustedAttendanceDateProvider);
    final currentDate = trustedDate.value;

    // Before the live dashboard has anything to show (it still loads from the
    // server first), show the user's snapshot stored on this device rather
    // than a spinner; the live data replaces it as soon as it lands. Only once
    // the trusted date is settled, so a snapshot from an earlier day is never
    // taken for today's, not even for a frame. Display only: nothing else
    // reads this snapshot.
    if (dashboard.isLoading && !dashboard.hasValue && !dashboard.hasError) {
      final snapshot = ref.watch(homeDashboardSnapshotProvider);
      final dateSettled = trustedDate.hasValue || trustedDate.hasError;
      if (snapshot.value case final stored? when dateSettled) {
        return _Summary(data: stored, currentDate: currentDate);
      }
      // The snapshot is still being read, or is read but the trusted date is
      // not settled yet (each a few milliseconds as Home opens): keep its
      // place, blank, rather than flash a spinner just before it.
      if (snapshot.isLoading || snapshot.value != null) {
        return const _SummaryPlaceholder();
      }
    }

    return dashboard.when(
      skipLoadingOnRefresh: true,
      data: (data) => _Summary(data: data, currentDate: currentDate),
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: 20),
        child: Center(
          child: CircularProgressIndicator(
            color: Colors.white,
            semanticsLabel: 'Memuat absensi',
          ),
        ),
      ),
      error: (_, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Data absensi belum tersedia.'),
          TextButton.icon(
            onPressed: () =>
                ref.read(attendanceDashboardProvider.notifier).refresh(),
            style: TextButton.styleFrom(foregroundColor: Colors.white),
            icon: const Icon(Icons.refresh),
            label: const Text('Coba lagi'),
          ),
        ],
      ),
    );
  }
}

/// Holds the place of a [_Summary], invisible and inert, so the card keeps its
/// size while the stored snapshot is read.
class _SummaryPlaceholder extends StatelessWidget {
  const _SummaryPlaceholder();

  /// Any valid snapshot: only its layout is used, never shown.
  static const _layout = AttendanceDashboardModel(
    today: AttendanceTodayModel(
      date: '2000-01-01',
      isWorkingDay: true,
      workHours: WorkHoursModel(),
    ),
    summary: MonthlySummaryModel(month: '2000-01'),
  );

  @override
  Widget build(BuildContext context) {
    return const Visibility(
      visible: false,
      maintainState: true,
      maintainAnimation: true,
      maintainSize: true,
      child: _Summary(data: _layout, currentDate: null),
    );
  }
}

/// The date and today's check-in / check-out times of a dashboard snapshot.
class _Summary extends StatelessWidget {
  const _Summary({required this.data, required this.currentDate});

  final AttendanceDashboardModel data;

  /// The trusted current date, or `null` when it is unavailable.
  final String? currentDate;

  @override
  Widget build(BuildContext context) {
    final today = data.today;
    // A snapshot cached on an earlier day has no times for the trusted
    // current date: show that date with the empty times instead.
    final otherDay = isOtherAttendanceDay(today.date, currentDate);
    final date = otherDay ? currentDate! : today.date;
    // Home stays a compact summary (date + times); status, work mode, leave
    // and holiday details live on the attendance screens.
    final attendance = otherDay ? null : today.attendance;
    final sizes = _CardSizes.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            _InfoGlyph(
              Icons.calendar_month_outlined,
              radius: sizes.dateGlyph,
              size: sizes.dateIcon,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Absensi, ${formatIndoDate(date)}',
                style: TextStyle(
                  fontSize: sizes.date,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: sizes.section),
        LayoutBuilder(
          builder: (context, constraints) {
            // Side by side down to the compact card's width; the normal card
            // is never this narrow (Home turns compact first).
            final stacked =
                constraints.maxWidth < 236 || HomeLayout.largeText(context);
            final checkIn = _AttendanceTime(
              label: 'Check In',
              time: attendance?.checkInTime,
              icon: Icons.login_rounded,
              sizes: sizes,
            );
            final checkOut = _AttendanceTime(
              label: 'Check Out',
              time: attendance?.checkOutTime,
              icon: Icons.logout_rounded,
              sizes: sizes,
              mirrored: !stacked,
            );
            if (stacked) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [checkIn, const SizedBox(height: 14), checkOut],
              );
            }
            return Row(
              children: [
                Expanded(child: checkIn),
                Container(
                  width: 1,
                  height: sizes.rule,
                  margin: EdgeInsets.symmetric(horizontal: sizes.ruleMargin),
                  color: const Color(0x337FAACB),
                ),
                Expanded(child: checkOut),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _AttendanceTime extends StatelessWidget {
  const _AttendanceTime({
    required this.label,
    required this.time,
    required this.icon,
    required this.sizes,
    this.mirrored = false,
  });

  final String label;
  final String? time;
  final IconData icon;
  final _CardSizes sizes;

  /// Places the icon after the text, pinned to the trailing edge.
  final bool mirrored;

  @override
  Widget build(BuildContext context) {
    // The calendar's disc, sized to the two lines of time and label.
    final glyph = _InfoGlyph(
      icon,
      radius: sizes.timeGlyph,
      size: sizes.timeIcon,
    );
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          time == null || time!.isEmpty ? '--:--' : time!,
          style: TextStyle(
            fontSize: sizes.time,
            fontWeight: FontWeight.w700,
            height: 1.15,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: sizes.label,
            color: const Color(0xFFDCEAF6),
          ),
        ),
      ],
    );
    return Row(
      mainAxisAlignment: mirrored
          ? MainAxisAlignment.end
          : MainAxisAlignment.start,
      children: mirrored
          ? [Flexible(child: text), SizedBox(width: sizes.timeGap), glyph]
          : [glyph, SizedBox(width: sizes.timeGap), Flexible(child: text)],
    );
  }
}

/// An icon on a soft, see-through disc of the card's blue: it labels what is
/// beside it. No solid fill, border or shadow, so it does not read as a
/// button.
class _InfoGlyph extends StatelessWidget {
  const _InfoGlyph(this.icon, {this.radius = 15, this.size = 18});

  final IconData icon;
  final double radius;
  final double size;

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: radius,
      backgroundColor: const Color(0x334FA0D2),
      child: Icon(icon, size: size, color: const Color(0xFFE8F4FF)),
    );
  }
}

class _PendingNotice extends ConsumerWidget {
  const _PendingNotice();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(pendingAttendanceCountProvider);
    if (count == 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.cloud_upload_outlined,
            size: 19,
            color: Color(0xFFFFDEA0),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Absensi tersimpan dan menunggu sinkronisasi.',
              style: const TextStyle(fontSize: 12, color: Color(0xFFFFDEA0)),
            ),
          ),
        ],
      ),
    );
  }
}
