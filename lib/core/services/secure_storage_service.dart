import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:scavium_wallet/core/security/windows_secure_storage_guard.dart';
import 'package:scavium_wallet/core/services/wallet_storage_exception.dart';

class SecureStorageService {
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  // All service instances share a single queue. The Windows plugin version
  // locked by this project otherwise allows read-modify-write interleaving.
  static Future<void> _lastOperation = Future<void>.value();
  static bool _unavailable = false;

  static Future<T> _serialized<T>(Future<T> Function() action) {
    final operation = _lastOperation.then((_) async {
      if (_unavailable) throw const WalletStorageUnavailableException();
      try {
        await WindowsSecureStorageGuard.ensureReady();
        return await action();
      } catch (_) {
        // A failed DPAPI read may already have deleted the plugin's backing
        // file. Never permit another operation to recreate it in this run.
        _unavailable = true;
        throw const WalletStorageUnavailableException();
      }
    });
    _lastOperation = operation.then<void>((_) {}, onError: (Object _) {});
    return operation;
  }

  Future<void> write(String key, String value) =>
      _serialized(() => _storage.write(key: key, value: value));

  Future<void> writeAndVerify(String key, String value) =>
      _serialized(() async {
        await _storage.write(key: key, value: value);
        final persisted = await _storage.read(key: key);
        if (persisted != value) throw const WalletStorageUnavailableException();
      });

  Future<String?> read(String key) =>
      _serialized(() => _storage.read(key: key));

  Future<void> delete(String key) =>
      _serialized(() => _storage.delete(key: key));

  Future<void> deleteAll() => _serialized(_storage.deleteAll);
}
