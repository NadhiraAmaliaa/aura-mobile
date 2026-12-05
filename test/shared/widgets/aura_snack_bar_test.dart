import 'package:aura_mobile/shared/widgets/aura_snack_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

const _short = 'Check In berhasil.';
const _long =
    'Terlalu banyak percobaan login yang gagal. Silakan coba lagi dalam 5 '
    'menit. Jika lupa password, silakan hubungi Admin.';
const _multiline =
    'Lokasi presensi belum tersedia\n'
    'Silakan hubungi administrator untuk mengonfigurasi lokasi presensi';

/// Today's phone widths, each at a typical height.
const _phones = [
  Size(320, 640),
  Size(360, 780),
  Size(393, 873),
  Size(430, 932),
];

/// The gesture bar's inset at the bottom of the screen.
const _bottomInset = 20.0;

/// Pumps a page whose `show` button shows each of [bars] in turn, without
/// hiding the one before, on a phone of [size].
Future<void> _pump(
  WidgetTester tester,
  List<SnackBar> bars, {
  Size size = const Size(393, 873),
  double textScale = 1,
  ThemeMode themeMode = ThemeMode.light,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.view.padding = const FakeViewPadding(bottom: _bottomInset);
  tester.view.viewPadding = tester.view.padding;
  addTearDown(tester.view.reset);
  var next = 0;
  await tester.pumpWidget(
    MaterialApp(
      // A fresh app each time, so no snackbar is left from a previous pump.
      key: UniqueKey(),
      themeMode: themeMode,
      theme: ThemeData(),
      darkTheme: ThemeData(brightness: Brightness.dark),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: TextButton(
              onPressed: () =>
                  ScaffoldMessenger.of(context).showSnackBar(bars[next++]),
              child: const Text('show'),
            ),
          ),
        ),
      ),
    ),
  );
}

Future<void> _show(WidgetTester tester) async {
  await tester.tap(find.text('show'));
  await tester.pumpAndSettle();
}

Finder get _card => find.descendant(
  of: find.byType(SnackBar),
  matching: find.byWidgetPredicate(
    (widget) =>
        widget is DecoratedBox &&
        widget.decoration is BoxDecoration &&
        (widget.decoration as BoxDecoration).border != null,
  ),
);

BoxDecoration _decoration(WidgetTester tester) =>
    tester.widget<DecoratedBox>(_card).decoration as BoxDecoration;

Icon _icon(WidgetTester tester) => tester.widget<Icon>(
  find.descendant(of: find.byType(SnackBar), matching: find.byType(Icon)),
);

Color? _ink(WidgetTester tester, String text) =>
    tester.renderObject<RenderParagraph>(find.text(text)).text.style?.color;

