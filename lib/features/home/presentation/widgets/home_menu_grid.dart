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

  /// Narrowest card (at 1.0 text scale) whose title still fits on one line
  /// three-across; below it the menu becomes a single column of horizontal
  /// tiles.
  static const _minCardWidth = 94.0;

  @override
  Widget build(BuildContext context) {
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
        const Row(
          children: [
            Icon(Icons.eco_rounded, size: 21, color: Color(0xFF5791A8)),
            SizedBox(width: 7),
            Expanded(
              child: Text(
                'Menu Utama',
                style: TextStyle(
                  color: Color(0xFF123F69),
                  fontWeight: FontWeight.w700,
                  fontSize: 17,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final cardWidth = (constraints.maxWidth - _gap * 2) / 3;
            if (cardWidth < _minCardWidth * HomeLayout.textFactor(context)) {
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
                  Expanded(child: _MenuCard(item: item)),
                ],
              ],
            );
          },
        ),
      ],
    );
  }
}

/// Three-across card: illustration on top, its title centred below.
class _MenuCard extends StatelessWidget {
  const _MenuCard({required this.item});

  final _MenuItem item;

  @override
  Widget build(BuildContext context) {
    return _MenuSurface(
      item: item,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The illustrations carry wide transparent margins; a 3:2 cover box
          // trims only that empty space so the artwork itself reads larger.
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
            child: AspectRatio(
              aspectRatio: 1.5,
              child: _MenuImage(asset: item.asset),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 6, 6, 12),
            child: Text(
              item.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: _titleStyle(item),
            ),
          ),
        ],
      ),
    );
  }
}

/// A menu entry's title, in its accent colour.
TextStyle _titleStyle(_MenuItem item) =>
    TextStyle(color: item.color, fontSize: 17, fontWeight: FontWeight.w700);

/// Single-column tile for narrow screens or large text.
class _MenuTile extends StatelessWidget {
  const _MenuTile({required this.item});

  final _MenuItem item;

  static const _imageWidth = HomeArtwork.menuTileWidth;

  @override
  Widget build(BuildContext context) {
    return _MenuSurface(
      item: item,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          children: [
            SizedBox(
              width: _imageWidth,
              child: AspectRatio(
                aspectRatio: 1.2,
                child: _MenuImage(asset: item.asset),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(item.title, style: _titleStyle(item))),
          ],
        ),
      ),
    );
  }
}

/// Tinted, tappable card surface shared by the card and tile layouts.
class _MenuSurface extends StatelessWidget {
  const _MenuSurface({required this.item, required this.child});

  final _MenuItem item;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(22);
    return Semantics(
      button: true,
      onTap: item.onTap,
      label: item.title,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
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
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: Ink(
            decoration: BoxDecoration(
              border: Border.all(color: Colors.white, width: _borderWidth),
              borderRadius: radius,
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
                borderRadius: BorderRadius.circular(22 - _borderWidth),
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
