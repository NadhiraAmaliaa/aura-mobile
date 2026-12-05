import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'aura_form.dart';

/// What an [AuraAlertDialog] tells the user, which sets its accent: amber for
/// a warning, red for a security block, AURA navy for an error or a
/// confirmation.
enum AuraDialogTone { warning, security, error, confirmation }

/// How an [AuraDialogAction] is drawn.
enum AuraDialogActionStyle {
  /// Navy and filled: the action the dialog leads to.
  primary,

  /// White with a hairline outline, beside the primary or destructive one.
  secondary,

  /// Red and filled, for a confirmation that ends something.
  destructive,
}

/// One button of an [AuraAlertDialog].
@immutable
class AuraDialogAction {
  const AuraDialogAction({
    required this.label,
    required this.onPressed,
    this.style = AuraDialogActionStyle.primary,
  });

  final String label;
  final VoidCallback onPressed;
  final AuraDialogActionStyle style;
}

/// AURA's alert dialog: a white card with a thin line in the [tone]'s colour
/// along its top, [icon] in a pastel tile beside [title], [message] below and
/// [actions] across the bottom, in the order given.
///
/// Only the look is AURA's. It is still an [AlertDialog], so callers keep their
/// own `showDialog` options, `PopScope` and callbacks. Primary and secondary
/// actions are [TextButton]s and a destructive one a [FilledButton], the button
/// widgets these dialogs always used. Every colour is its own, so the dialog
/// stays light when the system is in dark mode, like the AURA pages.
class AuraAlertDialog extends StatelessWidget {
  const AuraAlertDialog({
    super.key,
    required this.tone,
    required this.icon,
    required this.title,
    required this.message,
    required this.actions,
  });

  final AuraDialogTone tone;
  final IconData icon;
  final String title;
  final String message;
  final List<AuraDialogAction> actions;

  static const _inset = EdgeInsets.symmetric(horizontal: 28, vertical: 24);
  static const _padding = 24.0;
  static const _accentHeight = 4.0;
  static const _tileSize = 44.0;
  static const _tileGap = 14.0;
  static const _buttonGap = 10.0;
  static const _buttonPadding = EdgeInsets.symmetric(
    horizontal: 12,
    vertical: 10,
  );

