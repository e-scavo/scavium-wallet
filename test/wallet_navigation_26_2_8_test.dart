import 'dart:convert';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:scavium_wallet/app/router/app_router.dart';
import 'package:scavium_wallet/app/router/route_names.dart';
import 'package:scavium_wallet/app/router/wallet_route_guard.dart';
import 'package:scavium_wallet/core/constants/storage_keys.dart';
import 'package:scavium_wallet/core/providers/service_providers.dart';
import 'package:scavium_wallet/features/lock/application/app_lock_state_controller.dart';
import 'package:scavium_wallet/features/lock/presentation/lock_screen.dart';
import 'package:scavium_wallet/features/splash/presentation/splash_screen.dart';
import 'package:scavium_wallet/features/wallet/application/wallet_controller.dart';
import 'package:scavium_wallet/features/wallet/data/wallet_repository_impl.dart';

import 'wallet_restore_pin_26_2_7_test.dart' as fixture;

class FixturePicker extends FilePicker {
  FixturePicker(this.raw);
  final String raw;
  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    bool allowCompression = false,
    int compressionQuality = 0,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
  }) async {
    final bytes = Uint8List.fromList(utf8.encode(raw));
    return FilePickerResult([
      PlatformFile(name: 'offline.scwb', size: bytes.length, bytes: bytes),
    ]);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late fixture.MemorySecure secure;
  late fixture.MemoryLocal local;
  late WalletRepositoryImpl repo;
  late ProviderContainer container;
  setUp(() {
    secure = fixture.MemorySecure();
    local = fixture.MemoryLocal();
    repo = WalletRepositoryImpl(secureStorage: secure, localStorage: local);
    container = ProviderContainer(
      overrides: [
        walletRepositoryProvider.overrideWithValue(repo),
        localStorageProvider.overrideWithValue(local),
      ],
    );
  });
  tearDown(() => container.dispose());

  WalletRouteGuard guard() => container.read(walletRouteGuardProvider);

  test('genuinely empty profile gets setup; protected paths do not', () async {
    expect(await guard().startupDestination(), RouteNames.onboarding);
    expect(await guard().redirect(RouteNames.send), RouteNames.onboarding);
    local.values[StorageKeys.onboardingCompleted] = true;
    expect(await guard().startupDestination(), RouteNames.walletEntry);
    expect(
      await guard().redirect(RouteNames.faucetOwner),
      RouteNames.walletEntry,
    );
    expect(await guard().redirect(RouteNames.createWallet), isNull);
  });

  test('orphan PIN or recovery data never authorizes fresh setup', () async {
    for (final key in [
      StorageKeys.appPin,
      StorageKeys.walletMnemonic,
      StorageKeys.walletAccountsJson,
    ]) {
      secure.values[key] = 'orphan';
      expect(await guard().redirect(RouteNames.walletEntry), RouteNames.splash);
      expect(await guard().redirect(RouteNames.home), RouteNames.splash);
      secure.values.clear();
    }
    local.values[StorageKeys.lockEnabled] = true;
    expect(await guard().redirect(RouteNames.createWallet), RouteNames.splash);
  });

  test(
    'matching PIN recovery repairs navigation flags without secret replacement',
    () async {
      await repo.restoreWalletBackup(fixture.fixture(1));
      local.values.clear();
      final before = Map<String, String>.of(secure.values);
      await repo.restoreBackupWithLocalPin(
        fixture.fixture(1),
        pin: '1234',
        recoverMissingPin: true,
      );
      expect(local.values[StorageKeys.walletCreated], true);
      expect(local.values[StorageKeys.onboardingCompleted], true);
      expect(local.values[StorageKeys.lockEnabled], true);
      expect(
        Map<String, String>.of(secure.values)..remove(StorageKeys.appPin),
        before,
      );
      expect(await guard().startupDestination(), RouteNames.home);
      expect(await guard().redirect(RouteNames.home), RouteNames.lock);
    },
  );

  test(
    'cold restart with persisted PIN and lost flags still requires authentication',
    () async {
      await repo.restoreBackupWithLocalPin(
        fixture.fixture(1),
        pin: '1234',
        recoverMissingPin: false,
      );
      local.values.remove(StorageKeys.walletCreated);
      local.values.remove(StorageKeys.onboardingCompleted);
      final restartedRepo = WalletRepositoryImpl(
        secureStorage: secure,
        localStorage: local,
      );
      final restarted = ProviderContainer(
        overrides: [
          walletRepositoryProvider.overrideWithValue(restartedRepo),
          localStorageProvider.overrideWithValue(local),
        ],
      );
      addTearDown(restarted.dispose);
      final route = restarted.read(walletRouteGuardProvider);
      expect(await route.startupDestination(), RouteNames.home);
      expect(await route.redirect(RouteNames.home), RouteNames.lock);
      expect(await restartedRepo.validatePin('1234'), true);
      expect(restarted.read(appLockStateControllerProvider), true);
    },
  );

  test('stale create/import route cannot replace an existing wallet', () async {
    await repo.restoreWalletBackup(fixture.fixture(1));
    final before = Map<String, String>.of(secure.values);
    local.values.clear();
    expect(await guard().redirect(RouteNames.createWallet), RouteNames.lock);
    await expectLater(
      repo.importWalletFromPrivateKey(
        privateKey: fixture.key(2),
        accountName: 'Other',
      ),
      throwsStateError,
    );
    await expectLater(
      repo.createWalletFromNewMnemonic(accountName: 'Other'),
      throwsStateError,
    );
    expect(secure.values, before);
    container.read(appLockStateControllerProvider.notifier).unlock();
    expect(await guard().redirect(RouteNames.walletEntry), RouteNames.home);
    expect(await guard().redirect(RouteNames.importWallet), RouteNames.home);
  });

  // Exercise the same async redirect and refresh notifier as the actual app,
  // with real Splash/Lock widgets and an inert Home to avoid live RPC calls.
  GoRouter testRouter(String initial) => GoRouter(
    initialLocation: initial,
    refreshListenable: container.read(routerRefreshNotifierProvider),
    redirect: (_, state) => guard().redirect(state.matchedLocation),
    routes: [
      GoRoute(path: RouteNames.splash, builder: (_, _) => const SplashScreen()),
      GoRoute(path: RouteNames.lock, builder: (_, _) => const LockScreen()),
      GoRoute(
        path: RouteNames.home,
        builder:
            (_, _) => Consumer(
              builder:
                  (_, ref, _) => Scaffold(
                    body: Text(
                      ref
                              .watch(walletControllerProvider)
                              .valueOrNull
                              ?.activeAccount
                              .address ??
                          'missing profile',
                    ),
                  ),
            ),
      ),
      for (final path in WalletRouteGuard.setupRoutes)
        GoRoute(
          path: path,
          builder: (_, _) => const Scaffold(body: Text('SETUP')),
        ),
    ],
  );

  testWidgets(
    'A: recovery, stale flags, wrong PIN, valid PIN, relock lands on same address',
    (tester) async {
      await repo.restoreWalletBackup(fixture.fixture(1));
      await repo.restoreBackupWithLocalPin(
        fixture.fixture(1),
        pin: '1234',
        recoverMissingPin: true,
      );
      final address = (await repo.loadWalletProfile())!.activeAccount.address;
      // Simulate the operator profile left by the older release.
      local.values.remove(StorageKeys.walletCreated);
      local.values.remove(StorageKeys.onboardingCompleted);
      final router = testRouter(RouteNames.splash);
      addTearDown(router.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.text('Unlock wallet'), findsOneWidget);
      expect(find.text('SETUP'), findsNothing);
      await tester.enterText(find.byType(TextField), '9999');
      await tester.tap(find.text('Unlock'));
      await tester.pumpAndSettle();
      expect(find.text('PIN inválido'), findsOneWidget);
      expect(container.read(appLockStateControllerProvider), true);
      // Reproduce lost flags after the first startup, before unlocking.
      local.values.remove(StorageKeys.walletCreated);
      local.values.remove(StorageKeys.onboardingCompleted);
      await tester.enterText(find.byType(TextField), '1234');
      await tester.tap(find.text('Unlock'));
      await tester.pumpAndSettle();
      expect(find.text(address), findsOneWidget);
      expect(find.text('SETUP'), findsNothing);
      expect(local.values[StorageKeys.walletCreated], true);
      expect(local.values[StorageKeys.onboardingCompleted], true);
      router.go(RouteNames.walletEntry);
      await tester.pumpAndSettle();
      expect(find.text(address), findsOneWidget);
      container.read(appLockStateControllerProvider.notifier).lock();
      await tester.pumpAndSettle();
      expect(find.text('Unlock wallet'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '1234');
      await tester.tap(find.text('Unlock'));
      await tester.pumpAndSettle();
      expect(find.text(address), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'A: real recovery form authenticates encrypted file and returns to unlock then Home',
    (tester) async {
      await repo.restoreWalletBackup(fixture.fixture(1));
      final address = (await repo.loadWalletProfile())!.activeAccount.address;
      final raw = await tester.runAsync(
        () => fixture
            .controller(repo)
            .exportEncryptedBackup(password: fixture.fixturePassword),
      );
      FilePicker.platform = FixturePicker(raw!);
      local.values.clear();
      final router = testRouter(RouteNames.home);
      addTearDown(router.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Verify backup and set PIN'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Select backup file'));
      await tester.pumpAndSettle();
      expect(find.text('Selected: offline.scwb'), findsOneWidget);
      await tester.enterText(
        find.byType(TextField).at(0),
        fixture.fixturePassword,
      );
      await tester.enterText(find.byType(TextField).at(1), '1234');
      await tester.scrollUntilVisible(
        find.text('Confirm new local PIN'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.enterText(find.byType(TextField).at(2), '1234');
      await tester.scrollUntilVisible(
        find.text('Verify backup and set PIN'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.runAsync(() async {
        await tester.tap(find.text('Verify backup and set PIN'));
        for (var i = 0; i < 100; i++) {
          if (await repo.validatePin('1234')) break;
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
      });
      await tester.pumpAndSettle();
      expect(find.text('Unlock wallet'), findsOneWidget);
      expect(container.read(appLockStateControllerProvider), true);
      await tester.enterText(find.byType(TextField), '1234');
      await tester.tap(find.text('Unlock'));
      await tester.pumpAndSettle();
      expect(find.text(address), findsOneWidget);
      expect(find.text('SETUP'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'B: existing PIN and healthy flags still unlock; damaged storage stays closed',
    (tester) async {
      await repo.restoreBackupWithLocalPin(
        fixture.fixture(2),
        pin: '5678',
        recoverMissingPin: false,
      );
      final address = (await repo.loadWalletProfile())!.activeAccount.address;
      final router = testRouter(RouteNames.home);
      addTearDown(router.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Unlock wallet'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '5678');
      await tester.tap(find.text('Unlock'));
      await tester.pumpAndSettle();
      expect(find.text(address), findsOneWidget);
      container.read(appLockStateControllerProvider.notifier).lock();
      await tester.pumpAndSettle();
      secure.values.remove(StorageKeys.walletAddress);
      await tester.enterText(find.byType(TextField), '5678');
      await tester.tap(find.text('Unlock'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Wallet storage unavailable'), findsOneWidget);
      expect(find.text('SETUP'), findsNothing);
      expect(container.read(appLockStateControllerProvider), true);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
