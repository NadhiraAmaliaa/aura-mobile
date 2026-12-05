import 'package:aura_mobile/shared/widgets/aura_dialog.dart';
import 'package:aura_mobile/shared/widgets/aura_form.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

const _title = 'Tanggal & waktu tidak otomatis';
const _message =
    'Aktifkan Tanggal & Waktu Otomatis serta Zona Waktu Otomatis untuk '
    'melakukan presensi.';
const _longMessage =
    'Lokasi palsu terdeteksi. Presensi tidak dapat dilakukan karena lokasi '
    'Anda tidak dapat diverifikasi.\n\nJika Anda menggunakan aplikasi Fake GPS '
    'atau Mock Location, nonaktifkan terlebih dahulu, lalu coba lagi.';

/// Today's phone widths, each at a typical height.
const _phones = [
  Size(320, 640),
  Size(360, 780),
  Size(393, 873),
  Size(430, 932),
];

AuraAlertDialog _dialog({
  AuraDialogTone tone = AuraDialogTone.warning,
  String title = _title,
  String message = _message,
  List<AuraDialogAction>? actions,
}) => AuraAlertDialog(
  tone: tone,
  icon: Icons.update_disabled_outlined,
  title: title,
  message: message,
  actions:
      actions ??
      [
        AuraDialogAction(
          label: 'OK',
          style: AuraDialogActionStyle.secondary,
          onPressed: () {},
        ),
        AuraDialogAction(label: 'Buka Pengaturan', onPressed: () {}),
      ],
);

Future<void> _pump(
  WidgetTester tester,
  Widget dialog, {
  Size size = const Size(768, 1024),
  double textScale = 1,
  ThemeMode themeMode = ThemeMode.light,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      themeMode: themeMode,
      theme: ThemeData(),
      darkTheme: ThemeData(brightness: Brightness.dark),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: dialog,
    ),
  );
}

Finder get _surface => find
    .descendant(of: find.byType(AlertDialog), matching: find.byType(Material))
    .first;

