import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:scavium_wallet/core/config/app_config.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_mutation.dart';
import 'package:scavium_wallet/core/services/secure_storage_service.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_owner_catalog_repository.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_wallet_proof_service.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_client.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_owner_mutation_journal.dart';
import 'package:scavium_wallet/features/faucet/presentation/faucet_owner_screen.dart';
import 'package:scavium_wallet/features/wallet/application/wallet_controller.dart';
import 'package:scavium_wallet/features/lock/application/app_lock_state_controller.dart';

import 'faucet_policy_6564_integration_test.dart' show TestWalletController;
import 'faucet_campaign_funding_test.dart' as fixture;

class _Unlocked extends AppLockStateController {
  @override
  bool build() => false;
}

class _MemoryStorage extends SecureStorageService {
  final _values = <String, String>{};

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> writeAndVerify(String key, String value) async =>
      _values[key] = value;

  @override
  Future<void> delete(String key) async => _values.remove(key);
}

class _NoSignature implements FaucetWalletMessageSigner {
  @override
  Future<String> signExactMessage({
    required String walletAddress,
    required String message,
  }) => throw StateError('Resizing must not sign wallet messages');
}

class _PendingRepository extends FaucetOwnerCatalogRepository {
  final FaucetOwnerMutationIntent pending;

  const _PendingRepository({
    required super.client,
    required super.proofService,
    required super.journal,
    required this.pending,
  });

  @override
  Future<FaucetOwnerMutationIntent?> unresolved(String owner) async => pending;
}

void main() {
  testWidgets('owner tabs remain consistent while Windows window is resized', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    var requests = 0;
    final client = FaucetClient(
      baseUrl: 'https://faucet.invalid',
      client: MockClient((req) async {
        requests++;
        throw StateError('Resize must not request ${req.url.path}');
      }),
    );
    final repo = FaucetOwnerCatalogRepository(
      client: client,
      proofService: FaucetWalletProofService(
        client: client,
        signer: _NoSignature(),
      ),
      journal: FaucetOwnerMutationJournal(_MemoryStorage()),
    );

    // Confirm an existing fourth tab index can be restored across route rebuilds.
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          walletControllerProvider.overrideWith(TestWalletController.new),
          appLockStateControllerProvider.overrideWith(_Unlocked.new),
          faucetOwnerCatalogRepositoryProvider.overrideWithValue(repo),
          faucetOwnerTabIndexProvider.overrideWith((ref) => 3),
        ],
        child: const MaterialApp(home: FaucetOwnerScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    for (final (width, height) in <(double, double)>[
      (1280, 900),
      (920, 640),
      (650, 430),
      (460, 310),
      (920, 640),
    ]) {
      tester.view.physicalSize = Size(width, height);
      await tester.pumpAndSettle();
      expect(
        tester.takeException(),
        isNull,
        reason: 'Unexpected layout exception at ${width}x$height',
      );
      final controller = DefaultTabController.of(
        tester.element(find.byType(TabBar)),
      );
      expect(controller.length, 4);
      expect(controller.index, inInclusiveRange(0, 3));
      expect(tester.widget<TabBar>(find.byType(TabBar)).tabs, hasLength(4));
      expect(
        tester.widget<TabBarView>(find.byType(TabBarView)).children,
        hasLength(4),
      );
      for (final index in [0, 1, 2, 3]) {
        controller.animateTo(index);
        // Tracked-contract loading may display an indefinite spinner in a
        // mock-only session. Drive the finite tab animation explicitly.
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 360));
        await tester.pump();
        expect(
          tester.takeException(),
          isNull,
          reason: 'Tab $index at ${width}x$height must be usable',
        );
        expect(controller.index, index);
      }
    }
    final scope = ProviderScope.containerOf(
      tester.element(find.byType(FaucetOwnerScreen)),
    );
    scope.read(appLockStateControllerProvider.notifier).lock();
    await tester.pumpAndSettle();
    expect(find.text('Unlock and select a wallet account.'), findsOneWidget);
    expect(find.byType(TabBar), findsNothing);
    expect(find.byType(TabBarView), findsNothing);
    scope.read(appLockStateControllerProvider.notifier).unlock();
    await tester.pumpAndSettle();
    expect(find.byType(TabBar), findsOneWidget);
    expect(requests, 0);
  });

  testWidgets('short owner window keeps unresolved owner journal scrollable', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(460, 310);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    var requests = 0;
    final client = FaucetClient(
      baseUrl: 'https://faucet.invalid',
      client: MockClient((req) async {
        requests++;
        throw StateError('No network is authorized for layout tests');
      }),
    );
    final saved = FaucetOwnerMutationIntent.token(
      baseUrl: client.baseUrl,
      owner: fixture.owner,
      chain: AppConfig.current.chainId,
      tokenId: 'sctest1',
      description: 'Unresolved test-only intent',
    );
    final repo = _PendingRepository(
      client: client,
      proofService: FaucetWalletProofService(
        client: client,
        signer: _NoSignature(),
      ),
      journal: FaucetOwnerMutationJournal(_MemoryStorage()),
      pending: saved,
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          walletControllerProvider.overrideWith(TestWalletController.new),
          appLockStateControllerProvider.overrideWith(_Unlocked.new),
          faucetOwnerCatalogRepositoryProvider.overrideWithValue(repo),
        ],
        child: const MaterialApp(home: FaucetOwnerScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final recovery = find.text('Review retry of saved owner operation');
    expect(recovery, findsOneWidget);
    await tester.ensureVisible(recovery);
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.byType(TabBar), findsOneWidget);
    expect(find.byType(TabBarView), findsOneWidget);
    expect(requests, 0);
  });
}
