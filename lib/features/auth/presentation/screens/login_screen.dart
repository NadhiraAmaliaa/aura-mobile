import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../widgets/login_backdrop.dart';
import '../widgets/login_form.dart';
import '../widgets/login_glass_card.dart';
import '../widgets/login_style.dart';

/// Intern login page. Layout and branding only — all form logic lives in
/// [LoginForm].
///
/// Follows the approved login reference: the AURA logo and subtitle above an
/// academic illustration that rests on the top edge of a frosted-glass card
/// holding the form, over a pale-blue backdrop with blue and gold curves.
class LoginScreen extends ConsumerWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Read above the Scaffold, which takes the keyboard out of its body's
    // insets: the page keeps the same size and safe-area margins whether
    // the keyboard is open or not.
    final screen = MediaQuery.sizeOf(context);
    final safeArea = MediaQuery.viewPaddingOf(context);

    return Theme(
      data: LoginStyle.theme,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark.copyWith(
          statusBarColor: Colors.transparent,
        ),
        child: Scaffold(
          body: _LoginPage(screen: screen, safeArea: safeArea),
        ),
      ),
    );
  }
}

/// Widest the card grows, on tablets.
const double _maxCardWidth = 420;

/// Width ÷ height of the illustration artwork.
const double _illustrationAspect = 1171 / 744;

/// The whole page, backdrop included, as one scrollable composition.
///
/// The page is at least as tall as the screen, whatever the keyboard does.
/// When the keyboard opens, the Scaffold only shortens the viewport, and the
/// page scrolls as one piece — artwork, logo and form together — to keep
/// the focused field in view.
class _LoginPage extends StatelessWidget {
  const _LoginPage({required this.screen, required this.safeArea});

  final Size screen;
  final EdgeInsets safeArea;

  @override
  Widget build(BuildContext context) {
    final width = screen.width - safeArea.horizontal;
    // A slim margin that follows the screen width: about 16dp on a typical
    // phone, never under 12dp on the smallest ones.
    final gutter = (width * 0.04).clamp(12.0, 20.0);
    final cardWidth = math.min(width - 2 * gutter, _maxCardWidth);
    // Taller phones get more air and slightly larger artwork.
    final room = ((screen.height - 620) / 220).clamp(0.0, 1.0);

    return SingleChildScrollView(
      // No bounce, so nothing shows past the artwork's edges.
      physics: const ClampingScrollPhysics(),
      child: Stack(
        children: [
          // Fills the page, so it scrolls with the content above it.
          const Positioned.fill(child: LoginBackdrop()),
          ConstrainedBox(
            constraints: BoxConstraints(minHeight: screen.height),
            child: Padding(
              padding: safeArea + EdgeInsets.symmetric(horizontal: gutter),
              child: Align(
                alignment: const Alignment(0, -0.1),
                child: Padding(
                  // The bottom margin keeps the card clear of the bottom
                  // waves whenever the screen has room for it.
                  padding: EdgeInsets.only(
                    top: 8 + 24 * room,
                    bottom: 16 + 64 * room,
                  ),
                  child: SizedBox(
                    width: cardWidth,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _Brand(width: cardWidth * 0.38 * (1 + 0.08 * room)),
                        SizedBox(height: 8 + 6 * room),
                        const Text(
                          'Masuk untuk melanjutkan',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: LoginStyle.subtitle,
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                            letterSpacing: 0.2,
                          ),
                        ),
                        SizedBox(height: 16 + 14 * room),
                        _CardStage(
                          width: cardWidth,
                          illustrationWidth:
                              cardWidth * 0.45 * (1 + 0.06 * room),
                        ),
                      ],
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

/// The AURA logo.
class _Brand extends StatelessWidget {
  const _Brand({required this.width});

  static const _asset = 'assets/branding/aura_logo.png';
  static const _aspect = 480 / 251;

  final double width;

  @override
  Widget build(BuildContext context) {
    final ratio = MediaQuery.devicePixelRatioOf(context);
    return Image.asset(
      _asset,
      width: width,
      height: width / _aspect,
      fit: BoxFit.contain,
      cacheWidth: (width * ratio).ceil().clamp(1, 480),
      semanticLabel: 'AURA',
    );
  }
}

/// The glass card with the illustration resting on its top edge, a soft
/// blue halo behind it and a leaf drifting by the top-right corner.
class _CardStage extends StatelessWidget {
  const _CardStage({required this.width, required this.illustrationWidth});

  static const _illustration = 'assets/images/login/login_illustration.png';

  final double width;
  final double illustrationWidth;

  @override
  Widget build(BuildContext context) {
    final illustrationHeight = illustrationWidth / _illustrationAspect;
    // Half the illustration rises above the card; half overlaps it.
    final above = illustrationHeight / 2;
    final below = illustrationHeight - above;
    final haloSize = illustrationWidth * 1.08;
    // Side padding inside the card grows with it, so the fields get most of
    // the width on small phones and keep some air on large ones.
    final inset = (width * 0.05).clamp(14.0, 20.0);
    final ratio = MediaQuery.devicePixelRatioOf(context);

    return Stack(
      clipBehavior: Clip.none,
      children: [
        // Behind the card, so the glass softens the part it covers.
        Positioned(
          top: -illustrationHeight * 0.04,
          left: (width - haloSize) / 2,
          child: _Halo(size: haloSize),
        ),
        Padding(
          padding: EdgeInsets.only(top: above),
          child: LoginGlassCard(
            padding: EdgeInsets.fromLTRB(inset, below + 14, inset, 28),
            child: const LoginForm(),
          ),
        ),
        Positioned(
          top: above - width * 0.168,
          right: width * 0.016,
          child: LoginLeaf(width: width * 0.093),
        ),
        Positioned(
          top: 0,
          left: (width - illustrationWidth) / 2,
          child: Image.asset(
            _illustration,
            width: illustrationWidth,
            height: illustrationHeight,
            fit: BoxFit.contain,
            cacheWidth: (illustrationWidth * ratio).ceil().clamp(1, 1171),
            excludeFromSemantics: true,
          ),
        ),
      ],
    );
  }
}

/// The soft pale-blue disc behind the illustration.
class _Halo extends StatelessWidget {
  const _Halo({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: const DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [Color(0xF2C3DCF6), Color(0xE6CCE3F9), Color(0x00D3E7FB)],
          stops: [0, 0.9, 1],
        ),
      ),
    ),
  );
}
