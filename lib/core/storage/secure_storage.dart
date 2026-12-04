import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Thin, typed wrapper over [FlutterSecureStorage].
///
/// Keeps the rest of the app decoupled from the plugin and gives us one place
/// to configure platform options. See the architecture doc §11.
///
/// Changes (write, delete, clear) run one at a time, in the order they were
/// requested, so [deleteIfEquals] can compare and delete as one step: no other
/// change through this service lands between its read and its delete.
class SecureStorageService {
  SecureStorageService([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  /// The last change requested; the next one starts after it.
  Future<void> _lastChange = Future<void>.value();

  Future<String?> read(String key) => _storage.read(key: key);

  Future<void> write(String key, String value) =>
      _change(() => _storage.write(key: key, value: value));

  Future<void> delete(String key) => _change(() => _storage.delete(key: key));

  /// Deletes [key] only while it still holds [expected]. Returns whether it
  /// did: a value written since (a newer session's token, say) is kept.
  Future<bool> deleteIfEquals(String key, String expected) => _change(() async {
    if (await _storage.read(key: key) != expected) return false;
    await _storage.delete(key: key);
    return true;
  });

  /// Wipes all secure values (used on logout).
  Future<void> clear() => _change(_storage.deleteAll);

  /// Runs [change] after every change requested before it. A failed change
  /// fails only its own caller; the ones after it still run.
  Future<T> _change<T>(Future<T> Function() change) {
    final result = _lastChange.then((_) => change());
    _lastChange = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }
}
