import 'dart:io';

import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The largest attachment the app accepts (izin/sakit and Izin Datang
/// Terlambat), as the backend's `max:5120` rule.
const attachmentMaxBytes = 5 * 1024 * 1024;

/// Shown when a picked attachment cannot be read (a cloud document that cannot
/// be downloaded, revoked access, a full disk).
const attachmentUnreadableMessage =
    'Lampiran tidak dapat dibaca. Coba lagi atau pilih file lain.';

/// The folder, in the app cache, of the copies [AttachmentFileSelector] makes
/// (kept in step with `AttachmentPickerPlugin.CACHE_DIR` on Android).
const attachmentCopyFolder = 'aura_attachments';

/// The `file_selector` implementation the app uses on Android to pick an
/// attachment.
///
/// `file_selector_android` reads the whole picked file into memory and sends
/// it over the platform channel before the app can look at its size, so a
/// large file ends the app with an OutOfMemoryError (flutter/flutter#141002).
/// This replaces only that reading: the native side
/// (`AttachmentPickerPlugin`) opens the same system document picker with the
/// same type filter, then copies the document into the app cache in small
/// buffers, off the main thread, stopping as soon as it is known to exceed
/// [maxBytes].
///
/// The callers keep their own size check: a document that is too large comes
/// back as an [XFile] without a path whose [XFile.length] is above
/// [maxBytes] (at least the bytes read when its provider did not report a
/// size), so the "Ukuran lampiran maksimal 5 MB." message stays where it is.
/// A document that cannot be read throws a [PlatformException]; a cancelled
/// pick returns `null`. Everything else is left to [fallback].
class AttachmentFileSelector extends FileSelectorPlatform {
  AttachmentFileSelector({
    required this.fallback,
    this.maxBytes = attachmentMaxBytes,
    @visibleForTesting MethodChannel? channel,
  }) : _channel = channel ?? const MethodChannel(_channelName);

  static const _channelName = 'id.aura.app/attachment_picker';

  /// The platform implementation replaced, for the other operations.
  final FileSelectorPlatform fallback;

  /// The size above which a picked document is refused without being copied.
  final int maxBytes;

  final MethodChannel _channel;

  @override
  Future<XFile?> openFile({
    List<XTypeGroup>? acceptedTypeGroups,
    String? initialDirectory,
    String? confirmButtonText,
  }) async {
    final (:mimeTypes, :extensions) = _fileTypes(acceptedTypeGroups);
    final reply = await _channel.invokeMapMethod<String, Object?>('pickFile', {
      'mimeTypes': mimeTypes,
      'extensions': extensions,
      'maxBytes': maxBytes,
    });
    if (reply == null) return null;

    final size = (reply['size']! as num).toInt();
    if (reply['tooLarge'] == true) {
      // No copy exists; only the size is known.
      return XFile.fromData(Uint8List(0), path: '', length: size);
    }
    return XFile(
      reply['path']! as String,
      mimeType: reply['mimeType'] as String?,
    );
  }

  @override
  Future<List<XFile>> openFiles({
    List<XTypeGroup>? acceptedTypeGroups,
    String? initialDirectory,
    String? confirmButtonText,
  }) => fallback.openFiles(
    acceptedTypeGroups: acceptedTypeGroups,
    initialDirectory: initialDirectory,
    confirmButtonText: confirmButtonText,
  );

  @override
  // ignore: deprecated_member_use
  Future<String?> getDirectoryPath({
    String? initialDirectory,
    String? confirmButtonText,
  }) =>
      // ignore: deprecated_member_use
      fallback.getDirectoryPath(
        initialDirectory: initialDirectory,
        confirmButtonText: confirmButtonText,
      );

  @override
  Future<String?> getDirectoryPathWithOptions(FileDialogOptions options) =>
      fallback.getDirectoryPathWithOptions(options);

  /// The MIME types and extensions of [typeGroups], gathered as
  /// `file_selector_android` gathers them for its filter.
  static ({List<String> mimeTypes, List<String> extensions}) _fileTypes(
    List<XTypeGroup>? typeGroups,
  ) {
    final mimeTypes = <String>{};
    final extensions = <String>{};
    for (final group in typeGroups ?? const <XTypeGroup>[]) {
      if (!group.allowsAny &&
          group.mimeTypes == null &&
          group.extensions == null) {
        throw ArgumentError(
          'Provided type group $group does not allow all files, but does not '
          'set any of the Android supported filter categories. At least one '
          'of "extensions" or "mimeTypes" must be non-empty for Android.',
        );
      }
      mimeTypes.addAll(group.mimeTypes ?? const []);
      extensions.addAll(group.extensions ?? const []);
    }
    return (mimeTypes: mimeTypes.toList(), extensions: extensions.toList());
  }
}

/// Makes [AttachmentFileSelector] the `file_selector` implementation on
/// Android. Elsewhere (iOS) the plugin's own implementation stays.
void useAttachmentFileSelector({TargetPlatform? platform}) {
  if (kIsWeb || (platform ?? defaultTargetPlatform) != TargetPlatform.android) {
    return;
  }
  final current = FileSelectorPlatform.instance;
  if (current is AttachmentFileSelector) return;
  FileSelectorPlatform.instance = AttachmentFileSelector(fallback: current);
}

/// Deletes the cache copy [file] was picked as, once it is no longer needed
/// (removed, replaced, or sent). Only a copy made by [AttachmentFileSelector]
/// is ever deleted: any other path is left alone. Never throws.
Future<void> discardAttachmentCopy(XFile? file) async {
  final path = file?.path;
  if (path == null || path.isEmpty) return;
  try {
    final folder = File(path).parent;
    if (folder.parent.uri.pathSegments
            .where((segment) => segment.isNotEmpty)
            .lastOrNull !=
        attachmentCopyFolder) {
      return;
    }
    if (await folder.exists()) await folder.delete(recursive: true);
  } on Object {
    // Best effort: a copy left behind is removed by the next pick within
    // a week, or by Android when it clears the cache.
  }
}
