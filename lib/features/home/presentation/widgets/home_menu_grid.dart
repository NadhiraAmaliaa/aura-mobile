import 'package:flutter/material.dart';

import 'home_artwork.dart';
import 'home_layout.dart';

typedef _MenuItem = ({
  String title,
  String asset,
  Color tint,
  Color color,
  VoidCallback onTap,
});

/// White card rim. `Ink` insets its child by the border.
const _borderWidth = 3.0;

class HomeMenuGrid extends StatelessWidget {
  const HomeMenuGrid({
    required this.onProfile,
    required this.onAttendance,
    required this.onLeave,
    super.key,
  });

  final VoidCallback onProfile;
  final VoidCallback onAttendance;
  final VoidCallback onLeave;

  static const _gap = 8.0;

  @override
  Widget build(BuildContext context) {
    final compact = HomeLayout.compact(context);
    final List<_MenuItem> items = [
      (
        title: 'Profil',
        asset: HomeArtwork.menuProfile,
        tint: const Color(0xFFE1EEDC),
        color: const Color(0xFF2B713D),
        onTap: onProfile,
      ),
      (
        title: 'Absensi',
        asset: HomeArtwork.menuAttendance,
        tint: const Color(0xFFD8E7FC),
        color: const Color(0xFF145F9B),
        onTap: onAttendance,
      ),
      (
        title: 'Izin',
        asset: HomeArtwork.menuLeave,
        tint: const Color(0xFFFFEFD3),
        color: const Color(0xFF97610B),
        onTap: onLeave,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              Icons.eco_rounded,
              size: compact ? 20 : 21,
              color: const Color(0xFF5791A8),
            ),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                'Menu Utama',
                style: TextStyle(
                  color: const Color(0xFF123F69),
                  fontWeight: FontWeight.w700,
                  fontSize: compact ? 16 : 17,
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: compact ? 10 : 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final cardWidth = (constraints.maxWidth - _gap * 2) / 3;
            // Narrowest card (at 1.0 text scale) whose title still fits on
            // one line three-across: 94dp for the normal 17sp titles, 84dp
            // for the compact 15sp ones. Below it the menu becomes a single
            // column of horizontal tiles.
            final minCardWidth = compact ? 84 : 94;
            if (cardWidth < minCardWidth * HomeLayout.textFactor(context)) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (index, item) in items.indexed) ...[
                    if (index > 0) const SizedBox(height: _gap),
                    _MenuTile(item: item),
                  ],
                ],
              );
            }
            // Every card is its picture (one width, one height) and a
            // one-line title, so the row lines up by itself.
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (index, item) in items.indexed) ...[
                  if (index > 0) const SizedBox(width: _gap),
                  Expanded(
                    child: _MenuCard(item: item, compact: compact),
                  ),
                ],
              ],
            );
          },
        ),
      ],
    );
  }
}

/// Three-across card: illustration on top, its title centred below. On
/// compact Home ([HomeLayout.compact]) it is a step smaller, with a taller
/// picture box, so the narrower card stays about square.
class _MenuCard extends StatelessWidget {
  const _MenuCard({required this.item, required this.compact});

  final _MenuItem item;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return _MenuSurface(
      item: item,
      radius: compact ? 20 : 22,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The illustrations carry wide transparent margins; a cover box
          // trims only that empty space so the artwork itself reads larger.
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
            child: AspectRatio(
              aspectRatio: compact ? 1.3 : 1.5,
              child: _MenuImage(asset: item.asset),
            ),
          ),
          Padding(
            padding: compact
                ? const EdgeInsets.fromLTRB(4, 4, 4, 10)
                : const EdgeInsets.fromLTRB(6, 6, 6, 12),
            child: Text(
              item.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: _titleStyle(item, size: compact ? 15 : 17),
            ),
          ),
        ],
      ),
    );
  }
}

/// A menu entry's title, in its accent colour.
TextStyle _titleStyle(_MenuItem item, {double size = 17}) =>
    TextStyle(color: item.color, fontSize: size, fontWeight: FontWeight.w700);

/// Single-column tile, for when three cards no longer fit across (large
/// text): picture, title and a chevron, so the row reads as one action rather
/// than a long, empty card.
class _MenuTile extends StatelessWidget {
  const _MenuTile({required this.item});

  final _MenuItem item;

  static const _imageWidth = HomeArtwork.menuTileWidth;

  @override
  Widget build(BuildContext context) {
    return _MenuSurface(
      item: item,
      radius: 18,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 6, 12, 6),
        child: Row(
          children: [
            SizedBox(
              width: _imageWidth,
              child: AspectRatio(
                aspectRatio: 1.35,
                child: _MenuImage(asset: item.asset),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(item.title, style: _titleStyle(item))),
            const SizedBox(width: 8),
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: item.color.withValues(alpha: 0.1),
              ),
              child: Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: item.color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tinted, tappable card surface shared by the card and tile layouts.
class _MenuSurface extends StatelessWidget {
  const _MenuSurface({
    required this.item,
    required this.child,
    required this.radius,
  });

  final _MenuItem item;
  final Widget child;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final shape = BorderRadius.circular(radius);
    return Semantics(
      button: true,
      onTap: item.onTap,
      label: item.title,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: shape,
          boxShadow: const [
            BoxShadow(
              color: Color(0x100E3555),
              blurRadius: 12,
              offset: Offset(0, 5),
            ),
          ],
        ),
        child: Material(
          color: Colors.white,
          borderRadius: shape,
          clipBehavior: Clip.antiAlias,
          child: Ink(
            decoration: BoxDecoration(
              border: Border.all(color: Colors.white, width: _borderWidth),
              borderRadius: shape,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [item.tint, Color.lerp(item.tint, Colors.white, 0.75)!],
              ),
            ),
            // The whole surface is the tap target; press feedback is tinted
            // with the card's accent so it reads on the coloured gradient.
            child: InkWell(
              onTap: item.onTap,
              customBorder: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(radius - _borderWidth),
              ),
              splashColor: item.color.withValues(alpha: 0.12),
              highlightColor: item.color.withValues(alpha: 0.08),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

class _MenuImage extends StatelessWidget {
  const _MenuImage({required this.asset});

  final String asset;

  @override
  Widget build(BuildContext context) {
    return Image(
      image: HomeArtwork.of(context).menu(asset),
      fit: BoxFit.cover,
      filterQuality: FilterQuality.medium,
      frameBuilder: HomeArtwork.fadeInLate,
    );
  }
}
