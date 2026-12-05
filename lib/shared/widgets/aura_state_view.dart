import 'package:flutter/material.dart';

import 'aura_form.dart';

/// The icon of an error or empty state: a soft rounded tile in AURA's Soft
/// Semantic palette, red for an error and blue for an empty list.
class AuraStateIcon extends StatelessWidget {
  const AuraStateIcon.error(this.icon, {super.key})
    : _tint = const Color(0xFFFDE3E3),
      _ink = const Color(0xFFC62F3B);

  const AuraStateIcon.empty(this.icon, {super.key})
    : _tint = const Color(0xFFE3EEFF),
      _ink = const Color(0xFF3D72C9);

  final IconData icon;
  final Color _tint;
  final Color _ink;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SizedBox.square(
        dimension: 64,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: _tint,
            borderRadius: const BorderRadius.all(Radius.circular(20)),
          ),
          child: Icon(icon, size: 30, color: _ink),
        ),
      ),
    );
  }
}

/// Text styles of the error and empty states. Zero letter spacing overrides
/// the inherited M3 tracking, as on the AURA pages.
abstract final class AuraStateText {
  /// An error's message, in the heading navy.
  static const message = TextStyle(
    color: AuraForm.heading,
    fontSize: 14,
    fontWeight: FontWeight.w500,
    height: 1.45,
    letterSpacing: 0,
  );

  /// An empty list's message, quieter.
  static const quiet = TextStyle(
    color: AuraForm.bodyMuted,
    fontSize: 14,
    height: 1.45,
    letterSpacing: 0,
  );
}

/// The "Coba lagi" action of an error state: a light blue pill with a refresh
/// icon. Still a [FilledButton], as the tonal button it replaces.
class AuraRetryButton extends StatelessWidget {
  const AuraRetryButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  static final _style = FilledButton.styleFrom(
    backgroundColor: const Color(0xFFE3EEFF),
    foregroundColor: AuraForm.navy,
    minimumSize: const Size(0, 44),
    padding: const EdgeInsets.symmetric(horizontal: 22),
    shape: const StadiumBorder(),
  );

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: onPressed,
      style: _style,
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.refresh_rounded, size: 18),
          SizedBox(width: 8),
          Flexible(
            child: Text(
              'Coba lagi',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                letterSpacing: 0,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
