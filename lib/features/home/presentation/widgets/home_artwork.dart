import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'home_layout.dart';

/// Home's pictures, each with the one size it is decoded at on this screen.
///
/// Home decodes every picture at the widest size it can draw it on the
/// current screen, worked out from the screen alone (its width and pixel
/// ratio), never from a widget's own constraints. Startup can therefore
/// decode exactly the same images while it still waits for the session and
/// the offline data ([precache]); Home then paints them in its first frame
/// instead of one by one as each decode finishes. A picture that is still
/// decoding when Home opens fades in ([fadeInLate]) rather than popping in.
final class HomeArtwork {
  HomeArtwork._(this._screenWidth, this._pixelRatio);

  /// The artwork for the screen [context] is shown on.
  factory HomeArtwork.of(BuildContext context) => HomeArtwork._(
    MediaQuery.sizeOf(context).width,
    MediaQuery.devicePixelRatioOf(context),
  );

  final double _screenWidth;
  final double _pixelRatio;

  static const _building = 'assets/images/home/ptpn_building.png';
  static const _cloud = 'assets/images/home/cloud.png';
  static const _logo = 'assets/branding/aura_logo.png';
  static const _plantation = 'assets/images/home/plantation.png';

  static const menuProfile = 'assets/images/home/menu_profile.png';
  static const menuAttendance = 'assets/images/home/menu_attendance.png';
  static const menuLeave = 'assets/images/home/menu_leave.png';

  /// Pixel sizes of the asset files: nothing is decoded wider than these.
  ///
  /// The building is the 1952×730 original scaled down to the widest it is
  /// ever drawn (460dp, at up to ~3.3× pixel ratio); the cloud is the
  /// 1774×887 original scaled down likewise. Same pictures, same proportions.
  static const buildingPixels = Size(1500, 561);
  static const cloudPixels = Size(640, 320);
  static const logoPixels = Size(480, 251);
  static const _menuPixelWidth = 600;

  /// The plantation is the visible part of a 2172×724 original (its
  /// transparent sky and rounded bottom corners cropped off, so it is opaque
  /// out to both sides and the bottom), scaled down to a width no phone draws
  /// it wider than.
  static const plantationPixels = Size(1800, 304);

  /// Width of the menu picture in the single-column layout.
  static const menuTileWidth = 64.0;

  /// Diameter of the profile photo on the overview card.
  static const avatarSize = 72.0;

  /// Width the header draws the building at, for a content column [width]
  /// wide inside page gutters of [gutter] (it bleeds into the gutter).
  static double buildingWidth(double width, double gutter) =>
      ((width + gutter) * 0.9).clamp(240.0, 460.0);

  /// Height of the AURA logo in the header, for a content column [width].
  static double logoHeight(double width) => (width * 0.12).clamp(38.0, 48.0);

  /// The widest a cloud is drawn, for a content column [width].
  static double cloudWidth(double width) => width * 0.26;

  double get _width => HomeLayout.contentWidth(_screenWidth);

  ImageProvider get building => _decoded(
    _building,
    buildingWidth(_width, HomeLayout.gutter(_screenWidth)),
    buildingPixels.width,
  );

  /// Both clouds share one decode, at the size of the larger one.
  ImageProvider get cloud =>
      _decoded(_cloud, cloudWidth(_width), cloudPixels.width);

  ImageProvider get logo => _decoded(
    _logo,
    logoHeight(_width) * logoPixels.aspectRatio,
    logoPixels.width,
  );

  /// The plantation along the bottom of Home, the full width of the screen.
  ImageProvider get plantation =>
      _decoded(_plantation, _screenWidth, plantationPixels.width);

  /// The menu picture [asset], at the size of the three-across cards (each
  /// under a third of the content column) or of the single-column tiles,
  /// whichever is wider, so either layout shares the one decode.
  ImageProvider menu(String asset) => _decoded(
    asset,
    math.max(_width / 3, menuTileWidth),
    _menuPixelWidth.toDouble(),
  );

  /// The profile photo at [url].
  ImageProvider avatar(String url) => ResizeImage.resizeIfNeeded(
    (avatarSize * _pixelRatio).ceil(),
    null,
    NetworkImage(url),
  );

  ImageProvider _decoded(String asset, double width, double maxPixels) =>
      ResizeImage.resizeIfNeeded(
        (width * _pixelRatio).ceil().clamp(1, maxPixels.toInt()),
        null,
        AssetImage(asset),
      );

  /// Every bundled picture Home draws.
  List<ImageProvider> get _bundled => [
    building,
    cloud,
    logo,
    plantation,
    for (final asset in [menuProfile, menuAttendance, menuLeave]) menu(asset),
  ];

  /// Decodes Home's bundled pictures for the screen [context] is shown on into
  /// the image cache. Completes once every one has loaded.
  static Future<void> precache(BuildContext context) {
    final artwork = HomeArtwork.of(context);
    return Future.wait([
      for (final image in artwork._bundled) precacheImage(image, context),
    ]);
  }

  /// Fetches and decodes the profile photo at [url] into the image cache. A
  /// photo that cannot be fetched (offline, for instance) is skipped
  /// silently: Home then shows its placeholder, as it would anyway.
  static Future<void> precacheAvatar(BuildContext context, String url) =>
      precacheImage(
        HomeArtwork.of(context).avatar(url),
        context,
        onError: (_, _) {},
      );

  /// An [Image.frameBuilder] for Home's pictures: a picture that is already
  /// decoded (prepared during startup) shows at once, untouched; one that
  /// arrives later fades in briefly instead of popping in.
  static Widget fadeInLate(
    BuildContext context,
    Widget child,
    int? frame,
    bool wasSynchronouslyLoaded,
  ) {
    if (wasSynchronouslyLoaded) return child;
    return AnimatedOpacity(
      opacity: frame == null ? 0 : 1,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
      child: child,
    );
  }
}
