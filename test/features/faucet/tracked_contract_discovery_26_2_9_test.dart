import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scavium_wallet/core/providers/service_providers.dart';
import 'package:scavium_wallet/core/config/app_config.dart';
import 'package:scavium_wallet/core/services/local_storage_service.dart';
import 'package:scavium_wallet/features/blockchain/data/scavium_rpc_service.dart';
import 'package:scavium_wallet/features/blockchain/domain/erc20_contract_inspection.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_owner_catalog_repository.dart';
import 'package:scavium_wallet/features/faucet/data/tracked_contract_repository.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_catalog.dart';
import 'package:scavium_wallet/features/faucet/presentation/tracked_contracts_panel.dart';
import 'package:scavium_wallet/features/lock/application/app_lock_state_controller.dart';
import 'package:scavium_wallet/features/wallet/application/wallet_controller.dart';

import 'faucet_campaign_funding_test.dart' show owner;
import 'faucet_policy_6564_integration_test.dart' show TestWalletController;

const contract = '0x1111111111111111111111111111111111111111';
const other = '0x2222222222222222222222222222222222222222';
const second = '0x3333333333333333333333333333333333333333';

FaucetCatalogToken token(String id, String address, {bool published = true}) =>
    FaucetCatalogToken(
      id: id,
      symbol: 'FIX',
      name: 'Fixture',
      type: 'erc20',
      address: address,
      amountWei: '1',
      decimals: 18,
      published: published,
      distributionEnabled: false,
      curationStatus: 'curated',
      description: '',
      website: '',
      updatedAt: '',
    );

Erc20ContractInspection observation({
  String address = contract,
  int? chain,
  String name = 'Fixture',
}) => Erc20ContractInspection(
  chainId: chain ?? AppConfig.current.chainId,
  blockNumber: 123,
  inspectedAtUtc: DateTime.now().toUtc(),
  contractAddress: address,
  name: name,
  symbol: 'FIX',
  decimals: 18,
  declaredOwner: null,
);

class _MemoryLocal extends LocalStorageService {
  final values = <String, String>{};
  @override
  Future<String?> getString(String key) async => values[key];
  @override
  Future<void> setString(String key, String value) async => values[key] = value;
}

class _Unlocked extends AppLockStateController {
  @override
  bool build() => false;
}

