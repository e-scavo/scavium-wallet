import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_owner_catalog_repository.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_repository.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_wallet_proof_service.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_client.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_claim_journal.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_owner_mutation_journal.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_models.dart';
import 'package:scavium_wallet/features/faucet/presentation/faucet_screen.dart';
import 'package:scavium_wallet/features/faucet/presentation/faucet_public_catalog_panel.dart';
import 'package:scavium_wallet/core/config/app_config.dart';
import 'package:scavium_wallet/features/assets/domain/token_info.dart';
import 'package:scavium_wallet/features/assets/domain/token_registry_repository.dart';
import 'package:scavium_wallet/features/assets/data/token_registry_repository_impl.dart';
import 'package:scavium_wallet/features/blockchain/data/scavium_rpc_service.dart';
import 'package:scavium_wallet/features/blockchain/domain/erc20_contract_inspection.dart';
import 'package:scavium_wallet/features/faucet/presentation/faucet_asset_import.dart';
import 'package:scavium_wallet/features/lock/application/app_lock_state_controller.dart';
import 'package:scavium_wallet/features/wallet/application/wallet_controller.dart';

import 'faucet_policy_6564_integration_test.dart' show TestWalletController;
import 'faucet_campaign_funding_test.dart' show owner;
import 'faucet_claim_admission_test.dart' as admission;
import 'faucet_claim_review_test.dart' as review;
import 'faucet_funding_transfer_test.dart' show MemoryTransferStorage;
import 'faucet_owner_catalog_6569_test.dart' as catalog;

const contract = '0x1111111111111111111111111111111111111111';
const other = '0x2222222222222222222222222222222222222222';

class MemoryRegistry implements TokenRegistryRepository {
  final tokens = <TokenInfo>[];
  int additions = 0;
  bool loseWrite = false;

  @override
  Future<List<TokenInfo>> getTokens() async => List.of(tokens);

  @override
  Future<void> addToken(TokenInfo token) async {
    additions++;
    if (!loseWrite) tokens.add(token);
  }

  @override
  Future<void> removeToken(String address) async =>
      throw StateError('Unexpected removal');

  @override
  Future<void> saveTokens(List<TokenInfo> tokens) async =>
      throw StateError('Unexpected replacement');
}

Erc20ContractInspection observation({
  int? chain,
  String address = contract,
  String symbol = 'FIX',
  int decimals = 18,
  DateTime? time,
}) => Erc20ContractInspection(
  chainId: chain ?? AppConfig.current.chainId,
  blockNumber: 123,
  inspectedAtUtc: time ?? DateTime.now().toUtc(),
  contractAddress: address,
  name: 'Actual on-chain name',
  symbol: symbol,
  decimals: decimals,
  declaredOwner: other,
);

class ReadOnlyRpc implements ScaviumRpcService {
  final Completer<Erc20ContractInspection> completion = Completer();
  int reads = 0;

