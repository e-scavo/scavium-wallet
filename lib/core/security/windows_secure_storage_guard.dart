import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'package:scavium_wallet/core/services/wallet_storage_exception.dart';

/// Preserves a Windows DPAPI ciphertext checkpoint *before* the storage plugin
/// can read (and, in older plugin versions, delete) an unreadable .dat file.
/// No keys are decrypted, exported, logged, or automatically restored.
class WindowsSecureStorageGuard {
  WindowsSecureStorageGuard._();

  static Future<void>? _initialCheck;

  static Future<void> ensureReady() {
    if (kIsWeb || !Platform.isWindows) {
      return Future<void>.value();
    }
    return _initialCheck ??= _protectInstalledStore();
  }

  static Future<void> _protectInstalledStore() async {
    try {
      final support = await getApplicationSupportDirectory();
      await snapshotBeforePluginAccess(
        source: File(
          '${support.path}${Platform.pathSeparator}flutter_secure_storage.dat',
        ),
        backupDirectory: Directory(
          '${support.path}${Platform.pathSeparator}scavium-dpapi-recovery',
        ),
      );
    } catch (_) {
      // Fail closed: never let the plugin touch a file we could not preserve.
      throw const WalletStorageUnavailableException();
    }
  }

  /// Also exposed for pure file-system tests. Never writes to [source].
  @visibleForTesting
  static Future<void> snapshotBeforePluginAccess({
    required File source,
    required Directory backupDirectory,
  }) async {
    if (!await source.exists()) {
      // If snapshots exist but the live store vanished, do not treat it as a
      // fresh installation (an older plugin may have deleted the live file).
      if (await backupDirectory.exists()) {
        await for (final entry in backupDirectory.list(followLinks: false)) {
          if (entry is File && entry.path.endsWith('.dpapi')) {
            throw const WalletStorageUnavailableException();
          }
        }
      }
      return;
    }

    final before = await source.stat();
    final encryptedBytes = await source.readAsBytes();
    final after = await source.stat();
    if (encryptedBytes.isEmpty ||
        encryptedBytes.length != before.size ||
        before.size != after.size ||
        before.modified != after.modified) {
      throw const WalletStorageUnavailableException();
    }

    await backupDirectory.create(recursive: true);
    final stamp = DateTime.now().toUtc().microsecondsSinceEpoch;
    final target = File(
      '${backupDirectory.path}${Platform.pathSeparator}pre-read-$stamp.dpapi',
    );
    if (await target.exists()) {
      throw const WalletStorageUnavailableException();
    }
    final partial = File('${target.path}.partial');
    try {
      await partial.writeAsBytes(encryptedBytes, flush: true);
      final verification = await partial.readAsBytes();
      if (!listEquals(encryptedBytes, verification)) {
        throw const WalletStorageUnavailableException();
      }
      await partial.rename(target.path);
    } catch (_) {
      // Only a temporary file created by this guard may be removed.
      try {
        if (await partial.exists()) await partial.delete();
      } catch (_) {
        // The original file is untouched even if temporary cleanup fails.
      }
      rethrow;
    }
  }
}
