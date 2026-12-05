import 'dart:math' as math;

import 'package:flutter/material.dart';

/// What an [auraSnackBar] reports, which sets its colours and icon: green for
/// success, red for an error, amber for a warning or something still pending,
/// blue for information.
enum AuraSnackTone { success, error, warning, pending, info }

/// The display time of a plain [SnackBar], which [auraSnackBar] keeps unless
/// told otherwise.
const _snackBarDisplayDuration = Duration(milliseconds: 4000);

/// AURA's snackbar for [message]: a soft card in [tone]'s colours, with a
/// matching icon.
///
/// Only the look is AURA's. It is still a fixed [SnackBar], Flutter's default,
/// so it sits at the bottom above the safe area, slides in, is swiped away and
/// leaves exactly like the plain snackbar it replaces: the bar itself is
/// transparent and the card is drawn inside it. Callers keep their own
/// [ScaffoldMessenger] calls. Its colours are its own, so it looks the same
/// when the system is in dark mode.
SnackBar auraSnackBar(
  String message, {
  required AuraSnackTone tone,
  Duration duration = _snackBarDisplayDuration,
}) => SnackBar(
  behavior: SnackBarBehavior.fixed,
  backgroundColor: Colors.transparent,
  elevation: 0,
  padding: EdgeInsets.zero,
  // Lets the card's soft shadow show around it.
  clipBehavior: Clip.none,
  duration: duration,
  content: _AuraSnackContent(message: message, tone: tone),
);

class _AuraSnackContent extends StatelessWidget {
  const _AuraSnackContent({required this.message, required this.tone});

  final String message;
  final AuraSnackTone tone;

  static const _fontSize = 14.0;
  static const _lineHeight = 1.4;
  static const _iconSize = 20.0;

  /// The icon grows with the system text size up to here, so it stays in
  /// proportion with large text without crowding it.
  static const _maxIconSize = 30.0;

  static const _shadow = BoxShadow(
    color: Color(0x140E3555),
    blurRadius: 12,
    offset: Offset(0, 4),
  );

  ({Color background, Color border, Color ink, Color text, IconData icon})
  get _look => switch (tone) {
    AuraSnackTone.success => (
      background: const Color(0xFFE3F4DC),
      border: const Color(0xFFC6E5B9),
      ink: const Color(0xFF2E7D1E),
      text: const Color(0xFF1F5A26),
      icon: Icons.check_circle_outline_rounded,
    ),
    AuraSnackTone.error => (
      background: const Color(0xFFFDE3E3),
      border: const Color(0xFFF5C6C9),
      ink: const Color(0xFFC62F3B),
      text: const Color(0xFF8E1F28),
      icon: Icons.error_outline_rounded,
    ),
    AuraSnackTone.warning => (
      background: _amberBackground,
      border: _amberBorder,
      ink: _amberInk,
      text: _amberText,
      icon: Icons.warning_amber_rounded,
    ),
    AuraSnackTone.pending => (
      background: _amberBackground,
      border: _amberBorder,
      ink: _amberInk,
      text: _amberText,
      icon: Icons.schedule_rounded,
    ),
    AuraSnackTone.info => (
      background: const Color(0xFFE3EEFF),
      border: const Color(0xFFC7DAF7),
      ink: const Color(0xFF3D72C9),
      text: const Color(0xFF0B2559),
      icon: Icons.info_outline_rounded,
    ),
  };

  static const _amberBackground = Color(0xFFFFF1D6);
  static const _amberBorder = Color(0xFFF4D9A2);
  static const _amberInk = Color(0xFFB06A0C);
  static const _amberText = Color(0xFF6E4405);

  @override
  Widget build(BuildContext context) {
    final look = _look;
    final scaler = MediaQuery.textScalerOf(context);
    final iconSize = scaler.scale(_iconSize).clamp(_iconSize, _maxIconSize);
    // The icon and the message's first line share a centre line.
    final firstLine = scaler.scale(_fontSize) * _lineHeight;
    final rowHeight = math.max(iconSize, firstLine);
    return Padding(
      // Inside the bar's own safe area; the bottom gap keeps the card off the
      // screen edge on phones that report no bottom inset.
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: look.background,
          borderRadius: const BorderRadius.all(Radius.circular(14)),
          border: Border.fromBorderSide(BorderSide(color: look.border)),
          boxShadow: const [_shadow],
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 16, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: iconSize,
                height: rowHeight,
                child: Center(
                  child: Icon(look.icon, size: iconSize, color: look.ink),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(top: (rowHeight - firstLine) / 2),
                  // Styled on the Text so it merges with the theme's style
                  // (and its font family); zero letter spacing as on the AURA
                  // pages.
                  child: Text(
                    message,
                    style: TextStyle(
                      color: look.text,
                      fontSize: _fontSize,
                      fontWeight: FontWeight.w500,
                      height: _lineHeight,
                      letterSpacing: 0,
                    ),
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