  @override
  Future<Erc20ContractInspection> inspectErc20Contract(String address) {
    expect(address, contract);
    reads++;
    return completion.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw StateError('Unexpected RPC: ${invocation.memberName}');
}

class Unlocked extends AppLockStateController {
  @override
  bool build() => false;
}

Widget button({
  String type = 'erc20',
  String address = contract,
  String account = owner,
  String? expectedName,
}) => FaucetAssetImport(
  account: account,
  contract: address,
  type: type,
  symbol: 'FIX',
  decimals: 18,
  expectedName: expectedName,
);

Future<ProviderContainer> mount(
  WidgetTester tester,
  MemoryRegistry registry,
  ReadOnlyRpc rpc,
  List<Widget> buttons,
) async {
  final container = ProviderContainer(
    overrides: [
      walletControllerProvider.overrideWith(TestWalletController.new),
      appLockStateControllerProvider.overrideWith(Unlocked.new),
      tokenRegistryRepositoryProvider.overrideWithValue(registry),
      scaviumRpcServiceProvider.overrideWithValue(rpc),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(home: Scaffold(body: ListView(children: buttons))),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

class NoSigner implements FaucetWalletMessageSigner {
  @override
  Future<String> signExactMessage({
    required String walletAddress,
    required String message,
  }) => throw StateError('Import must not sign.');
}

FaucetClaimIntent completedIntent({
  String state = 'confirmed',
  int? chain,
  String? base,
}) {
  final r = review.review(chain: chain ?? AppConfig.current.chainId);
  return FaucetClaimIntent.reviewed(
    r,
    r.request(idempotencyKey: admission.key),
    base ?? AppConfig.current.faucetBaseUrl,
  ).observed(id: 'claim_test', hash: admission.txHash, state: state);
}

class ConfirmedController extends FaucetClaimController {
  @override
  Future<FaucetClaimResponse?> build() async => FaucetClaimResponse(
    claimId: 'claim_test',
    walletAddress: review.owner,
    status: 'confirmed',
    amountWei: review.erc20.amountWei,
    txHash: admission.txHash,
    tokenId: review.erc20.id,
    tokenSymbol: review.erc20.symbol,
    tokenType: review.erc20.type,
    tokenAddress: review.erc20.address,
    tokenDecimals: review.erc20.decimals,
  );
}

void main() {
  test(
    'confirmed saved claim binds original account, chain, endpoint and digest',
    () {
      final ack = completedIntent().toJson();
      expect(
        confirmedAssetClaim(ack, review.owner)?.scope?.contract,
        review.erc20.address,
      );
      expect(confirmedAssetClaim(ack, other), isNull);
      expect(
        confirmedAssetClaim(
          completedIntent(state: 'sent').toJson(),
          review.owner,
        ),
        isNull,
      );
      expect(
        confirmedAssetClaim(completedIntent(chain: 1).toJson(), review.owner),
        isNull,
      );
      expect(
        confirmedAssetClaim(
          completedIntent(base: 'https://other.invalid').toJson(),
          review.owner,
        ),
        isNull,
      );
      expect(
        confirmedAssetClaim({...ack, 'scope_digest': 'corrupt'}, review.owner),
        isNull,
      );
      expect(
        confirmedAssetClaim({...ack, 'tx_hash': null}, review.owner),
        isNull,
      );
    },
  );

  testWidgets(
    'published non-distributable token can be added but cannot select campaign',
    (tester) async {
      final registry = MemoryRegistry();
      final rpc = ReadOnlyRpc();
      var reads = 0;
      final client = FaucetClient(
        baseUrl: AppConfig.current.faucetBaseUrl,
        client: MockClient((req) async {
          expect(req.method, 'GET');
          reads++;
          if (req.url.path.endsWith('/tokens')) {
            return http.Response(
              jsonEncode({
                'tokens': [
                  {...catalog.token(), 'address': contract, 'symbol': 'FIX'},
                  {
                    ...catalog.token(published: false),
                    'id': 'hidden',
                    'address': other,
                  },
                ],
              }),
              200,
            );
          }
          return http.Response(
            jsonEncode({
              'campaigns': [
                {
                  ...catalog.campaign(),
                  'public_eligible_now': false,
                  'reason': 'cooldown_active',
                },
              ],
            }),
            200,
          );
        }),
      );
      final repo = FaucetOwnerCatalogRepository(
        client: client,
        proofService: FaucetWalletProofService(
          client: client,
          signer: NoSigner(),
        ),
        journal: FaucetOwnerMutationJournal(MemoryTransferStorage()),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            walletControllerProvider.overrideWith(TestWalletController.new),
            appLockStateControllerProvider.overrideWith(Unlocked.new),
            tokenRegistryRepositoryProvider.overrideWithValue(registry),
            scaviumRpcServiceProvider.overrideWithValue(rpc),
            faucetOwnerCatalogRepositoryProvider.overrideWithValue(repo),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: ListView(
                children: [
                  FaucetPublicCatalogPanel(
                    selectedTokenId: null,
                    distributableTokens: const [],
                    recipient: owner,
                    onSelected: (_, _) => fail('Ineligible campaign selected'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Browse published tokens'));
      await tester.pumpAndSettle();
      expect(find.text('Add to Wallet assets'), findsOneWidget);
      expect(rpc.reads, 0);
      await tester.tap(find.text('View public campaigns').first);
      await tester.pumpAndSettle();
      final select = find.widgetWithText(OutlinedButton, 'Select campaign');
      expect(tester.widget<OutlinedButton>(select).onPressed, isNull);
      expect(find.textContaining('Cooldown active'), findsOneWidget);
      expect(
        find.textContaining(
          '1.000000000000000000 FIX (1000000000000000000 base units)',
          findRichText: true,
        ),
        findsOneWidget,
      );
      await tester.ensureVisible(find.text('Add to Wallet assets'));
      await tester.tap(find.text('Add to Wallet assets'));
      await tester.pump();
      rpc.completion.complete(observation());
      await tester.pumpAndSettle();
      expect(registry.additions, 1);
      expect(reads, 2);
      expect(find.text('Already in Wallet'), findsOneWidget);
    },
  );

  testWidgets(
    'confirmed result and selected token expose local asset action without claim',
    (tester) async {
      final h = admission.Harness();
      final registry = MemoryRegistry();
      final rpc = ReadOnlyRpc();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            walletControllerProvider.overrideWith(
              admission.ClaimantController.new,
            ),
            appLockStateControllerProvider.overrideWith(Unlocked.new),
            tokenRegistryRepositoryProvider.overrideWithValue(registry),
            scaviumRpcServiceProvider.overrideWithValue(rpc),
            faucetClientProvider.overrideWithValue(h.client),
            faucetRepositoryProvider.overrideWithValue(h.repo),
            faucetClaimJournalProvider.overrideWithValue(h.journal),
            faucetClaimControllerProvider.overrideWith(ConfirmedController.new),
          ],
          child: const MaterialApp(home: FaucetScreen()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('result-import-claim_test')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        find.byKey(const ValueKey('result-import-claim_test')),
        findsOneWidget,
      );
      final dropdown = find.byType(DropdownButton<String>);
      await tester.scrollUntilVisible(
        dropdown,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(dropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text('SCTEST1 (ERC20) · sctest1').last);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(ValueKey('selected-import-sctest1-${review.erc20.address}')),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        find.byKey(ValueKey('selected-import-sctest1-${review.erc20.address}')),
        findsOneWidget,
      );
      expect(h.keys, isEmpty);
      expect(h.signer.count, 0);
      expect(rpc.reads, 0);
      expect(registry.additions, 0);
    },
  );

  testWidgets(
    'confirmed saved result survives remount without sending a claim',
    (tester) async {
      final h = admission.Harness();
      final registry = MemoryRegistry();
      final rpc = ReadOnlyRpc();
      final ack = {
        ...completedIntent().toJson(),
        'address': review.owner,
        'amount_wei': review.erc20.amountWei,
      };
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            walletControllerProvider.overrideWith(
              admission.ClaimantController.new,
            ),
            appLockStateControllerProvider.overrideWith(Unlocked.new),
            tokenRegistryRepositoryProvider.overrideWithValue(registry),
            scaviumRpcServiceProvider.overrideWithValue(rpc),
            faucetClientProvider.overrideWithValue(h.client),
            faucetRepositoryProvider.overrideWithValue(h.repo),
            faucetClaimJournalProvider.overrideWithValue(h.journal),
            faucetLastAcknowledgedClaimProvider.overrideWith(
              (ref) async => ack,
            ),
          ],
          child: const MaterialApp(home: FaucetScreen()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('saved-import-claim_test')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        find.byKey(const ValueKey('saved-import-claim_test')),
        findsOneWidget,
      );
      expect(find.text('Add to Wallet assets'), findsOneWidget);
      expect(h.keys, isEmpty);
      expect(h.signer.count, 0);
      expect(rpc.reads, 0);
    },
  );

  testWidgets(
    'wrong active account cannot start inspection even with empty registry',
    (tester) async {
      final registry = MemoryRegistry();
      final rpc = ReadOnlyRpc();
      await mount(tester, registry, rpc, [button(account: other)]);
      expect(
        tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, 'Add to Wallet assets'),
            )
            .onPressed,
        isNull,
      );
      expect(rpc.reads, 0);
      expect(registry.additions, 0);
    },
  );

  testWidgets('closing import screen before RPC return cannot write registry', (
    tester,
  ) async {
    final registry = MemoryRegistry();
    final rpc = ReadOnlyRpc();
    await mount(tester, registry, rpc, [button()]);
    await tester.tap(find.text('Add to Wallet assets'));
    await tester.pump();
    await tester.pumpWidget(const MaterialApp(home: Scaffold()));
    rpc.completion.complete(observation());
    await tester.pumpAndSettle();
    expect(registry.additions, 0);
    expect(tester.takeException(), isNull);
  });

  test('human amounts retain exact raw values and safe fallback', () {
    expect(
      faucetAmountLabel('1000000000000000000', 18, 'FIX'),
      '1 FIX (1000000000000000000 base units)',
    );
    expect(
      faucetAmountLabel('1', 18, 'FIX'),
      '0.000000000000000001 FIX (1 base units)',
    );
    expect(
      faucetAmountLabel('900719925474099312345678901234', 18, 'FIX'),
      '900719925474.099312345678901234 FIX (900719925474099312345678901234 base units)',
    );
    expect(faucetAmountLabel('10', null, 'FIX'), '10 base units');
    expect(faucetEligibilityLabel('cooldown_active'), contains('wait'));
    expect(faucetEligibilityLabel('other_reason'), 'other_reason');
    expect(
      faucetOwnerHint(owner, owner.toLowerCase()),
      contains('matches selected account; not proof'),
    );
    expect(faucetOwnerHint(other, owner), contains('does not match'));
    expect(faucetOwnerHint(null, owner), contains('unavailable'));
  });

  testWidgets(
    'explicit import of non-owner asset, shared dedupe across entry points',
    (tester) async {
      final registry = MemoryRegistry();
      final rpc = ReadOnlyRpc();
      await mount(tester, registry, rpc, [button(), button()]);
      expect(rpc.reads, 0);
      expect(registry.additions, 0);
      await tester.tap(find.text('Add to Wallet assets').first);
      await tester.pump();
      expect(rpc.reads, 1);
      expect(
        tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, 'Add to Wallet assets'),
            )
            .onPressed,
        isNull,
      );
      rpc.completion.complete(observation());
      await tester.pumpAndSettle();
      expect(registry.additions, 1);
      expect(registry.tokens.single.name, 'Actual on-chain name');
      expect(find.text('Already in Wallet'), findsNWidgets(2));
      expect(find.textContaining('not proof of authority'), findsOneWidget);
      expect(
        find.textContaining('No Faucet registration or transaction'),
        findsOneWidget,
      );
    },
  );

  for (final (label, fresh) in [
    ('wrong chain', () => observation(chain: 1)),
    ('wrong contract', () => observation(address: other)),
    ('wrong symbol', () => observation(symbol: 'BAD')),
    ('wrong precision', () => observation(decimals: 6)),
    ('stale inspection', () => observation(time: DateTime.utc(2000))),
  ]) {
    testWidgets('$label blocks import', (tester) async {
      final registry = MemoryRegistry();
      final rpc = ReadOnlyRpc();
      await mount(tester, registry, rpc, [button()]);
      await tester.tap(find.text('Add to Wallet assets'));
      await tester.pump();
      rpc.completion.complete(fresh());
      await tester.pumpAndSettle();
      expect(registry.additions, 0);
      expect(find.textContaining('Import blocked'), findsOneWidget);
    });
  }

  testWidgets('tracked contract preserves original name binding', (
    tester,
  ) async {
    final registry = MemoryRegistry();
    final rpc = ReadOnlyRpc();
    await mount(tester, registry, rpc, [
      button(expectedName: 'Saved old name'),
    ]);
    await tester.tap(find.text('Add to Wallet assets'));
    await tester.pump();
    rpc.completion.complete(observation());
    await tester.pumpAndSettle();
    expect(registry.additions, 0);
  });

  testWidgets('lock and unlock while RPC pending cancels the import', (
    tester,
  ) async {
    final registry = MemoryRegistry();
    final rpc = ReadOnlyRpc();
    final container = await mount(tester, registry, rpc, [button()]);
    await tester.tap(find.text('Add to Wallet assets'));
    await tester.pump();
    final lock = container.read(appLockStateControllerProvider.notifier);
    lock.lock();
    await tester.pump();
    lock.unlock();
    await tester.pump();
    rpc.completion.complete(observation());
    await tester.pumpAndSettle();
    expect(registry.additions, 0);
    expect(find.text('Add to Wallet assets'), findsOneWidget);
  });

  testWidgets('native, zero and malformed addresses have no import action', (
    tester,
  ) async {
    final registry = MemoryRegistry();
    final rpc = ReadOnlyRpc();
    await mount(tester, registry, rpc, [
      button(type: 'native'),
      button(address: 'invalid'),
      button(address: '0x0000000000000000000000000000000000000000'),
    ]);
    expect(find.text('Add to Wallet assets'), findsNothing);
    expect(rpc.reads, 0);
  });

  testWidgets(
    'other account cannot import and existing conflicting metadata is not overwritten',
    (tester) async {
      final registry =
          MemoryRegistry()
            ..tokens.add(
              const TokenInfo(
                contractAddress: contract,
                name: 'Existing',
                symbol: 'OTHER',
                decimals: 6,
              ),
            );
      final rpc = ReadOnlyRpc();
      await mount(tester, registry, rpc, [button(), button(account: other)]);
      expect(find.textContaining('metadata differs'), findsNWidgets(2));
      expect(find.text('Add to Wallet assets'), findsNothing);
      expect(rpc.reads, 0);
      expect(registry.additions, 0);
    },
  );

  testWidgets('unverified local write never displays imported success', (
    tester,
  ) async {
    final registry = MemoryRegistry()..loseWrite = true;
    final rpc = ReadOnlyRpc();
    await mount(tester, registry, rpc, [button()]);
    await tester.tap(find.text('Add to Wallet assets'));
    await tester.pump();
    rpc.completion.complete(observation());
    await tester.pumpAndSettle();
    expect(find.textContaining('Import not confirmed'), findsOneWidget);
    expect(find.text('Already in Wallet'), findsNothing);
  });
}
