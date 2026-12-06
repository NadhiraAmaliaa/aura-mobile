import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../app/router/routes.dart';
import '../../../../core/error/app_exception.dart';
import '../../../../core/network/api_result.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../../shared/widgets/aura_dialog.dart';
import '../../../../shared/widgets/aura_form.dart';
import '../../../../shared/widgets/aura_snack_bar.dart';
import '../../../auth/data/models/user_model.dart';
import '../../../auth/presentation/providers/auth_notifier.dart';
import '../../../auth/presentation/providers/auth_state.dart';
import '../providers/avatar_notifier.dart';
import '../widgets/profile_section.dart';

const _pastelBlueBorder = Color(0xFFD3E2F8);

/// The intern's profile home.
///
/// Presents the profile card (photo + name + NIM), a read-only "Informasi
/// Kontak" section with a single edit affordance in its header, and the profile
/// menu (Informasi Magang, Ganti Password, Logout). The card's camera button
/// lets the intern change or remove their profile photo.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(authProvider);
    final user = switch (state) {
      AsyncData(value: Authenticated(:final user)) => user,
      _ => null,
    };
    final horizontal = AuraForm.pageInset(MediaQuery.sizeOf(context).width);

    return AuraPageScaffold(
      title: 'Profil',
      foregroundColor: profileNavy,
      centerTitle: true,
      body: user == null
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              top: false,
              child: ListView(
                padding: EdgeInsets.fromLTRB(horizontal, 8, horizontal, 28),
                children: [
                  _ProfileHeader(user: user),
                  const SizedBox(height: profileSectionGap),
                  _ContactSection(user: user),
                  const SizedBox(height: profileSectionGap),
                  _MenuSection(user: user),
                ],
              ),
            ),
    );
  }
}

/// The profile card: the photo with its camera button, the name and the NIM
/// pill, over soft waves in the bottom-right corner.
/// The profile card's sizes: normal, or a step smaller on narrow phones.
typedef _HeaderSizes = ({
  EdgeInsets padding,
  double avatar,
  double avatarGap,
  TextStyle name,
  double nameGap,
  EdgeInsets pillPadding,
  TextStyle pill,
});

class _ProfileHeader extends ConsumerWidget {
  const _ProfileHeader({required this.user});

  final UserModel user;

  /// Narrower cards than this (phones under ~356dp) take the compact sizes,
  /// so the name and NIM still fit beside the photo.
  static const _compactBelow = 280.0;