  // Zero letter spacing overrides the inherited M3 tracking, as on the AURA
  // pages. Styled on the Text so it merges with the theme's style (and its
  // font family) instead of replacing it.
  static const _titleStyle = TextStyle(
    color: AuraForm.heading,
    fontSize: 17,
    fontWeight: FontWeight.w700,
    height: 1.3,
    letterSpacing: 0,
  );
  static const _messageStyle = TextStyle(
    color: AuraForm.bodyMuted,
    fontSize: 14,
    height: 1.5,
    letterSpacing: 0,
  );
  static const _labelStyle = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w700,
    letterSpacing: 0,
  );

  // The Profil menu's tile pastels and their icon colours.
  static const _amber = Color(0xFFD48A0C);
  static const _amberTint = Color(0xFFFFF1D6);
  static const _red = Color(0xFFC62F3B);
  static const _redTint = Color(0xFFFDE3E3);
  static const _blueTint = Color(0xFFE3EEFF);

  ({Color accent, Color tint}) get _colours => switch (tone) {
    AuraDialogTone.warning => (accent: _amber, tint: _amberTint),
    AuraDialogTone.security => (accent: _red, tint: _redTint),
    AuraDialogTone.error ||
    AuraDialogTone.confirmation => (accent: AuraForm.navy, tint: _blueTint),
  };

  /// The widest the text and buttons can be: the screen less the dialog's
  /// insets and its own padding. A dialog is narrower only when everything
  /// in it already fits on one line.
  static double _contentWidth(BuildContext context) => math.max(
    0,
    MediaQuery.sizeOf(context).width -
        MediaQuery.viewInsetsOf(context).horizontal -
        _inset.horizontal -
        2 * _padding,
  );

  static ButtonStyle _buttonStyle(AuraDialogActionStyle style) {
    const shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(14)),
    );
    const minimumSize = Size(64, 46);
    return switch (style) {
      AuraDialogActionStyle.primary => TextButton.styleFrom(
        backgroundColor: AuraForm.navy,
        foregroundColor: Colors.white,
        shape: shape,
        minimumSize: minimumSize,
        padding: _buttonPadding,
      ),
      AuraDialogActionStyle.secondary => TextButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: AuraForm.navy,
        side: const BorderSide(color: AuraForm.fieldBorder),
        shape: shape,
        minimumSize: minimumSize,
        padding: _buttonPadding,
      ),
      AuraDialogActionStyle.destructive => FilledButton.styleFrom(
        backgroundColor: _red,
        foregroundColor: Colors.white,
        elevation: 0,
        shape: shape,
        minimumSize: minimumSize,
        padding: _buttonPadding,
      ),
    };
  }

  Widget _button(AuraDialogAction action) {
    final label = Text(
      action.label,
      style: _labelStyle,
      textAlign: TextAlign.center,
    );
    final style = _buttonStyle(action.style);
    return action.style == AuraDialogActionStyle.destructive
        ? FilledButton(onPressed: action.onPressed, style: style, child: label)
        : TextButton(onPressed: action.onPressed, style: style, child: label);
  }

  /// Of two buttons the second, the dialog's main action, takes three fifths
  /// of the row; otherwise they share it equally.
  int _flex(int index) => actions.length == 2 ? (index == 0 ? 2 : 3) : 1;

  /// Whether every label fits on one line in its share of a row; if not, the
  /// buttons stack in the same order.
  bool _buttonsFitInRow(BuildContext context, double width) {
    final style =
        Theme.of(context).textTheme.labelLarge?.merge(_labelStyle) ??
        _labelStyle;
    final totalFlex = List.generate(
      actions.length,
      _flex,
    ).fold(0, (a, b) => a + b);
    final shareWidth = width - _buttonGap * (actions.length - 1);
    for (var i = 0; i < actions.length; i++) {
      final needed =
          AuraForm.textSize(context, actions[i].label, style).width +
          _buttonPadding.horizontal;
      if (needed > shareWidth * _flex(i) / totalFlex) return false;
    }
    return true;
  }

  /// Whether the title's longest word fits beside the icon tile; if not, the
  /// tile goes above the title so no word is broken.
  bool _titleFitsBesideTile(BuildContext context, double width) {
    final style =
        Theme.of(context).textTheme.headlineSmall?.merge(_titleStyle) ??
        _titleStyle;
    final available = width - _tileSize - _tileGap;
    return title
        .split(RegExp(r'\s+'))
        .every(
          (word) => AuraForm.textSize(context, word, style).width <= available,
        );
  }

  @override
  Widget build(BuildContext context) {
    final colours = _colours;
    final width = _contentWidth(context);
    final tile = SizedBox.square(
      dimension: _tileSize,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colours.tint,
          borderRadius: const BorderRadius.all(Radius.circular(14)),
        ),
        child: Icon(icon, size: 24, color: colours.accent),
      ),
    );
    final titleText = Text(
      title,
      style: _titleStyle,
      textAlign: TextAlign.start,
    );
    final buttons = [for (final action in actions) _button(action)];

    return AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.transparent,
      // Rounds the accent line's ends with the card.
      clipBehavior: Clip.antiAlias,
      insetPadding: _inset,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(20)),
      ),
      // The padding lives inside each part: AlertDialog narrows the title's
      // and content's side padding at large text sizes but not the actions',
      // which would put the text and the buttons out of line.
      titlePadding: EdgeInsets.zero,
      contentPadding: EdgeInsets.zero,
      actionsPadding: const EdgeInsets.all(_padding),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ColoredBox(
            color: colours.accent,
            child: const SizedBox(height: _accentHeight),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(_padding, 20, _padding, 0),
            child: _titleFitsBesideTile(context, width)
                ? Row(
                    children: [
                      tile,
                      const SizedBox(width: _tileGap),
                      Expanded(child: titleText),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [tile, const SizedBox(height: 12), titleText],
                  ),
          ),
        ],
      ),
      // When a long text at a large text size outgrows the screen, the title
      // and message scroll and the buttons stay in view.
      scrollable: true,
      content: Padding(
        padding: const EdgeInsets.fromLTRB(_padding, 14, _padding, 0),
        child: Text(message, style: _messageStyle),
      ),
      actions: [
        if (_buttonsFitInRow(context, width))
          Row(
            children: [
              for (var i = 0; i < buttons.length; i++) ...[
                if (i > 0) const SizedBox(width: _buttonGap),
                Expanded(flex: _flex(i), child: buttons[i]),
              ],
            ],
          )
        else
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < buttons.length; i++) ...[
                if (i > 0) const SizedBox(height: _buttonGap),
                buttons[i],
              ],
            ],
          ),
      ],
    );
  }
}
