import 'package:flutter/material.dart';

import '../../../../shared/widgets/aura_form.dart';

// The building blocks of the profile pages (Profil, Informasi Magang):
// white cards of icon rows under gold-barred section titles.

/// The AURA navy of the app bar, the name and the section titles.
const profileNavy = Color(0xFF0B2559);

/// The small accent bar before each section title.
const _gold = Color(0xFFF2C94C);
const profilePastelBlue = Color(0xFFE3EEFF);

// The white card surface of the other redesigned AURA pages.
const _cardRadius = 20.0;
const _cardShadow = BoxShadow(
  color: Color(0x100E3555),
  blurRadius: 12,
  offset: Offset(0, 5),
);

/// The icon tiles of the contact and menu rows.
const profileTileSize = 48.0;
const profileTileGap = 16.0;
const profileRowInset = 16.0;

/// Between the profile card and the sections that follow it.
const profileSectionGap = 20.0;

/// Between a section's title row, 48dp tall for its edit button's tap
/// target, and its card.
const profileTitleGap = 6.0;

// Zero letter spacing overrides the inherited M3 body tracking, as on Home.
const _sectionTitleStyle = TextStyle(
  color: profileNavy,
  fontSize: 18,
  fontWeight: FontWeight.w700,
  height: 1.25,
  letterSpacing: 0,
);
const _labelStyle = TextStyle(
  color: AuraForm.bodyMuted,
  fontSize: 13,
  height: 1.3,
  letterSpacing: 0,
);
const profileValueStyle = TextStyle(
  color: AuraForm.heading,
  fontSize: 16,
  fontWeight: FontWeight.w600,
  height: 1.35,
  letterSpacing: 0,
);

/// A white, rounded, softly shadowed card. Its surface clips [child], so ink
/// splashes and the profile card's waves follow the rounded corners.
class ProfileCard extends StatelessWidget {
  const ProfileCard({super.key, required this.child});

  final Widget child;

  static final _borderRadius = BorderRadius.circular(_cardRadius);

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: _borderRadius,
        boxShadow: const [_cardShadow],
      ),
      child: Material(
        color: Colors.white,
        borderRadius: _borderRadius,
        clipBehavior: Clip.antiAlias,
        child: child,
      ),
    );
  }
}

/// A section title after a small gold bar, with an optional [action] on the
/// right.
class ProfileSectionHeader extends StatelessWidget {
  const ProfileSectionHeader({super.key, required this.title, this.action});

  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 22,
          decoration: const BoxDecoration(
            color: _gold,
            borderRadius: BorderRadius.all(Radius.circular(2)),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(child: Text(title, style: _sectionTitleStyle)),
        if (action != null) ...[const SizedBox(width: 12), action!],
      ],
    );
  }
}

/// A row's icon on its tinted rounded square.
class ProfileIconTile extends StatelessWidget {
  const ProfileIconTile({
    super.key,
    required this.icon,
    required this.tint,
    required this.color,
  });

  final IconData icon;
  final Color tint;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: profileTileSize,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: tint,
          borderRadius: const BorderRadius.all(Radius.circular(14)),
        ),
        child: Icon(icon, size: 24, color: color),
      ),
    );
  }
}

/// Hairline between two rows, starting where their text starts.
class ProfileRowDivider extends StatelessWidget {
  const ProfileRowDivider({super.key, this.end = 0});

  final double end;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsetsDirectional.only(
        start: profileRowInset + profileTileSize + profileTileGap,
        end: end,
      ),
      child: const Divider(
        height: 1,
        thickness: 1,
        color: AuraForm.fieldBorder,
      ),
    );
  }
}

/// An icon tile beside a label and its value (a contact, an internship
/// detail), read as one by screen readers.
class ProfileInfoRow extends StatelessWidget {
  const ProfileInfoRow({
    super.key,
    required this.icon,
    required this.tint,
    required this.color,
    required this.label,
    required this.value,
    this.breakAfterAt = false,
    this.display,
  });

  final IconData icon;
  final Color tint;
  final Color color;
  final String label;
  final String value;

  /// Whether a long [value] may wrap after its "@", as an address too wide
  /// for one line would otherwise break mid-word. Display only: screen
  /// readers still get [value] as is.
  final bool breakAfterAt;

  /// Shown in place of [value]'s text, such as a status pill; screen readers
  /// still read [value].
  final Widget? display;

  @override
  Widget build(BuildContext context) {
    final shown = breakAfterAt ? value.replaceFirst('@', '@​') : value;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: profileRowInset),
      child: Row(
        children: [
          ProfileIconTile(icon: icon, tint: tint, color: color),
          const SizedBox(width: profileTileGap),
          Expanded(
            child: MergeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: _labelStyle),
                  const SizedBox(height: 3),
                  if (display case final display?)
                    Semantics(
                      label: value,
                      child: ExcludeSemantics(child: display),
                    )
                  else
                    Text(
                      shown,
                      style: profileValueStyle,
                      semanticsLabel: value,
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
