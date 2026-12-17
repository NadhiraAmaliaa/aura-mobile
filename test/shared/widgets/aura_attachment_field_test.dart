import 'package:aura_mobile/shared/widgets/aura_attachment_field.dart';
import 'package:aura_mobile/shared/widgets/aura_form.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _pump(
  WidgetTester tester, {
  String? fileName,
  int fileSize = 0,
  String? errorText,
  bool isRequired = false,
  bool enabled = true,
  String? title,
  VoidCallback? onPick,
  VoidCallback? onRemove,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AuraForm.theme,
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: title == null
              ? AuraAttachmentField(
                  fileName: fileName,
                  fileSize: fileSize,
                  errorText: errorText,
                  isRequired: isRequired,
                  enabled: enabled,
                  onPick: onPick ?? () {},
                  onRemove: onRemove ?? () {},
                )
              : AuraAttachmentField(
                  title: title,
                  fileName: fileName,
                  fileSize: fileSize,
                  errorText: errorText,
                  isRequired: isRequired,
                  enabled: enabled,
                  onPick: onPick ?? () {},
                  onRemove: onRemove ?? () {},
                ),
        ),
      ),
    ),
  );
}

void main() {
  test('sizes read as B, KB or MB', () {
    expect(formatAttachmentSize(512), '512 B');
    expect(formatAttachmentSize(2048), '2 KB');
    expect(formatAttachmentSize(1258291), '1.2 MB');
    expect(formatAttachmentSize(5 * 1024 * 1024), '5.0 MB');
  });

  testWidgets('keeps the leave form title by default; a required one is '
      'starred', (tester) async {
    await _pump(tester, isRequired: true);
    expect(find.text('Lampiran Bukti *'), findsOneWidget);
    expect(
      find.text('PDF atau gambar (jpg, jpeg, png, webp), maksimal 5 MB.'),
      findsOneWidget,
    );
    expect(find.text('Pilih Berkas'), findsOneWidget);
  });

  testWidgets('takes its own title; an optional one has no star', (
    tester,
  ) async {
    await _pump(tester, title: 'Bukti Pendukung');
    expect(find.text('Bukti Pendukung'), findsOneWidget);
    expect(find.text('Bukti Pendukung *'), findsNothing);
    expect(find.text('Lampiran Bukti'), findsNothing);
  });

  testWidgets('picks, shows the selected file and removes it', (tester) async {
    var picks = 0;
    var removes = 0;
    await _pump(tester, onPick: () => picks++);
    await tester.tap(find.text('Pilih Berkas'));
    expect(picks, 1);

    await _pump(
      tester,
      fileName: 'foto-ban-bocor.jpg',
      fileSize: 1258291,
      onRemove: () => removes++,
    );
    expect(find.text('foto-ban-bocor.jpg'), findsOneWidget);
    expect(find.text('1.2 MB'), findsOneWidget);
    expect(find.text('Pilih Berkas'), findsNothing);
    await tester.tap(find.byTooltip('Hapus lampiran'));
    expect(removes, 1);
  });

  testWidgets('disabled while the form is busy; shows its error', (
    tester,
  ) async {
    await _pump(
      tester,
      enabled: false,
      errorText: 'Ukuran lampiran maksimal 5 MB.',
    );
    final pick = tester.widget<ButtonStyleButton>(
      find.ancestor(
        of: find.text('Pilih Berkas'),
        matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
      ),
    );
    expect(pick.onPressed, isNull);
    expect(find.text('Ukuran lampiran maksimal 5 MB.'), findsOneWidget);

    await _pump(tester, enabled: false, fileName: 'a.pdf', fileSize: 10);
    final remove = tester.widget<IconButton>(find.byType(IconButton));
    expect(remove.onPressed, isNull);
  });
}