void main() {
  // The default test font draws every glyph 1em wide, so the side-by-side
  // layouts are asserted at a tablet width; phone widths are checked for
  // overflow and stacking.

  testWidgets('keeps an AlertDialog with its buttons in the given order', (
    tester,
  ) async {
    final taps = <String>[];
    await _pump(
      tester,
      _dialog(
        actions: [
          AuraDialogAction(
            label: 'OK',
            style: AuraDialogActionStyle.secondary,
            onPressed: () => taps.add('OK'),
          ),
          AuraDialogAction(
            label: 'Buka Pengaturan',
            onPressed: () => taps.add('Buka Pengaturan'),
          ),
        ],
      ),
    );

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text(_title), findsOneWidget);
    expect(find.text(_message), findsOneWidget);
    final ok = find.widgetWithText(TextButton, 'OK');
    final settings = find.widgetWithText(TextButton, 'Buka Pengaturan');
    expect(ok, findsOneWidget);
    expect(settings, findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);

    // Side by side, in order, the main action the wider one.
    final okRect = tester.getRect(ok);
    final settingsRect = tester.getRect(settings);
    expect(okRect.top, settingsRect.top);
    expect(okRect.right, lessThan(settingsRect.left));
    expect(okRect.width, lessThan(settingsRect.width));

    await tester.tap(ok);
    await tester.tap(settings);
    expect(taps, ['OK', 'Buka Pengaturan']);
  });

  testWidgets('a destructive action is a FilledButton', (tester) async {
    var confirmed = false;
    await _pump(
      tester,
      _dialog(
        tone: AuraDialogTone.confirmation,
        title: 'Keluar',
        message: 'Apakah Anda yakin ingin keluar dari akun?',
        actions: [
          AuraDialogAction(
            label: 'Batal',
            style: AuraDialogActionStyle.secondary,
            onPressed: () {},
          ),
          AuraDialogAction(
            label: 'Keluar',
            style: AuraDialogActionStyle.destructive,
            onPressed: () => confirmed = true,
          ),
        ],
      ),
    );

    expect(find.widgetWithText(TextButton, 'Batal'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Keluar'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Keluar'));
    expect(confirmed, isTrue);
  });

  testWidgets('stacks the buttons in order, full width, when they do not fit', (
    tester,
  ) async {
    await _pump(tester, _dialog(), size: const Size(320, 640), textScale: 2);

    final ok = tester.getRect(find.widgetWithText(TextButton, 'OK'));
    final settings = tester.getRect(
      find.widgetWithText(TextButton, 'Buka Pengaturan'),
    );
    expect(ok.bottom, lessThan(settings.top));
    expect(ok.left, settings.left);
    expect(ok.width, settings.width);
  });

  testWidgets('fits every phone width and text size without overflow', (
    tester,
  ) async {
    final dialogs = {
      'two buttons': _dialog(),
      'long message': _dialog(
        tone: AuraDialogTone.security,
        title: 'Lokasi tidak dapat diverifikasi',
        message: _longMessage,
        actions: [AuraDialogAction(label: 'Mengerti', onPressed: () {})],
      ),
      'short confirmation': _dialog(
        tone: AuraDialogTone.confirmation,
        title: 'Keluar',
        message: 'Apakah Anda yakin ingin keluar dari akun?',
        actions: [
          AuraDialogAction(
            label: 'Batal',
            style: AuraDialogActionStyle.secondary,
            onPressed: () {},
          ),
          AuraDialogAction(
            label: 'Keluar',
            style: AuraDialogActionStyle.destructive,
            onPressed: () {},
          ),
        ],
      ),
    };
    for (final size in _phones) {
      for (final scale in [1.0, 1.3, 2.0]) {
        for (final MapEntry(key: name, value: dialog) in dialogs.entries) {
          await _pump(tester, dialog, size: size, textScale: scale);
          final where = '$name at ${size.width}dp, ${scale}x';
          expect(tester.takeException(), isNull, reason: where);
          final screen = Offset.zero & size;
          final surface = tester.getRect(_surface);
          expect(screen.contains(surface.topLeft), isTrue, reason: where);
          expect(
            screen.contains(surface.bottomRight - const Offset(1, 1)),
            isTrue,
            reason: where,
          );
        }
      }
    }
  });

  testWidgets('scrolls the text and keeps the buttons in view when too tall', (
    tester,
  ) async {
    await _pump(
      tester,
      _dialog(
        tone: AuraDialogTone.security,
        title: 'Lokasi tidak dapat diverifikasi',
        message: '$_longMessage\n\n$_longMessage',
        actions: [AuraDialogAction(label: 'Mengerti', onPressed: () {})],
      ),
      size: const Size(320, 640),
      textScale: 2,
    );

    final scrollable = tester.state<ScrollableState>(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(Scrollable),
      ),
    );
    expect(scrollable.position.maxScrollExtent, greaterThan(0));
    final button = tester.getRect(find.widgetWithText(TextButton, 'Mengerti'));
    expect(button.bottom, lessThanOrEqualTo(640));
  });

  testWidgets('keeps its light AURA colours in dark mode', (tester) async {
    await _pump(tester, _dialog(), themeMode: ThemeMode.dark);

    expect(tester.widget<Material>(_surface).color, Colors.white);
    Color? ink(String text) =>
        tester.renderObject<RenderParagraph>(find.text(text)).text.style?.color;
    expect(ink(_title), AuraForm.heading);
    expect(ink(_message), AuraForm.bodyMuted);
  });

  testWidgets('colours the icon by tone', (tester) async {
    const expected = {
      AuraDialogTone.warning: Color(0xFFD48A0C),
      AuraDialogTone.security: Color(0xFFC62F3B),
      AuraDialogTone.error: AuraForm.navy,
      AuraDialogTone.confirmation: AuraForm.navy,
    };
    for (final MapEntry(key: tone, value: colour) in expected.entries) {
      await _pump(tester, _dialog(tone: tone));
      final icon = tester.widget<Icon>(
        find.byIcon(Icons.update_disabled_outlined),
      );
      expect(icon.color, colour, reason: '$tone');
    }
  });
}