  static const _normal = (
    padding: EdgeInsets.fromLTRB(18, 20, 18, 24),
    avatar: _Avatar.normalSize,
    avatarGap: 18.0,
    name: TextStyle(
      color: profileNavy,
      fontSize: 22,
      fontWeight: FontWeight.w700,
      height: 1.2,
      letterSpacing: 0,
    ),
    nameGap: 10.0,
    pillPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 6),
    pill: TextStyle(
      color: profileNavy,
      fontSize: 14,
      fontWeight: FontWeight.w600,
      height: 1.3,
      letterSpacing: 0,
    ),
  );

  static const _compact = (
    padding: EdgeInsets.fromLTRB(16, 18, 16, 20),
    avatar: 72.0,
    avatarGap: 14.0,
    name: TextStyle(
      color: profileNavy,
      fontSize: 19,
      fontWeight: FontWeight.w700,
      height: 1.2,
      letterSpacing: 0,
    ),
    nameGap: 8.0,
    pillPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 5),
    pill: TextStyle(
      color: profileNavy,
      fontSize: 13,
      fontWeight: FontWeight.w600,
      height: 1.3,
      letterSpacing: 0,
    ),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The identifier named after the institution: "… (NIM)", "… (NISN)".
    final intern = user.intern;
    final identifier = intern == null
        ? null
        : '${intern.nim} (${intern.identifierLabel})';
    final isBusy = ref.watch(avatarProvider).isLoading;
    final avatarUrl = ref.watch(appEnvProvider).resolveAssetUrl(user.avatarUrl);

    return ProfileCard(
      child: Stack(
        children: [
          const Positioned.fill(
            child: CustomPaint(painter: _CardWavePainter()),
          ),
          LayoutBuilder(
            builder: (context, outer) {
              final sizes =
                  outer.maxWidth - _normal.padding.horizontal < _compactBelow
                  ? _compact
                  : _normal;
              final avatar = _Avatar(
                avatarUrl: avatarUrl,
                isBusy: isBusy,
                size: sizes.avatar,
                onEditPhoto: () => _showPhotoOptions(context, ref),
              );
              return Padding(
                padding: sizes.padding,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final identity = _identity(identifier, sizes);
                    // Beside the photo, as in the reference, while the NIM
                    // pill and every word of the name fit there; under it
                    // otherwise (large text).
                    final besideWidth =
                        constraints.maxWidth - sizes.avatar - sizes.avatarGap;
                    if (besideWidth >=
                        _identityWidth(context, identifier, sizes)) {
                      return Row(
                        children: [
                          avatar,
                          SizedBox(width: sizes.avatarGap),
                          Expanded(child: identity),
                        ],
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [avatar, const SizedBox(height: 16), identity],
                    );
                  },
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _identity(String? identifier, _HeaderSizes sizes) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(user.name, style: sizes.name),
        if (identifier != null) ...[
          SizedBox(height: sizes.nameGap),
          DecoratedBox(
            // A pill on one line; a rounded box if large text wraps it.
            decoration: const BoxDecoration(
              color: profilePastelBlue,
              borderRadius: BorderRadius.all(Radius.circular(16)),
            ),
            child: Padding(
              padding: sizes.pillPadding,
              child: Text(identifier, style: sizes.pill),
            ),
          ),
        ],
      ],
    );
  }

  /// The narrowest width that keeps the NIM pill on one line and no word of
  /// the name broken.
  double _identityWidth(
    BuildContext context,
    String? identifier,
    _HeaderSizes sizes,
  ) {
    final widestWord = user.name
        .split(RegExp(r'\s+'))
        .map((word) => AuraForm.textSize(context, word, sizes.name).width)
        .fold(0.0, math.max);
    final pill = identifier == null
        ? 0.0
        : AuraForm.textSize(context, identifier, sizes.pill).width +
              sizes.pillPadding.horizontal;
    return math.max(widestWord, pill);
  }

  Future<void> _showPhotoOptions(BuildContext context, WidgetRef ref) async {
    if (ref.read(avatarProvider).isLoading) return;

    final hasPhoto = user.avatarUrl != null;
    final choice = await showModalBottomSheet<_PhotoAction>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Ambil dari kamera'),
              onTap: () => Navigator.of(context).pop(_PhotoAction.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Pilih dari galeri'),
              onTap: () => Navigator.of(context).pop(_PhotoAction.gallery),
            ),
            if (hasPhoto)
              ListTile(
                leading: Icon(
                  Icons.delete_outline,
                  color: Theme.of(context).colorScheme.error,
                ),
                title: Text(
                  'Hapus foto',
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
                onTap: () => Navigator.of(context).pop(_PhotoAction.remove),
              ),
          ],
        ),
      ),
    );

    if (choice == null || !context.mounted) return;

    switch (choice) {
      case _PhotoAction.camera:
        await _pickAndUpload(context, ref, ImageSource.camera);
      case _PhotoAction.gallery:
        await _pickAndUpload(context, ref, ImageSource.gallery);
      case _PhotoAction.remove:
        await _removePhoto(context, ref);
    }
  }

  Future<void> _pickAndUpload(
    BuildContext context,
    WidgetRef ref,
    ImageSource source,
  ) async {
    final XFile? picked;
    try {
      picked = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
    } on Object {
      if (context.mounted) {
        _showMessage(
          context,
          'Tidak dapat mengakses kamera atau galeri.',
          tone: AuraSnackTone.error,
        );
      }
      return;
    }
    if (picked == null) return;

    final result = await ref
        .read(avatarProvider.notifier)
        .upload(File(picked.path));
    if (!context.mounted) return;

    result.fold(
      onSuccess: (_) => _showMessage(
        context,
        'Foto profil berhasil diperbarui.',
        tone: AuraSnackTone.success,
      ),
      onFailure: (error) => _showMessage(
        context,
        _errorMessage(error),
        tone: AuraSnackTone.error,
      ),
    );
  }

  Future<void> _removePhoto(BuildContext context, WidgetRef ref) async {
    final result = await ref.read(avatarProvider.notifier).remove();
    if (!context.mounted) return;

    result.fold(
      onSuccess: (_) => _showMessage(
        context,
        'Foto profil dihapus.',
        tone: AuraSnackTone.success,
      ),
      onFailure: (error) => _showMessage(
        context,
        _errorMessage(error),
        tone: AuraSnackTone.error,
      ),
    );
  }

  String _errorMessage(AppException error) {
    if (error is ValidationException) {
      final photoErrors = error.errors['photo'];
      if (photoErrors != null && photoErrors.isNotEmpty) {
        return photoErrors.first;
      }
    }
    return error.message;
  }

  void _showMessage(
    BuildContext context,
    String message, {
    required AuraSnackTone tone,
  }) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(auraSnackBar(message, tone: tone));
  }
}

