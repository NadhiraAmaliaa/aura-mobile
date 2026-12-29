import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/utils/indo_date.dart';
import '../../../../shared/widgets/aura_form.dart';
import '../../../auth/data/models/user_model.dart';
import '../../../auth/presentation/providers/auth_notifier.dart';
import '../../../auth/presentation/providers/auth_state.dart';
import '../widgets/profile_section.dart';

/// Read-only detail of the intern's internship record ("Informasi Magang").
///
/// Every field mirrors the official data owned by the admin web app, so the
/// screen is intentionally non-editable and shows a hint to that effect. It
/// shares the Profil page's look: white cards of icon rows under gold-barred
/// section titles.
class InternshipInfoScreen extends ConsumerWidget {
  const InternshipInfoScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(authProvider);
    final user = switch (state) {
      AsyncData(value: Authenticated(:final user)) => user,
      _ => null,
    };

    return AuraPageScaffold(
      title: 'Informasi Magang',
      foregroundColor: profileNavy,
      centerTitle: true,
      body: user == null
          ? const Center(child: CircularProgressIndicator())
          : _InternshipDetail(user: user),
    );
  }
}

// Icon tile colours, as on the Profil page.
const _blue = Color(0xFF3D72C9);
const _greenTint = Color(0xFFE3F4DC);
const _green = Color(0xFF2E7D1E);
const _amberTint = Color(0xFFFFF1D6);
const _amber = Color(0xFFD48A0C);

class _InternshipDetail extends StatelessWidget {
  const _InternshipDetail({required this.user});

  final UserModel user;

  @override
  Widget build(BuildContext context) {
    final intern = user.intern;
    final horizontal = AuraForm.pageInset(MediaQuery.sizeOf(context).width);
    final status = _statusOf(intern?.status);

    return SafeArea(
      top: false,
      child: ListView(
        padding: EdgeInsets.fromLTRB(horizontal, 8, horizontal, 28),
        children: [
          _Section(
            title: 'Data Peserta',
            rows: [
              ProfileInfoRow(
                icon: Icons.person_outline,
                tint: profilePastelBlue,
                color: _blue,
                label: 'Nama',
                value: user.name,
              ),
              ProfileInfoRow(
                icon: Icons.badge_outlined,
                tint: profilePastelBlue,
                color: _blue,
                label: intern?.identifierLabel ?? 'Nomor Identitas',
                value: _orDash(intern?.nim),
              ),
              ProfileInfoRow(
                icon: Icons.school_outlined,
                tint: _greenTint,
                color: _green,
                label: 'Institusi Pendidikan',
                value: _orDash(intern?.university),
              ),
              // Left out when the institution's type has no study programs.
              if (intern?.showsStudyProgram ?? true)
                ProfileInfoRow(
                  icon: Icons.menu_book_outlined,
                  tint: _greenTint,
                  color: _green,
                  label: intern?.studyProgramLabel ?? 'Program Studi/Jurusan',
                  value: _orDash(intern?.major),
                ),
            ],
          ),
          const SizedBox(height: profileSectionGap),
          _Section(
            title: 'Detail Magang',
            rows: [
              ProfileInfoRow(
                icon: Icons.work_outline,
                tint: _amberTint,
                color: _amber,
                label: 'Program Magang',
                value: _orDash(intern?.program),
              ),
              ProfileInfoRow(
                icon: Icons.apartment_outlined,
                tint: _amberTint,
                color: _amber,
                label: 'Divisi',
                value: _orDash(intern?.division),
              ),
              ProfileInfoRow(
                icon: Icons.date_range_outlined,
                tint: profilePastelBlue,
                color: _blue,
                label: 'Periode Magang',
                value: _formatPeriod(intern?.startDate, intern?.endDate),
              ),
              ProfileInfoRow(
                icon: Icons.verified_outlined,
                tint: _greenTint,
                color: _green,
                label: 'Status',
                value: status.label,
                display: _StatusPill(status: status),
              ),
            ],
          ),
          const SizedBox(height: profileSectionGap),
          const _ReadOnlyHint(),
        ],
      ),
    );
  }

  static String _orDash(String? value) =>
      value == null || value.trim().isEmpty ? '-' : value;

  static String _formatPeriod(String? start, String? end) {
    if (start == null && end == null) return '-';
    final startText = start == null ? '-' : formatIndoDate(start);
    final endText = end == null ? '-' : formatIndoDate(end);
    return '$startText – $endText';
  }
}

/// A gold-barred section title over a white card of [rows], divided by
/// hairlines.
class _Section extends StatelessWidget {
  const _Section({required this.title, required this.rows});

  final String title;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // As tall as the Profil page's section titles, so the sections keep
        // the same rhythm.
        ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: kMinInteractiveDimension,
          ),
          child: ProfileSectionHeader(title: title),
        ),
        const SizedBox(height: profileTitleGap),
        ProfileCard(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 18),
            child: Column(
              children: [
                for (final (index, row) in rows.indexed) ...[
                  if (index > 0)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 14),
                      child: ProfileRowDivider(end: profileRowInset),
                    ),
                  row,
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// The intern's effective status, with the colours of its pill.
typedef _Status = ({String label, Color background, Color foreground});

_Status _statusOf(String? status) => switch (status) {
  'active' => (label: 'Aktif', background: _greenTint, foreground: _green),
  'upcoming' => (
    label: 'Akan Datang',
    background: profilePastelBlue,
    foreground: const Color(0xFF2F62B5),
  ),
  'completed' => (
    label: 'Selesai',
    background: const Color(0xFFEDF1F5),
    foreground: AuraForm.bodyMuted,
  ),
  _ => (
    label: '-',
    background: const Color(0xFFEDF1F5),
    foreground: AuraForm.bodyMuted,
  ),
};

/// A small pill with a dot, in the status's colours.
class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});

  final _Status status;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: status.background,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: status.foreground,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  status.label,
                  style: TextStyle(
                    color: status.foreground,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Why nothing here can be edited: the data comes from the admin.
class _ReadOnlyHint extends StatelessWidget {
  const _ReadOnlyHint();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFFE8F0FB),
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Padding(
        padding: EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.lock_outline, size: 20, color: AuraForm.navy),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                'Data pada halaman ini bersifat read-only '
                '(sesuai data resmi dari admin).',
                style: TextStyle(
                  color: AuraForm.bodyMuted,
                  fontSize: 13,
                  height: 1.4,
                  letterSpacing: 0,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
