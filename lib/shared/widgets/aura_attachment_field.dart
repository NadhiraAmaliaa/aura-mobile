import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'aura_form.dart';

// The upload panel's lavender accents.
const _lavenderFill = Color(0xFFF7F6FE);
const _lavenderDash = Color(0xFFB4AEE8);
const _lavenderTint = Color(0xFFE6E5FB);

/// Same breakpoint as `HomeLayout.largeText` (body text measured at 14sp):
/// side-by-side compositions stack.
bool _largeText(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(14) / 14 > 1.35;

/// [bytes] as a short size label: "1.2 MB", "350 KB" or "512 B".
String formatAttachmentSize(int bytes) {
  if (bytes >= 1024 * 1024) {
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
  if (bytes >= 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
  return '$bytes B';
}

/// AURA's compact upload area, shared by the request forms (Ajukan Izin /
/// Sakit, Izin Datang Terlambat): a lavender panel with a dashed outline, its
/// [title], the attachment rules and the "Pilih Berkas" action, or the
/// selected file.
///
/// Display only: picking, size limits and validation stay with each form.
/// The action sits beside the copy when the description still fits on two
/// lines next to it, and below the copy otherwise.
class AuraAttachmentField extends StatelessWidget {
  const AuraAttachmentField({
    super.key,
    required this.fileName,
    required this.fileSize,
    required this.errorText,
    required this.isRequired,
    required this.enabled,
    required this.onPick,
    required this.onRemove,
    this.title = 'Lampiran Bukti',
  });

  final String? fileName;
  final int fileSize;
  final String? errorText;
  final bool isRequired;
  final bool enabled;
  final VoidCallback onPick;
  final VoidCallback onRemove;

  /// The panel's heading; a red "*" follows it when [isRequired].
  final String title;

  // A no-break space keeps "5 MB" together instead of orphaning "MB.".
  static const _description =
      'PDF atau gambar (jpg, jpeg, png, webp), maksimal 5 MB.';
  static const _titleStyle = TextStyle(
    color: AuraForm.heading,
    fontSize: 14,
    fontWeight: FontWeight.w700,
    height: 1.3,
    letterSpacing: 0,
  );
  static const _descriptionStyle = TextStyle(
    color: AuraForm.bodyMuted,
    fontSize: 12,
    height: 1.35,
    letterSpacing: 0,
  );
  static const _actionStyle = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w700,
    letterSpacing: 0,
  );
  static const _radius = 18.0;
  static const _badgeSize = 40.0;
  static const _gap = 12.0;

  /// Pill padding, icon and gap around the "Pilih Berkas" label.
  static const _actionChrome = 14 * 2 + 18 + 8.0;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CustomPaint(
          foregroundPainter: _DashedBorderPainter(
            color: errorText != null ? scheme.error : _lavenderDash,
            radius: _radius,
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: _lavenderFill,
              borderRadius: BorderRadius.circular(_radius),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: LayoutBuilder(
                builder: (context, constraints) =>
                    _content(context, constraints.maxWidth, scheme.error),
              ),
            ),
          ),
        ),
        if (errorText != null) AuraFieldError(message: errorText!),
      ],
    );
  }

  Widget _content(BuildContext context, double maxWidth, Color errorColor) {
    final copyWidth = maxWidth - _badgeSize - _gap;
    final pickWidth =
        AuraForm.textSize(context, 'Pilih Berkas', _actionStyle).width +
        _actionChrome;
    final besideWidth = copyWidth - _gap - pickWidth;
    final lineHeight = AuraForm.textSize(
      context,
      'M',
      _descriptionStyle,
    ).height;
    final beside =
        fileName == null &&
        !_largeText(context) &&
        besideWidth > 0 &&
        AuraForm.textSize(context, '$title *', _titleStyle).width <=
            besideWidth &&
        AuraForm.textSize(
              context,
              _description,
              _descriptionStyle,
              maxWidth: besideWidth,
            ).height <=
            lineHeight * 2 + 0.5;

    const badge = SizedBox.square(
      dimension: _badgeSize,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: _lavenderTint,
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
        child: Icon(Icons.attach_file_rounded, size: 22, color: AuraForm.navy),
      ),
    );
    final copy = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(
            text: title,
            children: [
              if (isRequired)
                TextSpan(
                  text: ' *',
                  style: TextStyle(color: errorColor),
                ),
            ],
          ),
          style: _titleStyle,
        ),
        const SizedBox(height: 2),
        const Text(_description, style: _descriptionStyle),
      ],
    );
    final pick = OutlinedButton.icon(
      onPressed: enabled ? onPick : null,
      icon: const Icon(Icons.file_upload_outlined, size: 18),
      label: const Text('Pilih Berkas', style: _actionStyle),
      style: OutlinedButton.styleFrom(
        foregroundColor: AuraForm.navy,
        backgroundColor: Colors.white,
        side: const BorderSide(color: AuraForm.navy),
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        minimumSize: const Size(0, 40),
      ),
    );

    if (beside) {
      return Row(
        children: [
          badge,
          const SizedBox(width: _gap),
          Expanded(child: copy),
          const SizedBox(width: _gap),
          pick,
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            badge,
            const SizedBox(width: _gap),
            Expanded(child: copy),
          ],
        ),
        const SizedBox(height: 12),
        if (fileName != null)
          Material(
            color: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: const BorderSide(color: _lavenderTint),
            ),
            child: ListTile(
              contentPadding: const EdgeInsetsDirectional.only(
                start: 12,
                end: 4,
              ),
              horizontalTitleGap: 12,
              leading: const Icon(
                Icons.insert_drive_file_outlined,
                color: AuraForm.navy,
              ),
              title: Text(
                fileName!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AuraForm.heading,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text(
                formatAttachmentSize(fileSize),
                style: const TextStyle(color: AuraForm.bodyMuted, fontSize: 12),
              ),
              trailing: IconButton(
                icon: const Icon(Icons.close),
                onPressed: enabled ? onRemove : null,
                tooltip: 'Hapus lampiran',
              ),
            ),
          )
        else
          // Indented under the copy when it fits there.
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Padding(
              padding: EdgeInsetsDirectional.only(
                start: pickWidth <= copyWidth ? _badgeSize + _gap : 0,
              ),
              child: pick,
            ),
          ),
      ],
    );
  }
}

/// Dashed rounded outline for the upload area, cut from the rounded
/// rectangle's path so no extra package is needed.
class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter({required this.color, required this.radius});

  final Color color;
  final double radius;

  static const _dash = 6.0;
  static const _space = 4.0;
  static const _strokeWidth = 1.2;

  @override
  void paint(Canvas canvas, Size size) {
    final outline = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(_strokeWidth / 2),
          Radius.circular(radius),
        ),
      );
    final dashes = Path();
    for (final metric in outline.computeMetrics()) {
      for (var start = 0.0; start < metric.length; start += _dash + _space) {
        dashes.addPath(
          metric.extractPath(start, math.min(start + _dash, metric.length)),
          Offset.zero,
        );
      }
    }
    canvas.drawPath(
      dashes,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = _strokeWidth,
    );
  }

  @override
  bool shouldRepaint(_DashedBorderPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.radius != radius;
}