class _Catalog implements FaucetOwnerCatalogRepository {
  final List<FaucetCatalogToken> rows;
  _Catalog(this.rows);
  final offsets = <int>[];
  Completer<List<FaucetCatalogToken>>? delayed;
  @override
  Future<List<FaucetCatalogToken>> myTokens(
    String account, {
    int offset = 0,
  }) async {
    expect(account, owner);
    offsets.add(offset);
    return delayed != null
        ? delayed!.future
        : rows.skip(offset).take(20).toList();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw StateError('Unexpected Faucet operation');
}

class _Rpc implements ScaviumRpcService {
  Erc20ContractInspection result = observation();
  Completer<Erc20ContractInspection>? delayed;
  int reads = 0;
  @override
  Future<Erc20ContractInspection> inspectErc20Contract(String address) async {
    expect(address, contract);
    reads++;
    return delayed != null ? delayed!.future : result;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw StateError('Unexpected RPC operation');
}

Future<void> mount(WidgetTester tester, ProviderContainer container) async {
  tester.view.physicalSize = const Size(1250, 1300);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        home: Scaffold(
          body: TrackedContractsPanel(
            address: owner,
            onRegisterContract: (_) => fail('Unexpected registration'),
            onCampaignForToken: (_) => fail('Unexpected campaign'),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  late TrackedContractRepository watchlist;
  late _Catalog catalog;
  late _Rpc rpc;
  late ProviderContainer container;
  void setup() {
    final storage = _MemoryLocal();
    watchlist = TrackedContractRepository(storage);
    catalog = _Catalog([
      token('first', contract),
      token('second', second, published: false),
    ]);
    rpc = _Rpc();
    container = ProviderContainer(
      overrides: [
        localStorageProvider.overrideWithValue(storage),
        walletControllerProvider.overrideWith(TestWalletController.new),
        appLockStateControllerProvider.overrideWith(_Unlocked.new),
        faucetOwnerCatalogRepositoryProvider.overrideWithValue(catalog),
        trackedContractRepositoryProvider.overrideWithValue(watchlist),
        scaviumRpcServiceProvider.overrideWithValue(rpc),
      ],
    );
  }

  testWidgets(
    'empty Web watchlist discovers both owner records without writing; explicit inspection and save only one',
    (tester) async {
      setup();
      addTearDown(container.dispose);
      setup();
      addTearDown(container.dispose);
      await mount(tester, container);
      expect(find.text('Saved contracts (0)'), findsOneWidget);
      expect(catalog.offsets, isEmpty);
      await tester.tap(find.text('Check my Faucet publications'));
      await tester.pumpAndSettle();
      expect(find.text('My Faucet ERC-20 records (2)'), findsOneWidget);
      expect(find.text('Not tracked on this device'), findsNWidgets(2));
      expect(rpc.reads, 0);
      expect(await watchlist.listFor(account: owner), isEmpty);
      await tester.tap(find.text('Inspect published contract').first);
      await tester.pumpAndSettle();
      expect(rpc.reads, 1);
      expect(find.text('Save verified contract locally'), findsOneWidget);
      expect(await watchlist.listFor(account: owner), isEmpty);
      await tester.tap(find.text('Save verified contract locally'));
      await tester.pumpAndSettle();
      expect(
        (await watchlist.listFor(account: owner)).single.contractAddress,
        contract,
      );
      expect(await watchlist.listFor(account: other), isEmpty);
      expect(await watchlist.listFor(account: owner, chainId: 1), isEmpty);
      expect(find.text('Tracked on this device'), findsOneWidget);
      expect(find.text('Saved contracts (1)'), findsOneWidget);
      expect(catalog.offsets, [0]);
    },
  );

  testWidgets('empty owner result is separate from local watchlist', (
    tester,
  ) async {
    setup();
    addTearDown(container.dispose);
    catalog.rows.clear();
    await mount(tester, container);
    await tester.tap(find.text('Check my Faucet publications'));
    await tester.pumpAndSettle();
    expect(find.text('My Faucet ERC-20 records (0)'), findsOneWidget);
    expect(
      find.text('No ERC-20 records returned for this owner.'),
      findsOneWidget,
    );
    expect(find.text('Inspect published contract'), findsNothing);
    expect(await watchlist.listFor(account: owner), isEmpty);
  });

  testWidgets(
    'owner pagination completes before displaying and rejects duplicate IDs',
    (tester) async {
      setup();
      addTearDown(container.dispose);
      catalog.rows.clear();
      catalog.rows.addAll(
        List.generate(21, (i) => token('record-$i', contract)),
      );
      await mount(tester, container);
      await tester.tap(find.text('Check my Faucet publications'));
      await tester.pumpAndSettle();
      expect(catalog.offsets, [0, 20]);
      expect(find.text('My Faucet ERC-20 records (21)'), findsOneWidget);
      catalog.rows[20] = catalog.rows.first;
      await tester.tap(find.text('Check my Faucet publications'));
      await tester.pumpAndSettle();
      expect(catalog.offsets, [0, 20, 0, 20]);
      expect(find.text('My Faucet ERC-20 records (21)'), findsNothing);
      expect(await watchlist.listFor(account: owner), isEmpty);
    },
  );

  testWidgets('wrong chain, address or metadata blocks save', (tester) async {
    setup();
    addTearDown(container.dispose);
    await mount(tester, container);
    await tester.tap(find.text('Check my Faucet publications'));
    await tester.pumpAndSettle();
    for (final wrong in [
      observation(chain: 1),
      observation(address: second),
      observation(name: 'Changed'),
    ]) {
      rpc.result = wrong;
      await tester.tap(find.text('Inspect published contract').first);
      await tester.pumpAndSettle();
      expect(find.text('Save verified contract locally'), findsNothing);
      expect(await watchlist.listFor(account: owner), isEmpty);
    }
  });

  testWidgets('lock invalidates in-flight owner response and inspection', (
    tester,
  ) async {
    setup();
    addTearDown(container.dispose);
    await mount(tester, container);
    catalog.delayed = Completer();
    await tester.tap(find.text('Check my Faucet publications'));
    await tester.pump();
    container.read(appLockStateControllerProvider.notifier).lock();
    await tester.pump();
    catalog.delayed!.complete(catalog.rows);
    await tester.pumpAndSettle();
    expect(find.text('My Faucet ERC-20 records (2)'), findsNothing);
    container.read(appLockStateControllerProvider.notifier).unlock();
    await tester.pumpAndSettle();
    expect(find.text('My Faucet ERC-20 records (2)'), findsNothing);
    catalog.delayed = null;
    await tester.tap(find.text('Check my Faucet publications'));
    await tester.pumpAndSettle();
    rpc.delayed = Completer();
    await tester.tap(find.text('Inspect published contract').first);
    await tester.pump();
    container.read(appLockStateControllerProvider.notifier).lock();
    await tester.pump();
    rpc.delayed!.complete(observation());
    await tester.pumpAndSettle();
    container.read(appLockStateControllerProvider.notifier).unlock();
    await tester.pumpAndSettle();
    expect(find.text('Save verified contract locally'), findsNothing);
    expect(await watchlist.listFor(account: owner), isEmpty);
  });

  testWidgets(
    'existing local record is not overwritten by discovery or racing save',
    (tester) async {
      setup();
      addTearDown(container.dispose);
      setup();
      addTearDown(container.dispose);
      await mount(tester, container);
      await tester.tap(find.text('Check my Faucet publications'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Inspect published contract').first);
      await tester.pumpAndSettle();
      await watchlist.saveInspection(
        inspection: observation(name: 'Manual'),
        account: owner,
      );
      await tester.tap(find.text('Save verified contract locally'));
      await tester.pumpAndSettle();
      expect((await watchlist.listFor(account: owner)).single.name, 'Manual');
    },
  );
  testWidgets(
    'saved contract requires signed publications check before register action',
    (tester) async {
      setup();
      addTearDown(container.dispose);
      await watchlist.saveInspection(inspection: observation(), account: owner);
      await mount(tester, container);
      expect(find.text('Saved contracts (1)'), findsOneWidget);
      expect(find.text('Register with Faucet'), findsNothing);
      expect(
        find.text('Check my Faucet publications before registering.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Check my Faucet publications'));
      await tester.pumpAndSettle();
      expect(find.text('Register with Faucet'), findsNothing);
      catalog.rows.clear();
      await tester.tap(find.text('Check my Faucet publications'));
      await tester.pumpAndSettle();
      expect(find.text('Register with Faucet'), findsOneWidget);
    },
  );
}
