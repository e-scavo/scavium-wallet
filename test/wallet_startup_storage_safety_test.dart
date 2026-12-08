import 'dart:io';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:scavium_wallet/core/constants/storage_keys.dart';
import 'package:scavium_wallet/core/security/windows_secure_storage_guard.dart';
import 'package:scavium_wallet/core/services/local_storage_service.dart';
import 'package:scavium_wallet/core/services/secure_storage_service.dart';
import 'package:scavium_wallet/core/services/wallet_storage_exception.dart';
import 'package:scavium_wallet/features/wallet/data/wallet_repository_impl.dart';
import 'package:scavium_wallet/features/wallet/domain/wallet_account.dart';

class _LocalFlags extends LocalStorageService {
  final Map<String, bool> flags = {};

  @override
  Future<bool> getBool(String key, {bool defaultValue = false}) async =>
      flags[key] ?? defaultValue;

  @override
  Future<void> setBool(String key, bool value) async {
    flags[key] = value;
  }
}

class _SecureStore extends SecureStorageService {
  final Map<String, String> values = {};
  int deleteCount = 0;
  int writeCount = 0;

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> delete(String key) async {
    deleteCount++;
    values.remove(key);
  }

  @override
  Future<void> writeAndVerify(String key, String value) async {
    writeCount++;
    values[key] = value;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('startup preserves existing wallets on unavailable storage', () {
    test('brand new installation may enter onboarding', () async {
      final storage = _SecureStore();
      final flags = _LocalFlags();
      final profile =
          await WalletRepositoryImpl(
            secureStorage: storage,
            localStorage: flags,
          ).loadWalletProfile();
      expect(profile, isNull);
      expect(storage.deleteCount, 0);
      expect(storage.writeCount, 0);
    });

    test(
      'existing wallet marker with missing DPAPI records fails closed',
      () async {
        final storage = _SecureStore();
        final flags = _LocalFlags();
        flags.flags[StorageKeys.walletCreated] = true;
        flags.flags[StorageKeys.lockEnabled] = true;
        await expectLater(
          WalletRepositoryImpl(
            secureStorage: storage,
            localStorage: flags,
          ).loadWalletProfile(),
          throwsA(isA<WalletStorageUnavailableException>()),
        );
        expect(flags.flags[StorageKeys.walletCreated], isTrue);
        expect(flags.flags[StorageKeys.lockEnabled], isTrue);
        expect(storage.deleteCount, 0);
        expect(storage.writeCount, 0);
      },
    );

    test(
      'version-2 account corruption never triggers a silent migration',
      () async {
        final storage = _SecureStore();
        final flags = _LocalFlags();
        storage.values.addAll(_validPrivateKeyWallet());
        storage.values[StorageKeys.walletAccountsJson] = '{not-valid-json';
        flags.flags[StorageKeys.walletCreated] = true;
        await expectLater(
          WalletRepositoryImpl(
            secureStorage: storage,
            localStorage: flags,
          ).loadWalletProfile(),
          throwsA(isA<WalletStorageUnavailableException>()),
        );
        expect(storage.writeCount, 0);
        expect(storage.deleteCount, 0);
      },
    );

    test(
      'healthy version-2 profile loads without unnecessary writes',
      () async {
        final storage = _SecureStore();
        final flags = _LocalFlags();
        storage.values.addAll(_validPrivateKeyWallet());
        final address = storage.values[StorageKeys.walletAddress]!;
        final account = WalletAccount(
          name: 'Owner',
          address: address,
          accountIndex: 0,
          isImportedByPrivateKey: true,
          isDefault: true,
          isActive: true,
        );
        storage.values[StorageKeys.walletAccountsJson] = jsonEncode([
          account.toJson(),
        ]);
        storage.values[StorageKeys.walletActiveAccountId] = account.id;
        storage.values[StorageKeys.walletDefaultAccountId] = account.id;
        final profile =
            await WalletRepositoryImpl(
              secureStorage: storage,
              localStorage: flags,
            ).loadWalletProfile();
        expect(profile!.activeAccount.id, account.id);
        expect(storage.writeCount, 0);
        expect(storage.deleteCount, 0);
      },
    );

    test('partial identity is not mistaken for a new installation', () async {
      final storage = _SecureStore();
      storage.values[StorageKeys.walletType] = 'mnemonic';
      final flags = _LocalFlags();
      await expectLater(
        WalletRepositoryImpl(
          secureStorage: storage,
          localStorage: flags,
        ).loadWalletProfile(),
        throwsA(isA<WalletStorageUnavailableException>()),
      );
      expect(storage.deleteCount, 0);
      expect(storage.writeCount, 0);
    });
  });

  group('Windows encrypted checkpoint (no decryption)', () {
    late Directory sandbox;
    late File live;
    late Directory snapshots;

    setUp(() async {
      sandbox = await Directory.systemTemp.createTemp('scavium-dpapi-test-');
      live = File(
        '${sandbox.path}${Platform.pathSeparator}flutter_secure_storage.dat',
      );
      snapshots = Directory('${sandbox.path}${Platform.pathSeparator}recovery');
    });

    tearDown(() async {
      if (await sandbox.exists()) await sandbox.delete(recursive: true);
    });

    test('copies ciphertext and keeps the original unmodified', () async {
      final ciphertext = List<int>.generate(127, (index) => (index * 37) % 256);
      await live.writeAsBytes(ciphertext, flush: true);
      await WindowsSecureStorageGuard.snapshotBeforePluginAccess(
        source: live,
        backupDirectory: snapshots,
      );
      final saved = snapshots.listSync().whereType<File>().toList();
      expect(saved, hasLength(1));
      expect(saved.single.path, endsWith('.dpapi'));
      expect(await saved.single.readAsBytes(), ciphertext);
      expect(await live.readAsBytes(), ciphertext);
    });

    test('new installation makes no fake encrypted backup', () async {
      await WindowsSecureStorageGuard.snapshotBeforePluginAccess(
        source: live,
        backupDirectory: snapshots,
      );
      expect(await snapshots.exists(), isFalse);
    });

    test(
      'a disappeared live store with preserved snapshots fails closed',
      () async {
        await live.writeAsBytes([1, 2, 3], flush: true);
        await WindowsSecureStorageGuard.snapshotBeforePluginAccess(
          source: live,
          backupDirectory: snapshots,
        );
        await live
            .delete(); // Simulate prior plugin deletion, not app behavior.
        await expectLater(
          WindowsSecureStorageGuard.snapshotBeforePluginAccess(
            source: live,
            backupDirectory: snapshots,
          ),
          throwsA(isA<WalletStorageUnavailableException>()),
        );
      },
    );

    test('empty existing store never gets snapshotted as healthy', () async {
      await live.create();
      await expectLater(
        WindowsSecureStorageGuard.snapshotBeforePluginAccess(
          source: live,
          backupDirectory: snapshots,
        ),
        throwsA(isA<WalletStorageUnavailableException>()),
      );
      expect(await live.exists(), isTrue);
    });
  });
}

Map<String, String> _validPrivateKeyWallet() => {
  StorageKeys.walletType: 'privateKey',
  StorageKeys.walletPrivateKey:
      '0x0000000000000000000000000000000000000000000000000000000000000001',
  StorageKeys.walletAddress: '0x7E5F4552091A69125d5DfCb7b8C2659029395Bdf',
  StorageKeys.walletAccountName: 'Owner',
  StorageKeys.walletStorageVersion: '2',
};
