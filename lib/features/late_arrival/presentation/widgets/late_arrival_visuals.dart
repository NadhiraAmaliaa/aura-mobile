import 'package:flutter/material.dart';

import '../../../../shared/widgets/aura_form.dart';
import '../../../../shared/widgets/aura_notice.dart';

/// The Izin Datang Terlambat accent: the amber of the Izin page's
/// "Menunggu Persetujuan" card, on its pastel tint.
const lateArrivalAmber = Color(0xFF97610B);
const lateArrivalAmberTint = Color(0xFFFFEBC4);

// Status pill colours: the izin accent's green for a stored notice, a quiet
// grey when none can be sent.
const _green = Color(0xFF237A12);
const _greenTint = Color(0xFFE3F4DC);
const _greyTint = Color(0xFFEDF1F4);

/// Label and value styles of the IDT cards. Zero letter spacing overrides the
/// inherited M3 tracking, as on the AURA pages.
abstract final class LateArrivalText {
  static const label = TextStyle(
    color: AuraForm.bodyMuted,
    fontSize: 13,
    height: 1.35,
    letterSpacing: 0,
  );
  static const value = TextStyle(
    color: AuraForm.heading,
    fontSize: 15,
    fontWeight: FontWeight.w600,
    height: 1.35,
    letterSpacing: 0,
  );

  /// Free text (the reason): regular weight, so a long paragraph reads as
  /// text.
  static const prose = TextStyle(
    color: AuraForm.heading,
    fontSize: 15,
    fontWeight: FontWeight.w400,
    height: 1.45,
    letterSpacing: 0,
  );
}

/// The IDT icon on its amber rounded square, [size] wide.
class LateArrivalTile extends StatelessWidget {
  const LateArrivalTile({super.key, this.size = 48});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: lateArrivalAmberTint,
          borderRadius: BorderRadius.circular(size * 0.29),
        ),
        child: Icon(
          Icons.more_time_rounded,
          size: size * 0.55,
          color: lateArrivalAmber,
        ),
      ),
    );
  }
}

/// A small status pill: "Terkirim", "Belum terkonfirmasi" or "Tidak
/// tersedia".
class LateArrivalStatusPill extends StatelessWidget {
  const LateArrivalStatusPill.sent({super.key})
    : label = 'Terkirim',
      foreground = _green,
      background = _greenTint,
      icon = Icons.check_circle_rounded;

  const LateArrivalStatusPill.unconfirmed({super.key})
    : label = 'Belum terkonfirmasi',
      foreground = lateArrivalAmber,
      background = lateArrivalAmberTint,
      icon = Icons.sync_problem_rounded;

  const LateArrivalStatusPill.unavailable({super.key})
    : label = 'Tidak tersedia',
      foreground = AuraForm.bodyMuted,
      background = _greyTint,
      icon = null;

  final String label;
  final Color foreground;
  final Color background;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: const BorderRadius.all(Radius.circular(999)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 14, color: foreground),
              const SizedBox(width: 4),
            ],
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  color: foreground,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// An inline notice in AURA's Soft Semantic look: [icon], an optional
/// [title], [body] and an optional text [action].
class LateArrivalNotice extends StatelessWidget {
  const LateArrivalNotice({
    super.key,
    required this.colors,
    required this.icon,
    required this.body,
    this.title,
    this.action,
    this.onAction,
    this.isBusy = false,
  });

  final AuraNoticeColors colors;
  final IconData icon;
  final String? title;
  final String body;

  /// The action's label; shown only with [onAction].
  final String? action;
  final VoidCallback? onAction;

  /// Shows a spinner in the action's place while it runs.
  final bool isBusy;

  @override
  Widget build(BuildContext context) {
    final action = this.action;
    return DecoratedBox(
      decoration: AuraNotice.card(colors),
      child: Padding(
        padding: EdgeInsets.fromLTRB(14, 12, 14, action == null ? 12 : 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MergeSemantics(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(icon, size: 22, color: colors.ink),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (title != null) ...[
                          Text(title!, style: AuraNotice.title(colors)),
                          const SizedBox(height: 2),
                        ],
                        Text(body, style: AuraNotice.body(colors)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (action != null && onAction != null)
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(
                  onPressed: isBusy ? null : onAction,
                  style: AuraNotice.action(colors),
                  child: isBusy
                      ? SizedBox.square(
                          dimension: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: colors.ink,
                          ),
                        )
                      : Text(action, style: AuraNotice.actionLabel),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// "Riwayat Pengajuan"-style section heading, as the Izin page's "Pantau
/// Pengajuan".
class LateArrivalSectionHeading extends StatelessWidget {
  const LateArrivalSectionHeading(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      child: Row(
        children: [
          const Icon(Icons.eco_rounded, size: 21, color: Color(0xFF5791A8)),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                color: AuraForm.heading,
                fontWeight: FontWeight.w700,
                fontSize: 17,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
