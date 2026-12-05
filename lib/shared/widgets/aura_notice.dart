import 'package:flutter/material.dart';

/// The colours of an inline notice: its card, hairline border, icon and
/// action, and text.
typedef AuraNoticeColors = ({
  Color background,
  Color border,
  Color ink,
  Color text,
});

/// AURA's Soft Semantic look for inline notices, the snackbars' palette:
/// amber for a warning or something pending, red for an error or a security
/// block, blue for information. Only the look is shared; each notice keeps its
/// own layout, message and actions.
abstract final class AuraNotice {
  static const AuraNoticeColors warning = (
    background: Color(0xFFFFF1D6),
    border: Color(0xFFF4D9A2),
    ink: Color(0xFFB06A0C),
    text: Color(0xFF6E4405),
  );

  static const AuraNoticeColors error = (
    background: Color(0xFFFDE3E3),
    border: Color(0xFFF5C6C9),
    ink: Color(0xFFC62F3B),
    text: Color(0xFF8E1F28),
  );

  static const AuraNoticeColors info = (
    background: Color(0xFFE3EEFF),
    border: Color(0xFFC7DAF7),
    ink: Color(0xFF3D72C9),
    text: Color(0xFF0B2559),
  );

  /// A rounded card with a hairline border.
  static BoxDecoration card(AuraNoticeColors colors) => BoxDecoration(
    color: colors.background,
    borderRadius: const BorderRadius.all(Radius.circular(14)),
    border: Border.fromBorderSide(BorderSide(color: colors.border)),
  );

  // Zero letter spacing overrides the inherited M3 tracking, as on the AURA
  // pages; styled on the Text so it keeps the theme's font family.
  static TextStyle body(AuraNoticeColors colors) => TextStyle(
    color: colors.text,
    fontSize: 14,
    fontWeight: FontWeight.w500,
    height: 1.4,
    letterSpacing: 0,
  );

  static TextStyle title(AuraNoticeColors colors) =>
      body(colors).copyWith(fontWeight: FontWeight.w700);

  /// A text action in the notice's colour.
  static ButtonStyle action(AuraNoticeColors colors) => TextButton.styleFrom(
    foregroundColor: colors.ink,
    minimumSize: const Size(48, 40),
    padding: const EdgeInsets.symmetric(horizontal: 12),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(12)),
    ),
  );

  static const actionLabel = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w700,
    letterSpacing: 0,
  );
}