/// The action chosen from the profile-photo bottom sheet.
enum _PhotoAction { camera, gallery, remove }

/// The round photo on a white layer inside a soft green-to-mint ring, with
/// the navy camera button on its lower right.
class _Avatar extends StatelessWidget {
  const _Avatar({
    required this.avatarUrl,
    required this.isBusy,
    required this.onEditPhoto,
    this.size = _Avatar.normalSize,
  });

  final String? avatarUrl;
  final bool isBusy;
  final VoidCallback onEditPhoto;
  final double size;

  static const normalSize = 88.0;
  static const _ringWidth = 3.0;
  static const _ringGap = 3.0;
  static const _placeholder = Color(0xFF5E7787);

  /// As in the reference: pastel green on the left and lower left, easing
  /// into a light mint teal on the upper right and right.
  static const _ring = SweepGradient(
    colors: [_ringMint, _ringGreen, _ringMint],
    // Mint at half past one, green opposite it at half past seven.
    transform: GradientRotation(-math.pi / 4),
  );
  static const _ringGreen = Color(0xFF9DD39A);
  static const _ringMint = Color(0xFFA6DCD3);

  @override
  Widget build(BuildContext context) {
    final url = avatarUrl;
    const inset = _ringWidth + _ringGap;

    return SizedBox.square(
      dimension: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: _ring,
              ),
              child: Padding(
                padding: const EdgeInsets.all(_ringWidth),
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(_ringGap),
                    child: CircleAvatar(
                      radius: size / 2 - inset,
                      backgroundColor: profilePastelBlue,
                      foregroundColor: _placeholder,
                      backgroundImage: url == null ? null : NetworkImage(url),
                      child: url == null
                          // 48dp at the normal size, in proportion.
                          ? Icon(Icons.person, size: size * 48 / normalSize)
                          : null,
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (isBusy)
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsets.all(inset),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: profileNavy.withValues(alpha: 0.45),
                  ),
                  child: const Center(
                    child: SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          Positioned(
            right: -4,
            bottom: -2,
            child: Semantics(
              container: true,
              button: true,
              label: 'Ubah foto profil',
              child: Material(
                color: profileNavy,
                shape: const CircleBorder(
                  side: BorderSide(color: Colors.white, width: 2.5),
                ),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: isBusy ? null : onEditPhoto,
                  child: const Padding(
                    padding: EdgeInsets.all(8),
                    child: Icon(
                      Icons.photo_camera,
                      size: 18,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Soft, layered pastel hills in the profile card's bottom-right corner, as
/// in the reference: soft yellow rising highest into the corner at the back,
/// a pastel green swell in front of it and a translucent mint wave lowest at
/// the front, each fading in from the left so the layers blend. At the right
/// edge they read, top to bottom, as yellow, green and mint bands.
///
/// The hills sit in a fixed band along the bottom, behind the content, and
/// span at most [_maxSpan], so they keep their shape however tall or wide the
/// card grows.
class _CardWavePainter extends CustomPainter {
  const _CardWavePainter();

  /// The share of the card's width the hills cover, from its right edge.
  static const _spanFactor = 0.46;
  static const _maxSpan = 240.0;

  @override
  void paint(Canvas canvas, Size size) {
    final span = math.min(size.width * _spanFactor, _maxSpan);
    final left = size.width - span;
    final band = Rect.fromLTRB(left, size.height - 48, size.width, size.height);

    // Back to front. Positions are fractions of the span from its left end;
    // heights are dp above the card's bottom edge.
    _paintHill(
      canvas,
      band,
      _hill(size, left, span, start: 0.5, crest: 1, crestHeight: 46, end: 46),
      const [Color(0x00F5E2A0), Color(0xE6F5E2A0)],
      const [0.6, 0.85],
    );
    _paintHill(
      canvas,
      band,
      _hill(
        size,
        left,
        span,
        start: 0.12,
        crest: 0.74,
        crestHeight: 33,
        end: 30,
      ),
      // Pastel green, warming toward the yellow in the corner.
      const [
        Color(0x00C9E6B8),
        Color(0xFFC9E6B8),
        Color(0xFFBFE0A7),
        Color(0xFFD9E6A6),
      ],
      const [0.1, 0.38, 0.72, 1],
    );
    _paintHill(
      canvas,
      band,
      _hill(size, left, span, start: 0, crest: 0.48, crestHeight: 21, end: 14),
      // A translucent mint, so the green shows through where they overlap.
      const [Color(0x00B7E1D5), Color(0xB3B7E1D5), Color(0xBFAADBCC)],
      const [0, 0.3, 1],
    );
  }

  /// A hill rising from the bottom edge at [start] to [crestHeight] at
  /// [crest], then easing to [end] at the card's right edge. Both curves meet
  /// level, at the foot and at the crest, so the outline reads as a soft wave
  /// rather than a slope.
  Path _hill(
    Size size,
    double left,
    double span, {
    required double start,
    required double crest,
    required double crestHeight,
    required double end,
  }) {
    final bottom = size.height;
    final startX = left + span * start;
    final crestX = left + span * crest;
    final crestY = bottom - crestHeight;
    final rise = crestX - startX;
    final fall = size.width - crestX;
    return Path()
      ..moveTo(startX, bottom)
      ..cubicTo(
        startX + rise * 0.55,
        bottom,
        crestX - rise * 0.45,
        crestY,
        crestX,
        crestY,
      )
      ..cubicTo(
        crestX + fall * 0.5,
        crestY,
        size.width - fall * 0.35,
        bottom - end,
        size.width,
        bottom - end,
      )
      ..lineTo(size.width, bottom)
      ..close();
  }

  /// Fills [hill] with a left-to-right gradient of [colors] at [stops]
  /// across the span, each starting transparent so it fades in.
  void _paintHill(
    Canvas canvas,
    Rect band,
    Path hill,
    List<Color> colors,
    List<double> stops,
  ) {
    canvas.drawPath(
      hill,
      Paint()
        ..shader = LinearGradient(
          colors: colors,
          stops: stops,
        ).createShader(band),
    );
  }

  @override
  bool shouldRepaint(_CardWavePainter oldDelegate) => false;
}

class _ContactSection extends StatelessWidget {
  const _ContactSection({required this.user});

  final UserModel user;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ProfileSectionHeader(
          title: 'Informasi Kontak',
          action: IconButton(
            tooltip: 'Ubah kontak',
            onPressed: () => context.pushNamed(RouteNames.profileContact),
            style: IconButton.styleFrom(
              backgroundColor: profilePastelBlue,
              foregroundColor: profileNavy,
              fixedSize: const Size.square(44),
              side: const BorderSide(color: _pastelBlueBorder),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            icon: const Icon(Icons.edit_outlined, size: 22),
          ),
        ),
        const SizedBox(height: profileTitleGap),
        ProfileCard(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 18),
            child: Column(
              children: [
                ProfileInfoRow(
                  icon: Icons.mail_outline,
                  tint: profilePastelBlue,
                  color: const Color(0xFF3D72C9),
                  label: 'Email',
                  value: user.email ?? '-',
                  // Wraps after the "@" before breaking inside a word.
                  breakAfterAt: true,
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: ProfileRowDivider(end: profileRowInset),
                ),
                ProfileInfoRow(
                  icon: Icons.call_outlined,
                  tint: const Color(0xFFE3F4DC),
                  color: const Color(0xFF2E7D1E),
                  label: 'Nomor HP',
                  value: user.intern?.phone ?? '-',
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _MenuSection extends ConsumerWidget {
  const _MenuSection({required this.user});

  final UserModel user;

  static const _logoutRed = Color(0xFFC62F3B);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // As tall as the contact title, whose edit button's 48dp tap target
        // makes it taller, so both sections sit the same distance from their
        // cards.
        ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: kMinInteractiveDimension,
          ),
          child: const ProfileSectionHeader(title: 'Menu'),
        ),
        const SizedBox(height: profileTitleGap),
        ProfileCard(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              children: [
                _MenuTile(
                  icon: Icons.description_outlined,
                  tint: profilePastelBlue,
                  iconColor: const Color(0xFF3D72C9),
                  title: 'Informasi Magang',
                  onTap: () => context.pushNamed(RouteNames.profileInternship),
                ),
                const ProfileRowDivider(end: profileRowInset),
                _MenuTile(
                  icon: Icons.lock_outline,
                  tint: const Color(0xFFFFF1D6),
                  iconColor: const Color(0xFFD48A0C),
                  title: 'Ganti Password',
                  onTap: () => context.pushNamed(RouteNames.profilePassword),
                ),
                const ProfileRowDivider(end: profileRowInset),
                _MenuTile(
                  icon: Icons.logout,
                  tint: const Color(0xFFFDE3E3),
                  iconColor: _logoutRed,
                  title: 'Logout',
                  titleColor: _logoutRed,
                  onTap: () => _confirmLogout(context, ref),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _confirmLogout(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AuraAlertDialog(
        tone: AuraDialogTone.confirmation,
        icon: Icons.logout,
        title: 'Keluar',
        message: 'Apakah Anda yakin ingin keluar dari akun?',
        actions: [
          AuraDialogAction(
            label: 'Batal',
            style: AuraDialogActionStyle.secondary,
            onPressed: () => Navigator.of(context).pop(false),
          ),
          AuraDialogAction(
            label: 'Keluar',
            style: AuraDialogActionStyle.destructive,
            onPressed: () => Navigator.of(context).pop(true),
          ),
        ],
      ),
    );

    if (confirmed ?? false) {
      await ref.read(authProvider.notifier).logout();
    }
  }
}

/// One menu entry: its icon tile, title and a chevron, tappable across the
/// card's full width.
class _MenuTile extends StatelessWidget {
  const _MenuTile({
    required this.icon,
    required this.tint,
    required this.iconColor,
    required this.title,
    required this.onTap,
    this.titleColor = AuraForm.heading,
  });

  final IconData icon;
  final Color tint;
  final Color iconColor;
  final String title;
  final Color titleColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: profileRowInset,
          vertical: 12,
        ),
        child: Row(
          children: [
            ProfileIconTile(icon: icon, tint: tint, color: iconColor),
            const SizedBox(width: profileTileGap),
            Expanded(
              child: Text(
                title,
                style: profileValueStyle.copyWith(color: titleColor),
              ),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.chevron_right, color: AuraForm.bodyMuted),
          ],
        ),
      ),
    );
  }
}