void main() {
  testWidgets('is a plain fixed SnackBar with its own default duration', (
    tester,
  ) async {
    const plain = SnackBar(content: SizedBox());
    final bar = auraSnackBar(_short, tone: AuraSnackTone.success);

    // Exactly a SnackBar, so finders and ScaffoldMessenger treat it as one.
    expect(bar.runtimeType, SnackBar);
    expect(bar.behavior, SnackBarBehavior.fixed);
    expect(bar.duration, plain.duration);
    expect(bar.dismissDirection, plain.dismissDirection);
    expect(bar.action, isNull);
    expect(bar.onVisible, isNull);
    expect(
      auraSnackBar(
        'Menyiapkan PDF…',
        tone: AuraSnackTone.pending,
        duration: const Duration(minutes: 2),
      ).duration,
      const Duration(minutes: 2),
    );
  });

  testWidgets('draws each tone in its colours and icon', (tester) async {
    const looks = {
      AuraSnackTone.success: (
        background: Color(0xFFE3F4DC),
        ink: Color(0xFF2E7D1E),
        text: Color(0xFF1F5A26),
        icon: Icons.check_circle_outline_rounded,
      ),
      AuraSnackTone.error: (
        background: Color(0xFFFDE3E3),
        ink: Color(0xFFC62F3B),
        text: Color(0xFF8E1F28),
        icon: Icons.error_outline_rounded,
      ),
      AuraSnackTone.warning: (
        background: Color(0xFFFFF1D6),
        ink: Color(0xFFB06A0C),
        text: Color(0xFF6E4405),
        icon: Icons.warning_amber_rounded,
      ),
      AuraSnackTone.pending: (
        background: Color(0xFFFFF1D6),
        ink: Color(0xFFB06A0C),
        text: Color(0xFF6E4405),
        icon: Icons.schedule_rounded,
      ),
      AuraSnackTone.info: (
        background: Color(0xFFE3EEFF),
        ink: Color(0xFF3D72C9),
        text: Color(0xFF0B2559),
        icon: Icons.info_outline_rounded,
      ),
    };
    for (final themeMode in [ThemeMode.light, ThemeMode.dark]) {
      for (final MapEntry(key: tone, value: look) in looks.entries) {
        await _pump(tester, [
          auraSnackBar(_short, tone: tone),
        ], themeMode: themeMode);
        await _show(tester);
        final where = '$tone, $themeMode';

        // The bar itself is see-through: only the card is drawn.
        expect(
          tester.widget<SnackBar>(find.byType(SnackBar)).backgroundColor,
          Colors.transparent,
          reason: where,
        );
        final decoration = _decoration(tester);
        expect(decoration.color, look.background, reason: where);
        expect(
          decoration.borderRadius,
          const BorderRadius.all(Radius.circular(14)),
          reason: where,
        );
        expect(_icon(tester).icon, look.icon, reason: where);
        expect(_icon(tester).color, look.ink, reason: where);
        expect(_ink(tester, _short), look.text, reason: where);
      }
    }
  });

  testWidgets('sits at the bottom above the safe area, 16dp from the sides', (
    tester,
  ) async {
    const size = Size(393, 873);
    await _pump(tester, [auraSnackBar(_short, tone: AuraSnackTone.success)]);
    await _show(tester);

    // The fixed bar still reaches the bottom edge, under the gesture bar.
    expect(tester.getRect(find.byType(SnackBar)).bottom, size.height);
    final card = tester.getRect(_card);
    expect(card.left, 16);
    expect(card.right, size.width - 16);
    expect(card.bottom, size.height - _bottomInset - 8);
  });

  testWidgets('leaves after 4 seconds, or after the given duration', (
    tester,
  ) async {
    await _pump(tester, [
      auraSnackBar(_short, tone: AuraSnackTone.success),
      auraSnackBar(
        'Menyiapkan PDF…',
        tone: AuraSnackTone.pending,
        duration: const Duration(minutes: 2),
      ),
    ]);

    await _show(tester);
    await tester.pump(const Duration(milliseconds: 3900));
    expect(find.text(_short), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
    expect(find.text(_short), findsNothing);

    await _show(tester);
    await tester.pump(const Duration(seconds: 119));
    expect(find.text('Menyiapkan PDF…'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('Menyiapkan PDF…'), findsNothing);
  });

  testWidgets('is swiped away downwards', (tester) async {
    await _pump(tester, [auraSnackBar(_short, tone: AuraSnackTone.success)]);
    await _show(tester);

    await tester.fling(find.text(_short), const Offset(0, 300), 1000);
    await tester.pumpAndSettle();
    expect(find.text(_short), findsNothing);
  });

  testWidgets('queues behind the current one when shown without hiding it', (
    tester,
  ) async {
    await _pump(tester, [
      auraSnackBar(_short, tone: AuraSnackTone.success),
      auraSnackBar(_long, tone: AuraSnackTone.error),
    ]);
    await _show(tester);
    await _show(tester);

    expect(find.text(_short), findsOneWidget);
    expect(find.text(_long), findsNothing);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.text(_short), findsNothing);
    expect(find.text(_long), findsOneWidget);
  });

  testWidgets('fits every phone and text size, its icon growing with text', (
    tester,
  ) async {
    for (final size in _phones) {
      for (final scale in [1.0, 1.3, 2.0]) {
        for (final message in [_short, _long, _multiline]) {
          await _pump(
            tester,
            [auraSnackBar(message, tone: AuraSnackTone.error)],
            size: size,
            textScale: scale,
          );
          await _show(tester);
          final where = '${message.length} chars at ${size.width}dp, ${scale}x';
          expect(tester.takeException(), isNull, reason: where);

          final card = tester.getRect(_card);
          expect(card.left, 16, reason: where);
          expect(card.right, size.width - 16, reason: where);
          // On screen; with the test font (every glyph 1em wide) the longest
          // message at 2x on a small phone fills it, as a plain one would.
          expect(card.top, greaterThanOrEqualTo(0), reason: where);

          // 20dp at normal size, growing with the text up to 30dp, and on
          // the centre line of the message's first line.
          final iconSize = (20 * scale).clamp(20, 30);
          expect(_icon(tester).size, iconSize, reason: where);
          final icon = tester.getRect(
            find.descendant(
              of: find.byType(SnackBar),
              matching: find.byType(Icon),
            ),
          );
          final firstLineCentre =
              tester.getRect(find.text(message)).top + 14 * scale * 1.4 / 2;
          expect(
            icon.center.dy,
            moreOrLessEquals(firstLineCentre, epsilon: 0.5),
            reason: where,
          );

          ScaffoldMessenger.of(
            tester.element(find.text('show')),
          ).removeCurrentSnackBar();
          await tester.pump();
        }
      }
    }
  });
}
