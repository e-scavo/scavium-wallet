import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:scavium_wallet/core/services/local_storage_service.dart';
import 'package:scavium_wallet/core/services/secure_storage_service.dart';
import 'package:scavium_wallet/features/blockchain/data/scavium_rpc_service.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_funding_transfer_service.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_funding_recovery_journal.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_funding_transfer_journal.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_campaign_funding.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_funding_recovery.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_funding_transfer.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_policy_6564.dart';
import 'package:scavium_wallet/features/wallet/domain/imported_wallet_type.dart';
import 'package:scavium_wallet/features/wallet/domain/wallet_account.dart';
import 'package:scavium_wallet/features/wallet/domain/wallet_profile.dart';
import 'package:scavium_wallet/features/wallet/domain/wallet_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:web3dart/crypto.dart';
import 'package:web3dart/web3dart.dart';

import 'faucet_campaign_funding_test.dart' as f;
import 'faucet_policy_6564_test.dart' as p;
import 'faucet_funding_recovery_test.dart' show MemoryFundingStorage;

class MemoryTransferStorage extends SecureStorageService {
  String? value;
  bool failWrite = false;
  bool failRead = false;

  @override
  Future<String?> read(String key) async {
    if (failRead) throw StateError('Mock storage read failed');
    return value;
  }

  @override
  Future<void> writeAndVerify(String key, String value) async {
    if (failWrite) throw StateError('Mock storage write failed');
    this.value = value;
  }
}

FaucetFundingTransferIntent intent({
  String asset = 'erc20',
  String owner = f.owner,
  DateTime? now,
  String? recipient,
  FaucetDepositPolicy? policy,
  BigInt? amount,
}) {
  final pol =
      policy ??
      FaucetDepositPolicy.fromJson(p.policyJson(now ?? DateTime.now()));
  return FaucetFundingTransferIntent(
    quote: FaucetFundingQuote(
      owner: owner,
      asset: asset,
      recipient: recipient ?? pol.recipientFor(asset),
      amountWei:
          amount ??
          (asset == 'erc20'
              ? BigInt.parse('2000000000000000000')
              : BigInt.from(600000000)),
      gasLimit: BigInt.from(asset == 'erc20' ? 51920 : 21000),
      gasPriceWei: BigInt.from(1000),
      revision: pol.revision,
      expiresAtRaw: pol.expiresAtRaw,
    ),
    policy: pol,
    chainId: p.chain,
    campaignId: f.contractId,
    tokenId: 'sctest1',
    contractAddress: p.contract,
    budgetWei: BigInt.parse('2000000000000000000'),
    perClaimWei: BigInt.parse('1000000000000000000'),
    enabled: false,
  );
}

final hash = '0x${'b' * 64}';

FaucetFundingTransferRecord signed(FaucetFundingTransferIntent i) =>
    FaucetFundingTransferRecord.signed(i, hash, 7, i.policy);

FaucetFundingObservation observation(
  FaucetFundingTransferRecord row, {
  int nonce = 7,
  BigInt? amount,
  String? recipient,
}) => FaucetFundingObservation(
  chainId: row.chainId,
  tokenId: row.tokenId,
  contractAddress: row.contractAddress,
  request: FaucetFundingDepositRequest(
    ownerAddress: row.owner,
    campaignId: row.campaignId,
    asset: row.asset,
    txHash: row.txHash,
  ),
  observedRecipient: recipient ?? row.recipient,
  amountWei: amount ?? row.amountWei,
  confirmations: 2,
  observedNonce: nonce,
  verifiedDestination: true,
);

class MockBroadcastRpc implements ScaviumRpcService {
  int sends = 0;
  int starts = 0;
  bool timeout = false;

