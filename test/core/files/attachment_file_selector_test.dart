import 'dart:io';

import 'package:aura_mobile/core/files/attachment_file_selector.dart';
import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

// The Dart side of the Android attachment reader: what it asks the native
// picker for, and what it hands back to the forms.

const _channel = MethodChannel('id.aura.app/attachment_picker');

const _attachmentTypes = XTypeGroup(
  label: 'Lampiran',
  extensions: ['pdf', 'jpg', 'jpeg', 'png', 'webp'],
  mimeTypes: ['application/pdf', 'image/jpeg', 'image/png', 'image/webp'],
);

/// The implementation replaced, recording what is delegated to it.
class _Fallback extends FileSelectorPlatform {
  final calls = <String>[];

  @override
  Future<List<XFile>> openFiles({
    List<XTypeGroup>? acceptedTypeGroups,
    String? initialDirectory,
    String? confirmButtonText,
  }) async {
    calls.add('openFiles');
    return [XFile('/x/a.pdf')];
  }

  @override
  Future<String?> getDirectoryPathWithOptions(FileDialogOptions options) async {
    calls.add('getDirectoryPathWithOptions');
    return '/x';
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<MethodCall> calls;

  /// The native side answers every pick with [reply], or throws [error].
  void native(Object? reply, {PlatformException? error}) {
    calls = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async {
          calls.add(call);
          if (error != null) throw error;
          return reply;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_channel, null),
    );
  }

  AttachmentFileSelector selector() =>
      AttachmentFileSelector(fallback: _Fallback());

  group('openFile', () {
    test('asks for the same types as the forms, with the 5 MB limit', () async {
      native(null);

      await selector().openFile(acceptedTypeGroups: [_attachmentTypes]);

      expect(calls.single.method, 'pickFile');
      final args = calls.single.arguments as Map;
      expect(args['mimeTypes'], [
        'application/pdf',
        'image/jpeg',
        'image/png',
        'image/webp',
      ]);
      expect(args['extensions'], ['pdf', 'jpg', 'jpeg', 'png', 'webp']);
      expect(args['maxBytes'], 5 * 1024 * 1024);
      expect(attachmentMaxBytes, 5 * 1024 * 1024);
    });

    test('a cancelled pick returns null', () async {
      native(null);
      expect(
        await selector().openFile(acceptedTypeGroups: [_attachmentTypes]),
        isNull,
      );
    });

    test('a picked document comes back as its copy', () async {
      final dir = await Directory.systemTemp.createTemp('aura_pick');
      addTearDown(() => dir.delete(recursive: true));
      final copy = File(p.join(dir.path, 'surat-dokter.pdf'))
        ..writeAsBytesSync(List.filled(1234, 7));
      native({
        'path': copy.path,
        'name': 'surat-dokter.pdf',
        'size': 1234,
        'mimeType': 'application/pdf',
      });

      final file = await selector().openFile(
        acceptedTypeGroups: [_attachmentTypes],
      );

      expect(file!.path, copy.path);
      expect(file.name, 'surat-dokter.pdf');
      expect(await file.length(), 1234);
      expect(file.mimeType, 'application/pdf');
    });

    test('a document over the limit has no copy, only its size', () async {
      native({'tooLarge': true, 'name': 'video.pdf', 'size': 127926272});

      final file = await selector().openFile(
        acceptedTypeGroups: [_attachmentTypes],
      );

      expect(file!.path, isEmpty);
      // The forms' own check ("Ukuran lampiran maksimal 5 MB.") sees it.
      expect(await file.length(), greaterThan(attachmentMaxBytes));
    });

    test('a document that cannot be read throws', () async {
      native(null, error: PlatformException(code: 'read_failed'));
      await expectLater(
        selector().openFile(acceptedTypeGroups: [_attachmentTypes]),
        throwsA(isA<PlatformException>()),
      );
    });

    test('a group only for Apple types is refused before the picker opens, '
        'as by the plugin', () async {
      native(null);
      await expectLater(
        selector().openFile(
          acceptedTypeGroups: const [
            XTypeGroup(label: 'iOS', uniformTypeIdentifiers: ['public.png']),
          ],
        ),
        throwsArgumentError,
      );
      expect(calls, isEmpty);
    });

    test(
      'a group without any type allows every file, as by the plugin',
      () async {
        native(null);
        await selector().openFile(
          acceptedTypeGroups: const [XTypeGroup(label: 'Semua')],
        );
        final args = calls.single.arguments as Map;
        expect(args['mimeTypes'], isEmpty);
        expect(args['extensions'], isEmpty);
      },
    );
  });

  test(
    'every other operation is left to the replaced implementation',
    () async {
      final fallback = _Fallback();
      final selector = AttachmentFileSelector(fallback: fallback);

      expect((await selector.openFiles()).single.path, '/x/a.pdf');
      expect(
        await selector.getDirectoryPathWithOptions(const FileDialogOptions()),
        '/x',
      );
      expect(fallback.calls, ['openFiles', 'getDirectoryPathWithOptions']);
    },
  );

  group('useAttachmentFileSelector', () {
    late FileSelectorPlatform original;
    setUp(() => original = FileSelectorPlatform.instance);
    tearDown(() => FileSelectorPlatform.instance = original);

    test('takes over on Android, once, keeping the plugin as fallback', () {
      useAttachmentFileSelector(platform: TargetPlatform.android);
      final installed = FileSelectorPlatform.instance;
      expect(installed, isA<AttachmentFileSelector>());
      expect((installed as AttachmentFileSelector).fallback, same(original));

      useAttachmentFileSelector(platform: TargetPlatform.android);
      expect(FileSelectorPlatform.instance, same(installed));
    });

    test('leaves iOS on the plugin as it is', () {
      useAttachmentFileSelector(platform: TargetPlatform.iOS);
      expect(FileSelectorPlatform.instance, same(original));
    });
  });

  group('discardAttachmentCopy', () {
    late Directory cache;
    setUp(() async {
      cache = await Directory.systemTemp.createTemp('aura_cache');
    });
    tearDown(() => cache.delete(recursive: true));

    File fileAt(List<String> parts) => File(p.joinAll([cache.path, ...parts]))
      ..createSync(recursive: true)
      ..writeAsStringSync('x');

    test('deletes the copy and its folder', () async {
      final copy = fileAt([attachmentCopyFolder, 'a1b2', 'surat.pdf']);
      final other = fileAt([attachmentCopyFolder, 'c3d4', 'lain.pdf']);

      await discardAttachmentCopy(XFile(copy.path));

      expect(copy.parent.existsSync(), isFalse);
      expect(other.existsSync(), isTrue);
    });

    test('never deletes a file it did not make', () async {
      final elsewhere = fileAt(['Download', 'surat.pdf']);
      final pluginCopy = fileAt(['5f0c', 'surat.pdf']);

      await discardAttachmentCopy(XFile(elsewhere.path));
      await discardAttachmentCopy(XFile(pluginCopy.path));

      expect(elsewhere.existsSync(), isTrue);
      expect(pluginCopy.existsSync(), isTrue);
    });

    test('accepts nothing, a too-large pick and a missing copy', () async {
      await discardAttachmentCopy(null);
      await discardAttachmentCopy(
        XFile.fromData(Uint8List(0), path: '', length: 9),
      );
      await discardAttachmentCopy(
        XFile(p.join(cache.path, attachmentCopyFolder, 'gone', 'x.pdf')),
      );
    });
  });
}
