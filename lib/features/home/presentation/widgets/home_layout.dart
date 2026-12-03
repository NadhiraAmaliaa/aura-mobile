import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Adaptive breakpoints shared by every Home section, so they all switch
/// composition at the same text scale instead of each guessing its own.
abstract final class HomeLayout {
  /// Horizontal page gutter: slightly tighter on very narrow phones.
  static double gutter(double screenWidth) => screenWidth < 360 ? 16 : 18;

  /// Widest the content column grows, on tablets; it is centred beyond that.
  static const maxContentWidth = 680.0;

  /// Width of the content column on a screen [screenWidth] wide: the screen
  /// less both gutters, up to [maxContentWidth].
  static double contentWidth(double screenWidth) =>
      math.min(screenWidth - 2 * gutter(screenWidth), maxContentWidth);

  /// Whether Home uses its compact composition: on narrow phones, where the
  /// content column is under 320dp (screens under ~356dp), the card and the
  /// menu shrink a step so the avatar stays beside the details, the times
  /// side by side and the menu three across. Wider screens are unchanged.
  static bool compact(BuildContext context) =>
      contentWidth(MediaQuery.sizeOf(context).width) < 320;

  /// Effective text scale for body-sized text. Measured at 14sp because
  /// Android's non-linear font scaling enlarges small text more than large.
  static double textFactor(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(14) / 14;

  /// Whether side-by-side compositions should stack vertically.
  static bool largeText(BuildContext context) => textFactor(context) > 1.35;
}
