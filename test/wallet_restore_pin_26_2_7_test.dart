import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scavium_wallet/features/lock/presentation/lock_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scavium_wallet/core/constants/storage_keys.dart';
import 'package:scavium_wallet/core/services/backup_crypto_service.dart';
import 'package:scavium_wallet/core/services/backup_file_service.dart';
import 'package:scavium_wallet/core/services/local_storage_service.dart';
import 'package:scavium_wallet/core/services/secure_storage_service.dart';
import 'package:scavium_wallet/features/wallet/application/wallet_backup_controller.dart';
import 'package:scavium_wallet/features/wallet/data/wallet_repository_impl.dart';
import 'package:scavium_wallet/features/wallet/domain/wallet_backup_payload.dart';
import 'package:web3dart/web3dart.dart';

class MemorySecure extends SecureStorageService {
  final values = <String, String>{};
  final writes = <String>[];
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> writeAndVerify(String key, String value) async {
    writes.add(key);
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async => values.remove(key);
}

class MemoryLocal extends LocalStorageService {
  final values = <String, bool>{};
  @override
  Future<bool> getBool(String key, {bool defaultValue = false}) async =>
      values[key] ?? defaultValue;
  @override
  Future<void> setBool(String key, bool value) async {
    values[key] = value;
  }
}

const fixturePassword = 'offline-fixture-password';
String key(int scalar) => scalar.toRadixString(16).padLeft(64, '0');

WalletBackupPayload fixture(int scalar) => WalletBackupPayload.v1(
  wallet: WalletBackupWallet(
    type: 'privateKey',
    mnemonic: null,
    privateKey: key(scalar),
    address: EthPrivateKey.fromHex(key(scalar)).address.hexEip55,
    accountName: 'Fixture',
  ),
  createdAt: DateTime.utc(2026, 12, 18),
);

WalletBackupController controller(WalletRepositoryImpl repo) =>
    WalletBackupController(
      walletRepository: repo,
      backupCryptoService: BackupCryptoService(),
      backupFileService: BackupFileService(),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late MemorySecure storage;
  late MemoryLocal flags;
  late WalletRepositoryImpl repo;
  setUp(() {
    storage = MemorySecure();
    flags = MemoryLocal();
    repo = WalletRepositoryImpl(secureStorage: storage, localStorage: flags);
  });
  test(
    'fresh restore authenticates backup then persists verified local PIN',
    () async {
      final source = WalletRepositoryImpl(
        secureStorage: MemorySecure(),
        localStorage: MemoryLocal(),
      );
      await source.importWalletFromPrivateKey(
        privateKey: key(1),
        accountName: 'Fixture',
      );
      await source.savePin('9876');
      await source.addPrivateKeyAccount(
        privateKey: key(2),
        accountName: 'Second',
      );
      final raw = await controller(
        source,
      ).exportEncryptedBackup(password: fixturePassword);
      final target = controller(repo);
      await expectLater(
        target.restoreEncryptedBackup(
          rawBackup: raw,
          password: fixturePassword,
          pin: '1234',
          confirmPin: '1235',
        ),
        throwsA(isA<FormatException>()),
      );
      expect(storage.writes, isEmpty);
      await expectLater(
        target.restoreEncryptedBackup(
          rawBackup: raw,
          password: 'wrong-password',
          pin: '1234',
          confirmPin: '1234',
        ),
        throwsA(anything),
      );
      expect(storage.writes, isEmpty);
      await target.restoreEncryptedBackup(
        rawBackup: raw,
        password: fixturePassword,
        pin: '1234',
        confirmPin: '1234',
      );
      expect(await repo.validatePin('1234'), isTrue);
      expect(await repo.validatePin('9876'), isFalse);
      expect(await repo.canRecoverMissingPin(), isFalse);
      expect((await repo.loadWalletProfile())!.accounts.length, 2);
      expect(
        (await repo.credentialsForActiveAccount()).address,
        (await source.credentialsForActiveAccount()).address,
      );
    },
  );
  test(
    'legacy restored wallet recovers missing PIN without changing wallet keys',
    () async {
      await repo.restoreWalletBackup(fixture(1));
      expect(await repo.canRecoverMissingPin(), isTrue);
      expect(await repo.validatePin('1234'), isFalse);
      final before = Map<String, String>.from(storage.values);
      await expectLater(
        repo.restoreBackupWithLocalPin(
          fixture(2),
          pin: '1234',
          recoverMissingPin: true,
        ),
        throwsA(anything),
      );
      expect(storage.values, before);
      final raw = await controller(
        repo,
      ).exportEncryptedBackup(password: fixturePassword);
      storage.writes.clear();
      await expectLater(
        controller(repo).restoreEncryptedBackup(
          rawBackup: raw,
          password: 'incorrect-password',
          pin: '1234',
          confirmPin: '1234',
          recoverMissingPin: true,
        ),
        throwsA(anything),
      );
      expect(storage.writes, isEmpty);
      await controller(repo).restoreEncryptedBackup(
        rawBackup: raw,
        password: fixturePassword,
        pin: '1234',
        confirmPin: '1234',
        recoverMissingPin: true,
      );
      expect(storage.writes, [StorageKeys.appPin]);
      expect(await repo.validatePin('1234'), isTrue);
      expect(await repo.canRecoverMissingPin(), isFalse);
      storage.writes.clear();
      await expectLater(
        repo.restoreBackupWithLocalPin(
          fixture(1),
          pin: '5678',
          recoverMissingPin: true,
        ),
        throwsA(anything),
      );
      expect(storage.writes, isEmpty);
      expect(await repo.validatePin('1234'), isTrue);
    },
  );
  test(
    'configured lock marker with missing PIN denies recovery; fresh restore rejects existing wallet',
    () async {
      await repo.restoreWalletBackup(fixture(1));
      final before = Map<String, String>.from(storage.values);
      await expectLater(
        repo.restoreBackupWithLocalPin(
          fixture(2),
          pin: '1234',
          recoverMissingPin: false,
        ),
        throwsA(anything),
      );
      flags.values[StorageKeys.lockEnabled] = true;
      expect(await repo.canRecoverMissingPin(), isFalse);
      await expectLater(
        repo.restoreBackupWithLocalPin(
          fixture(1),
          pin: '1234',
          recoverMissingPin: true,
        ),
        throwsA(anything),
      );
      expect(storage.values, before);
    },
  );
  test(
    'authenticated payload with mismatched address rejected before write',
    () async {
      final wrong = WalletBackupPayload.v1(
        wallet: WalletBackupWallet(
          type: 'privateKey',
          mnemonic: null,
          privateKey: key(1),
          address: fixture(2).wallet.address,
          accountName: 'Fixture',
        ),
        createdAt: DateTime.utc(2026),
      );
      await expectLater(
        repo.restoreBackupWithLocalPin(
          wrong,
          pin: '1234',
          recoverMissingPin: false,
        ),
        throwsA(anything),
      );
      expect(storage.writes, isEmpty);
    },
  );
  testWidgets(
    'missing PIN offers secure backup recovery; configured PIN does not',
    (tester) async {
      await repo.restoreWalletBackup(fixture(1));
      final container = ProviderContainer(
        overrides: [walletRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: LockScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Verify backup and set PIN'), findsOneWidget);
      expect(find.text('Unlock'), findsNothing);
      await tester.tap(find.text('Verify backup and set PIN'));
      await tester.pumpAndSettle();
      expect(find.text('New local PIN'), findsOneWidget);
      expect(find.text('Backup password'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Confirm new local PIN'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Confirm new local PIN'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
      await repo.savePin('1234');
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: LockScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Unlock'), findsOneWidget);
      expect(find.text('Verify backup and set PIN'), findsNothing);
    },
  );
  test(
    'mnemonic v2 derived active account and imported account preserved',
    () async {
      final source = WalletRepositoryImpl(
        secureStorage: MemorySecure(),
        localStorage: MemoryLocal(),
      );
      await source.importWalletFromMnemonic(
        mnemonic: 'test test test test test test test test test test test junk',
        accountName: 'Fixture',
      );
      final derived = await source.addDerivedAccount(accountName: 'Derived');
      await source.addPrivateKeyAccount(
        privateKey: key(3),
        accountName: 'Imported',
      );
      await source.setActiveAccount(derived.activeAccount.id);
      final raw = await controller(
        source,
      ).exportEncryptedBackup(password: fixturePassword);
      await controller(repo).restoreEncryptedBackup(
        rawBackup: raw,
        password: fixturePassword,
        pin: '1234',
        confirmPin: '1234',
      );
      expect((await repo.loadWalletProfile())!.accounts.length, 3);
      expect(
        (await repo.credentialsForActiveAccount()).address,
        (await source.credentialsForActiveAccount()).address,
      );
    },
  );
}