  @override
  Future<String> broadcastFaucetFunding({
    required FaucetFundingTransferIntent intent,
    required Future<FaucetDepositPolicy> Function() renewPolicy,
    required Future<void> Function(FaucetFundingTransferRecord) onSignedReady,
    required void Function() assertCurrent,
  }) async {
    starts++;
    await renewPolicy();
    final policy = await renewPolicy();
    assertCurrent();
    await onSignedReady(
      FaucetFundingTransferRecord.signed(intent, hash, 7, policy),
    );
    assertCurrent();
    sends++;
    if (timeout) throw StateError('Mock transport timeout after write');
    return hash;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class MockWallet implements WalletRepository {
  // Public deterministic fixture key, never a real wallet credential.
  final EthPrivateKey key = EthPrivateKey.fromHex('1'.padLeft(64, '0'));
  String? switchedOwner;

  @override
  Future<EthPrivateKey> credentialsForActiveAccount() async => key;

  @override
  Future<WalletProfile?> loadWalletProfile() async => WalletProfile(
    type: ImportedWalletType.privateKey,
    account: WalletAccount(
      name: 'Mock owner',
      address: switchedOwner ?? key.address.hex,
      accountIndex: 0,
      isImportedByPrivateKey: true,
    ),
    hasMnemonic: false,
    biometricEnabled: false,
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('guided transfer defaults on and honors the optional override', () {
    const expected = bool.fromEnvironment(
      'FAUCET_FUNDING_TRANSFER_ENABLED',
      defaultValue: true,
    );
    expect(faucetFundingTransferEnabled, expected);
  });

  test(
    'reviewed intents bind asset-specific destinations and exact positive amount',
    () {
      final now = DateTime.now().toUtc();
      intent(asset: 'erc20', now: now).validate(now);
      intent(asset: 'scv', now: now).validate(now);
      expect(
        () => intent(asset: 'scv', recipient: p.recipient).validate(now),
        throwsStateError,
      );
      expect(() => intent(amount: BigInt.zero).validate(now), throwsStateError);
      final expired = intent(now: now.subtract(const Duration(minutes: 3)));
      expect(() => expired.validate(now), throwsA(isA<Exception>()));
      final rotated = FaucetDepositPolicy.fromJson(
        p.policyJson(now)..['erc20_recipient'] = p.scvRecipient,
      );
      expect(
        () => intent(now: now).requireRenewedPolicy(rotated, now),
        throwsStateError,
      );
    },
  );

  test(
    'persist signed hash; restart blocks any new unresolved transfer',
    () async {
      final storage = MemoryTransferStorage();
      final row = signed(intent());
      await FaucetFundingTransferJournal(storage).recordSigned(row);
      final restarted = FaucetFundingTransferJournal(storage);
      final entries = await restarted.listFor(p.chain, f.owner);
      expect(entries.single.txHash, hash);
      expect(entries.single.state, FaucetFundingTransferState.signedUncertain);
      expect(
        jsonDecode(storage.value!)['items'][0]['amount_wei'],
        row.amountWei.toString(),
      );
      expect(storage.value, isNot(contains('private_key')));
      expect(storage.value, isNot(contains('raw_transaction')));
      await expectLater(
        restarted.assertNoUnresolved(p.chain, f.owner),
        throwsStateError,
      );
      await expectLater(restarted.recordSigned(row), throwsStateError);
    },
  );

  test('journal rejects corrupt storage rather than assuming empty', () async {
    final storage =
        MemoryTransferStorage()..value = '{"version":99,"items":[]}';
    await expectLater(
      FaucetFundingTransferJournal(storage).recordSigned(signed(intent())),
      throwsFormatException,
    );
  });

  test(
    'recovery rejects hash reassignment and mismatching receipt intent',
    () async {
      final journal = FaucetFundingTransferJournal(MemoryTransferStorage());
      final row = signed(intent());
      await journal.recordSigned(row);
      await expectLater(
        journal.requireRequest(
          FaucetFundingDepositRequest(
            ownerAddress: f.owner,
            campaignId: 'other',
            asset: 'erc20',
            txHash: hash,
          ),
          p.chain,
          'sctest1',
        ),
        throwsStateError,
      );
      for (final bad in [
        observation(row, nonce: 8),
        observation(row, amount: BigInt.one),
        observation(row, recipient: p.scvRecipient),
      ]) {
        await expectLater(journal.recordObservation(bad), throwsStateError);
      }
      await journal.recordObservation(observation(row));
      expect(
        (await journal.listFor(p.chain, f.owner)).single.state,
        FaucetFundingTransferState.confirmed,
      );
      await expectLater(
        journal.assertNoUnresolved(p.chain, f.owner),
        throwsStateError,
      );
    },
  );

  test(
    'only a matching 201 acknowledgement releases transfer barrier',
    () async {
      final storage = MemoryTransferStorage();
      final row = signed(intent());
      final journal = FaucetFundingTransferJournal(storage);
      await journal.recordSigned(row);
      await journal.markSubmitted(row);
      final o = observation(row);
      await journal.recordObservation(o);
      final evidence = FaucetFundingRecoveryRecord.fromObservation(o);
      await journal.reconcileAcknowledgement(
        evidence.withState(FaucetFundingRecoveryState.alreadyCredited),
      );
      await expectLater(
        journal.assertNoUnresolved(p.chain, f.owner),
        throwsStateError,
      );
      await journal.reconcileAcknowledgement(
        evidence.withState(FaucetFundingRecoveryState.creditedSnapshotPending),
      );
      final restarted = FaucetFundingTransferJournal(storage);
      expect(
        (await restarted.listFor(p.chain, f.owner)).single.state,
        FaucetFundingTransferState.credited,
      );
      await restarted.assertNoUnresolved(p.chain, f.owner);
      await expectLater(
        restarted.requireRequest(o.request, p.chain, 'sctest1'),
        throwsStateError,
      );
    },
  );

  for (final failure in [
    'none',
    'storage',
    'timeout',
    'rotation',
    'shortfall',
  ]) {
    test('coordinator $failure: never repeats a funding write', () async {
      var reads = 0;
      var challenges = 0;
      final storage = MemoryTransferStorage()..failWrite = failure == 'storage';
      final rpc = MockBroadcastRpc()..timeout = failure == 'timeout';
      final repo = f.repository(
        MockClient((request) async {
          switch (request.url.path) {
            case '/api/v1/wallet/challenge':
              return f.challenge(++challenges);
            case '/api/v1/config':
              return http.Response(jsonEncode({'chain_id': p.chain}), 200);
            case '/api/v1/tokens':
              return http.Response(
                jsonEncode({
                  'tokens': [
                    {
                      'id': 'sctest1',
                      'symbol': 'SCTEST1',
                      'name': 'Token',
                      'type': 'erc20',
                      'address': p.contract,
                      'decimals': 18,
                      'amount_wei': '1000000000000000000',
                    },
                  ],
                }),
                200,
              );
            case '/api/v1/wallet/campaigns/sctest1-pilot-1/funding':
              reads++;
              final policy = p.policyJson(DateTime.now());
              if (failure == 'rotation' && reads == 2) {
                policy['erc20_recipient'] = p.scvRecipient;
              }
              final snapshot = f.fundingSnapshot()..['deposit_policy'] = policy;
              if (failure == 'shortfall' && reads == 2) {
                snapshot['token_credited_wei'] = '1';
              }
              return http.Response(jsonEncode(snapshot), 200);
            default:
              throw StateError('Unexpected HTTP request');
          }
        }),
        f.FakeProofSigner(),
      );
      final journal = FaucetFundingTransferJournal(storage);
      final service = FaucetFundingTransferService(
        repo,
        repo.client,
        rpc,
        journal,
        FaucetFundingRecoveryJournal(MemoryFundingStorage()),
      );
      final i = intent();
      if (failure == 'none') {
        final result = await service.sendReviewed(i, assertCurrent: () {});
        expect(result.txHash, hash);
        expect(result.state, FaucetFundingTransferState.submitted);
      } else {
        await expectLater(
          service.sendReviewed(i, assertCurrent: () {}),
          throwsA(anything),
        );
      }
      expect(rpc.sends, failure == 'none' || failure == 'timeout' ? 1 : 0);
      expect(reads, 2);
      if (failure == 'none' || failure == 'timeout') {
        final recreated = FaucetFundingTransferJournal(storage);
        await expectLater(
          recreated.assertNoUnresolved(p.chain, f.owner),
          throwsStateError,
        );
        await expectLater(
          service.sendReviewed(i, assertCurrent: () {}),
          throwsStateError,
        );
        expect(rpc.sends, 1);
      }
    });
  }

  // These use the REAL RPC signing method and a local MockClient only.
  // With an explicit false override, reject before any HTTP request.
  for (final scenario in [
    'erc20',
    'scv',
    'journal',
    'rotation',
    'lock',
    'timeout',
    'hash',
  ]) {
    test('RPC funding $scenario: pre-broadcast hash and at most one write', () async {
      SharedPreferences.setMockInitialValues({});
      final wallet = MockWallet();
      final i = intent(
        owner: wallet.key.address.hex,
        asset: scenario == 'erc20' ? 'erc20' : 'scv',
      );
      final storage =
          MemoryTransferStorage()..failWrite = scenario == 'journal';
      final journal = FaucetFundingTransferJournal(storage);
      var sends = 0;
      var requests = 0;
      var renewals = 0;
      var locked = false;
      final rpc = ScaviumRpcService(
        walletRepository: wallet,
        localStorage: LocalStorageService(),
        client: MockClient((request) async {
          requests++;
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          final params = (body['params'] as List<dynamic>?) ?? <dynamic>[];
          dynamic result;
          switch (body['method']) {
            case 'eth_chainId':
              result = '0x${p.chain.toRadixString(16)}';
              break;
            case 'eth_getBalance':
              result =
                  '0x${BigInt.parse('10000000000000000000000').toRadixString(16)}';
              break;
            case 'eth_getTransactionCount':
              result = '0x7';
              break;
            case 'eth_gasPrice':
              result = '0x3e8';
              break;
            case 'eth_estimateGas':
              result = '0x${i.quote.gasLimit.toRadixString(16)}';
              break;
            case 'eth_call':
              final call = params.first as Map;
              final data = call['data'] as String;
              result =
                  data.startsWith('0xa9059cbb')
                      ? '0x${'1'.padLeft(64, '0')}'
                      : '0x${BigInt.parse('10000000000000000000000').toRadixString(16).padLeft(64, '0')}';
              break;
            case 'eth_sendRawTransaction':
              sends++;
              final calculated =
                  '0x${bytesToHex(keccak256(hexToBytes(params.single as String)))}';
              final rows = await journal.listFor(
                p.chain,
                wallet.key.address.hex,
              );
              expect(rows.single.txHash, calculated);
              expect(
                rows.single.state,
                FaucetFundingTransferState.signedUncertain,
              );
              expect(rows.single.nonce, 7);
              if (scenario == 'timeout') throw StateError('Mock timeout');
              result = scenario == 'hash' ? hash : calculated;
              break;
            default:
              throw StateError('Unexpected RPC method: ${body['method']}');
          }
          return http.Response(
            jsonEncode({'jsonrpc': '2.0', 'id': body['id'], 'result': result}),
            200,
          );
        }),
      );
      final operation = rpc.broadcastFaucetFunding(
        intent: i,
        renewPolicy: () async {
          renewals++;
          final json = p.policyJson(DateTime.now());
          if (scenario == 'rotation' && renewals == 2) {
            json['scv_recipient'] = p.recipient;
          }
          return FaucetDepositPolicy.fromJson(json);
        },
        onSignedReady: (record) async {
          await journal.recordSigned(record);
          if (scenario == 'lock') locked = true;
        },
        assertCurrent: () {
          if (locked) throw StateError('Mock lock');
        },
      );
      if (!faucetFundingTransferEnabled) {
        await expectLater(operation, throwsStateError);
        expect(requests, 0);
        expect(sends, 0);
        return;
      }
      if (scenario == 'erc20' || scenario == 'scv') {
        final result = await operation;
        expect(
          result,
          (await journal.listFor(
            p.chain,
            wallet.key.address.hex,
          )).single.txHash,
        );
      } else {
        await expectLater(operation, throwsA(anything));
      }
      expect(
        sends,
        ['erc20', 'scv', 'timeout', 'hash'].contains(scenario) ? 1 : 0,
      );
      expect(renewals, 2);
    });
  }
}
