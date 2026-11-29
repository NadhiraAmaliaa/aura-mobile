import 'package:flutter/material.dart';

/// Palette and theme of the login page, taken from the approved login
/// reference. Kept local to the login page so no other screen changes.
abstract final class LoginStyle {
  /// Icons, focused outlines and the cursor.
  static const navy = Color(0xFF17487C);

  /// The "Log in" button's gradient, lighter top-left to deeper bottom-right.
  static const buttonTop = Color(0xFF1D5893);
  static const buttonBottom = Color(0xFF0C3B6D);

  /// Subtitle under the logo.
  static const subtitle = Color(0xFF3A4D6D);

  /// Field names and typed text.
  static const label = Color(0xFF3E4F6C);
  static const ink = Color(0xFF1C2B45);

  /// The pale blue of the backdrop's wash, shown behind the keyboard.
  static const page = Color(0xFFE6F0FC);

  /// The names shown inside empty fields ("University", "Password", ...).
  /// They keep this colour when focused or in error; only a disabled field
  /// dims them.
  static TextStyle placeholder({bool enabled = true}) => TextStyle(
    color: enabled ? label : label.withValues(alpha: 0.5),
    fontSize: 16,
    fontWeight: FontWeight.w500,
    letterSpacing: 0.1,
  );

  static const fieldFill = Color(0xFFF7FBFF);
  static const fieldBorder = Color(0xFFD3E2F1);
  static const iconTile = Color(0xFFE2EEFA);

  static const fieldRadius = 16.0;

  /// The light AURA look, whatever the device theme: the page's artwork is
  /// light, so it never follows dark mode.
  static final theme = _buildTheme();

  static ThemeData _buildTheme() {
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF174B76),
      brightness: Brightness.light,
    ).copyWith(primary: navy);

    _SoftFieldBorder border(Color color, {double width = 1}) =>
        _SoftFieldBorder(
          borderSide: BorderSide(color: color, width: width),
        );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: page,
      // Field values: typed text and the chosen university use bodyLarge.
      textTheme: const TextTheme(
        bodyLarge: TextStyle(color: ink),
        titleMedium: TextStyle(color: ink),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: navy,
        selectionColor: navy.withValues(alpha: 0.22),
        selectionHandleColor: navy,
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: WidgetStateColor.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? const Color(0xFFF1F6FB)
              : fieldFill,
        ),
        // Fields show their name as a placeholder in place of the empty
        // value, never as a label above it. Text starts after the icon tile,
        // which brings its own spacing; equal padding above and below keeps
        // one line centred in the field's 54dp.
        floatingLabelBehavior: FloatingLabelBehavior.never,
        contentPadding: const EdgeInsetsDirectional.fromSTEB(0, 15, 14, 15),
        hintStyle: WidgetStateTextStyle.resolveWith(
          (states) =>
              placeholder(enabled: !states.contains(WidgetState.disabled)),
        ),
        prefixIconColor: WidgetStateColor.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? navy.withValues(alpha: 0.45)
              : navy,
        ),
        suffixIconColor: WidgetStateColor.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? navy.withValues(alpha: 0.45)
              : navy,
        ),
        border: border(fieldBorder),
        enabledBorder: border(fieldBorder),
        disabledBorder: border(const Color(0xFFE0E9F2)),
        focusedBorder: border(navy, width: 1.4),
        errorBorder: border(scheme.error),
        focusedErrorBorder: border(scheme.error, width: 1.4),
        errorMaxLines: 3,
      ),
    );
  }
}

/// A rounded field outline with a soft shadow underneath it.
///
/// It reports itself as a non-outline border, so [InputDecorator] keeps the
/// floating label inside the field (as on a filled field) instead of cutting
/// it into the outline. The shadow is painted only outside the field, so it
/// never greys the field's own fill.
class _SoftFieldBorder extends InputBorder {
  const _SoftFieldBorder({
    super.borderSide = const BorderSide(color: LoginStyle.fieldBorder),
  });

  static const _radius = Radius.circular(LoginStyle.fieldRadius);
  static const _shadow = Color(0x2E7C9FC6);

  @override
  bool get isOutline => false;

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.all(borderSide.width);

  @override
  _SoftFieldBorder copyWith({BorderSide? borderSide}) =>
      _SoftFieldBorder(borderSide: borderSide ?? this.borderSide);

  @override
  ShapeBorder scale(double t) =>
      _SoftFieldBorder(borderSide: borderSide.scale(t));

  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) => a is _SoftFieldBorder
      ? _SoftFieldBorder(
          borderSide: BorderSide.lerp(a.borderSide, borderSide, t),
        )
      : super.lerpFrom(a, t);

  @override
  ShapeBorder? lerpTo(ShapeBorder? b, double t) => b is _SoftFieldBorder
      ? _SoftFieldBorder(
          borderSide: BorderSide.lerp(borderSide, b.borderSide, t),
        )
      : super.lerpTo(b, t);

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => Path()
    ..addRRect(
      RRect.fromRectAndRadius(rect, _radius).deflate(borderSide.width),
    );

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) =>
      Path()..addRRect(RRect.fromRectAndRadius(rect, _radius));

  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    double? gapStart,
    double gapExtent = 0.0,
    double gapPercentage = 0.0,
    TextDirection? textDirection,
  }) {
    final field = RRect.fromRectAndRadius(rect, _radius);

    canvas
      ..save()
      ..clipPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(rect.inflate(24))
          ..addRRect(field),
      )
      ..drawRRect(
        field.shift(const Offset(0, 3)),
        Paint()
          ..color = _shadow
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.5),
      )
      ..restore();

    if (borderSide.style == BorderStyle.none || borderSide.width == 0) return;
    canvas.drawRRect(field.deflate(borderSide.width / 2), borderSide.toPaint());
  }

  @override
  bool operator ==(Object other) =>
      other is _SoftFieldBorder && other.borderSide == borderSide;

  @override
  int get hashCode => borderSide.hashCode;
}
