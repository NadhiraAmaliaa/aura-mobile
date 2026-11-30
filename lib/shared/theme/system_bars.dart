import 'package:flutter/services.dart';

/// AURA's system bars on every page: see-through, with dark icons, over the
/// light page that runs behind them. The same as the native launch screen,
/// so nothing changes when Flutter takes over from it, and nothing changes
/// from page to page.
///
/// The page is laid out edge to edge, under the navigation bar too: Android
/// 15+ enforces it, and `MainActivity` sets it up from Android 11 on. Unlike
/// [SystemUiOverlayStyle.dark], which paints the navigation bar solid black
/// (with light buttons), this keeps the navigation bar clear, and asks
/// Android not to lay its grey contrast scrim behind a see-through 3-button
/// bar either.
const auraSystemBars = SystemUiOverlayStyle(
  statusBarColor: Color(0x00000000),
  statusBarIconBrightness: Brightness.dark,
  statusBarBrightness: Brightness.light,
  systemStatusBarContrastEnforced: false,
  systemNavigationBarColor: Color(0x00000000),
  systemNavigationBarIconBrightness: Brightness.dark,
  systemNavigationBarContrastEnforced: false,
);
