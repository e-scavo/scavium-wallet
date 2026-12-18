import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_repository.dart';
import 'package:scavium_wallet/features/lock/application/app_lock_state_controller.dart';
import 'package:scavium_wallet/features/wallet/application/wallet_controller.dart';
import 'package:scavium_wallet/features/wallet/data/wallet_repository_impl.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:scavium_wallet/core/config/app_config.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_wallet_proof_service.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_client.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_errors.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_models.dart';
import 'package:scavium_wallet/features/wallet/domain/imported_wallet_type.dart';
import 'package:scavium_wallet/features/wallet/domain/wallet_account.dart';
import 'package:scavium_wallet/features/wallet/domain/wallet_profile.dart';
import 'package:scavium_wallet/features/wallet/domain/wallet_repository.dart';
import 'package:web3dart/crypto.dart';
import 'package:web3dart/web3dart.dart';

// Public deterministic test scalars ONLY. No actual RPC, HTTP or secrets.
class _FixtureWallet implements WalletRepository {
  EthPrivateKey key;
  String? profileOverride;
  void Function()? duringCredentials;
  int keyReads = 0;
  _FixtureWallet(this.key);

  @override
  Future<WalletProfile?> loadWalletProfile() async => WalletProfile(
    type: ImportedWalletType.privateKey,
    account: WalletAccount(
      name: 'Offline fixture',
      address: profileOverride ?? key.address.hex,
      accountIndex: 0,
      isImportedByPrivateKey: true,
    ),
    hasMnemonic: false,
    biometricEnabled: false,
  );

  @override
  Future<EthPrivateKey> credentialsForActiveAccount() async {
    keyReads++;
    duringCredentials?.call();
    return key;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FixtureWalletController extends WalletController {
  final _FixtureWallet wallet;
  _FixtureWalletController(this.wallet);
  @override
  Future<WalletProfile?> build() => wallet.loadWalletProfile();
}

Map<String, dynamic> _token(String owner, {String? chain}) => {
  'id': 'offline-token',
  'symbol': 'FIX',
  'name': 'Offline fixture',
  'type': 'erc20',
  'address': '0x1111111111111111111111111111111111111111',
  'decimals': 18,
  'amount_wei': '1000000000000000000',
  'published': true,
  'curation_status': 'provisional',
  'distribution_enabled': false,
  'owner_lifecycle': {
    'version': '6572',
    'mode': 'managed',
    'state': 'preparation',
    'resource_version':
        'sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
    'registration_id': 'offline-registration',
    'chain_id': chain ?? '${AppConfig.current.chainId}',
    'token_id': 'offline-token',
    'token_contract': '0x1111111111111111111111111111111111111111',
    'owner_address': owner,
    'token_type': 'erc20',
    'decimals': 18,
    'amount_wei': '1000000000000000000',
    'daily_budget_wei': '10000000000000000000',
    'distribution_authorized': false,
    'distribution_enabled': false,
    'administrative_hold': false,
    'requires_reactivation': false,
    'can_create_draft': true,
    'can_request_enable': true,
    'can_request_disable': false,
    'reason': 'eligible_for_preparation',
  },
};

Map<String, dynamic> _campaign(String owner) => {
  'ID': 'offline-campaign',
  'Name': 'Offline campaign',
  'TokenID': 'offline-token',
  'Scope': 'public',
  'BudgetWei': '10000000000000000000',
  'Enabled': false,
  'OwnerAddress': owner,
  'UpdatedAt': '2026-12-17T00:00:00Z',
};

String _recover(String message, String signature) {
  final bytes = utf8.encode(message);
  final digest = keccak256(
    Uint8List.fromList([
      ...utf8.encode('\x19Ethereum Signed Message:\n${bytes.length}'),
      ...bytes,
    ]),
  );
  final sig = hexToBytes(signature);
  final publicKey = ecRecover(
    digest,
    MsgSignature(
      BigInt.parse(bytesToHex(sig.sublist(0, 32)), radix: 16),
      BigInt.parse(bytesToHex(sig.sublist(32, 64)), radix: 16),
      sig[64],
    ),
  );
  return bytesToHex(publicKeyToAddress(publicKey), include0x: true);
}

void main() {
  test(
    'signed owner reads use distinct challenges and reject leaked resources',
    () async {
      final a = EthPrivateKey.fromInt(BigInt.one);
      final b = EthPrivateKey.fromInt(BigInt.two);
      final owner = a.address.hex;
      final nonOwner = b.address.hex;
      final wallet = _FixtureWallet(a);
      var challenges = 0;
      var authenticatedReads = 0;
      final pending = <String, (String, String)>{};
      bool leak = false;
      bool wrongChain = false;
      final client = FaucetClient(
        baseUrl: 'https://faucet.fixture.invalid',
        client: MockClient((req) async {
          if (req.url.path == '/api/v1/wallet/challenge') {
            expect(req.method, 'POST');
            final address = (jsonDecode(req.body) as Map)['address'] as String;
            final id = 'mock-${++challenges}';
            // Non-ASCII verifies UTF-8 byte length in the real signature.
            final message = 'SCAVIUM offline Ñ challenge $id for $address\n';
            pending[id] = (address, message);
            return http.Response(
              jsonEncode({
                'id': id,
                'address': address,
                'message': message,
                'expires_at':
                    DateTime.now()
                        .toUtc()
                        .add(const Duration(minutes: 2))
                        .toIso8601String(),
              }),
              201,
              headers: const {
                'content-type': 'application/json; charset=utf-8',
              },
            );
          }
          expect(req.method, 'GET');
          final query = req.url.queryParameters;
          final proof = pending.remove(query['wallet_challenge_id']);
          expect(proof, isNotNull);
          final (address, message) = proof!;
          expect(query['owner_address'], address);
          expect(
            _recover(message, query['wallet_signature']!),
            address.toLowerCase(),
          );
          authenticatedReads++;
          final rows = address == owner || leak;
          if (req.url.path == '/api/v1/wallet/tokens') {
            return http.Response(
              jsonEncode({
                'tokens': [
                  if (rows) _token(owner, chain: wrongChain ? '1' : null),
                ],
              }),
              200,
            );
          }
          expect(req.url.path, '/api/v1/wallet/campaigns');
          return http.Response(
            jsonEncode({
              'campaigns': [if (rows) _campaign(owner)],
            }),
            200,
          );
        }),
      );
      final service = FaucetWalletProofService(
        client: client,
        signer: RepositoryFaucetWalletMessageSigner(walletRepository: wallet),
      );
      expect(
        (await client.ownerCatalogTokens(
          await service.createProof(owner),
        )).single.id,
        'offline-token',
      );
      expect(
        (await client.listOwnerCampaigns(
          await service.createProof(owner),
        )).single.id,
        'offline-campaign',
      );
      wrongChain = true;
      await expectLater(
        client.ownerCatalogTokens(await service.createProof(owner)),
        throwsFormatException,
      );
      wrongChain = false;
      wallet.key = b;
      expect(
        await client.ownerCatalogTokens(await service.createProof(nonOwner)),
        isEmpty,
      );
      expect(
        await client.listOwnerCampaigns(await service.createProof(nonOwner)),
        isEmpty,
      );
      leak = true;
      await expectLater(
        client.ownerCatalogTokens(await service.createProof(nonOwner)),
        throwsFormatException,
      );
      await expectLater(
        client.listOwnerCampaigns(await service.createProof(nonOwner)),
        throwsA(isA<FaucetInvalidResponseError>()),
      );
      expect(challenges, 7);
      expect(authenticatedReads, challenges);
      expect(pending, isEmpty);
    },
  );

  test('account switch while resolving credentials does not sign', () async {
    final a = EthPrivateKey.fromInt(BigInt.one);
    final b = EthPrivateKey.fromInt(BigInt.two);
    final wallet = _FixtureWallet(a);
    wallet.duringCredentials = () => wallet.key = b;
    final signer = RepositoryFaucetWalletMessageSigner(
      walletRepository: wallet,
    );
    await expectLater(
      signer.signExactMessage(
        walletAddress: a.address.hex,
        message: 'do not sign',
      ),
      throwsA(isA<FaucetInvalidSignatureError>()),
    );
  });

  test('stored credential mismatch does not sign', () async {
    final a = EthPrivateKey.fromInt(BigInt.one);
    final b = EthPrivateKey.fromInt(BigInt.two);
    final wallet = _FixtureWallet(b)..profileOverride = a.address.hex;
    final signer = RepositoryFaucetWalletMessageSigner(
      walletRepository: wallet,
    );
    await expectLater(
      signer.signExactMessage(
        walletAddress: a.address.hex,
        message: 'do not sign',
      ),
      throwsA(isA<FaucetInvalidSignatureError>()),
    );
  });

  test(
    'profile changes after correct credential retrieval do not sign',
    () async {
      final a = EthPrivateKey.fromInt(BigInt.one);
      final b = EthPrivateKey.fromInt(BigInt.two);
      final wallet = _FixtureWallet(a);
      wallet.duringCredentials = () => wallet.profileOverride = b.address.hex;
      final signer = RepositoryFaucetWalletMessageSigner(
        walletRepository: wallet,
      );
      await expectLater(
        signer.signExactMessage(
          walletAddress: a.address.hex,
          message: 'do not sign',
        ),
        throwsA(isA<FaucetInvalidSignatureError>()),
      );
    },
  );
  test(
    'production proof provider rejects a challenge spanning lock and unlock',
    () async {
      final wallet = _FixtureWallet(EthPrivateKey.fromInt(BigInt.one));
      final owner = wallet.key.address.hex;
      final challengeStarted = Completer<void>();
      final response = Completer<http.Response>();
      int requests = 0;
      final client = FaucetClient(
        baseUrl: 'https://faucet.fixture.invalid',
        client: MockClient((req) {
          requests++;
          expect(req.url.path, '/api/v1/wallet/challenge');
          challengeStarted.complete();
          return response.future;
        }),
      );
      final container = ProviderContainer(
        overrides: [
          walletRepositoryProvider.overrideWithValue(wallet),
          walletControllerProvider.overrideWith(
            () => _FixtureWalletController(wallet),
          ),
          faucetClientProvider.overrideWithValue(client),
        ],
      );
      addTearDown(container.dispose);
      final lock = container.read(appLockStateControllerProvider.notifier);
      lock.unlock();
      await container.read(walletControllerProvider.future);
      final service = container.read(faucetWalletProofServiceProvider);
      final pending = service.createProof(owner);
      final rejected = expectLater(
        pending,
        throwsA(isA<FaucetInvalidSignatureError>()),
      );
      await challengeStarted.future;
      lock.lock();
      lock.unlock();
      response.complete(
        http.Response(
          jsonEncode({
            'id': 'mock-lock',
            'address': owner,
            'message': 'never sign',
            'expires_at':
                DateTime.now()
                    .toUtc()
                    .add(const Duration(minutes: 2))
                    .toIso8601String(),
          }),
          201,
        ),
      );
      await rejected;
      expect(wallet.keyReads, 0);
      expect(requests, 1);
      lock.lock();
      await expectLater(
        service.createProof(owner),
        throwsA(isA<FaucetInvalidSignatureError>()),
      );
      expect(requests, 1);
    },
  );

  test('production signer aborts when lock changes during key read', () async {
    final wallet = _FixtureWallet(EthPrivateKey.fromInt(BigInt.one));
    final container = ProviderContainer(
      overrides: [
        walletRepositoryProvider.overrideWithValue(wallet),
        walletControllerProvider.overrideWith(
          () => _FixtureWalletController(wallet),
        ),
        faucetClientProvider.overrideWithValue(
          FaucetClient(
            baseUrl: 'https://faucet.fixture.invalid',
            client: MockClient(
              (_) => throw StateError('No network is authorized'),
            ),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    final lock = container.read(appLockStateControllerProvider.notifier);
    lock.unlock();
    await container.read(walletControllerProvider.future);
    final service = container.read(faucetWalletProofServiceProvider);
    wallet.duringCredentials = () {
      lock.lock();
      lock.unlock();
    };
    await expectLater(
      service.signer.signExactMessage(
        walletAddress: wallet.key.address.hex,
        message: 'do not sign',
      ),
      throwsA(isA<FaucetInvalidSignatureError>()),
    );
    expect(wallet.keyReads, 1);
  });
  test('owner history rejects claims for a different campaign', () async {
    final owner = EthPrivateKey.fromInt(BigInt.one).address.hex;
    var wrongCampaign = false;
    final client = FaucetClient(
      baseUrl: 'https://faucet.fixture.invalid',
      client: MockClient((req) async {
        expect(req.method, 'GET');
        expect(req.url.path, '/api/v1/wallet/campaigns/fixture/claims');
        return http.Response(
          jsonEncode({
            'claims': [
              {
                'claim_id': 'claim_offline',
                'campaign_id': wrongCampaign ? 'other-campaign' : 'fixture',
                'token_id': 'fixture-token',
                'address': owner,
                'amount_wei': '1',
                'status': 'confirmed',
                'created_at': '2026-12-17T00:00:00Z',
                'updated_at': '2026-12-17T00:00:00Z',
              },
            ],
          }),
          200,
        );
      }),
    );
    final proof = FaucetWalletProof(
      walletAddress: owner,
      challengeId: 'offline',
      signature: 'mock',
    );
    expect(
      (await client.ownerCampaignClaims('fixture', proof)).single.campaignId,
      'fixture',
    );
    wrongCampaign = true;
    await expectLater(
      client.ownerCampaignClaims('fixture', proof),
      throwsA(isA<FaucetInvalidResponseError>()),
    );
  });

  test(
    'managed campaign scope checks network and rejects missing owner',
    () async {
      final owner = EthPrivateKey.fromInt(BigInt.one).address.hex;
      var chain = '${AppConfig.current.chainId}';
      var includeOwner = true;
      final client = FaucetClient(
        baseUrl: 'https://faucet.fixture.invalid',
        client: MockClient((req) async {
          final row = _campaign(owner);
          final life = Map<String, dynamic>.from(
            _token(owner, chain: chain)['owner_lifecycle'] as Map,
          );
          life.addAll({
            'state': 'draft',
            'campaign_id': 'offline-campaign',
            'token_resource_version': life['resource_version'],
            'per_claim_wei': '1000000000000000000',
            'budget_wei': '10000000000000000000',
            'campaign_authorized': false,
            'campaign_enabled': false,
            'can_edit_draft': true,
            'can_fund': true,
          });
          row['owner_lifecycle'] = life;
          if (!includeOwner) row.remove('OwnerAddress');
          return http.Response(
            jsonEncode({
              'campaigns': [row],
            }),
            200,
          );
        }),
      );
      final proof = FaucetWalletProof(
        walletAddress: owner,
        challengeId: 'offline',
        signature: 'mock',
      );
      expect(
        (await client.listOwnerCampaigns(proof)).single.ownerLifecycle!.chain,
        chain,
      );
      chain = '1';
      await expectLater(
        client.listOwnerCampaigns(proof),
        throwsFormatException,
      );
      chain = '${AppConfig.current.chainId}';
      includeOwner = false;
      await expectLater(
        client.listOwnerCampaigns(proof),
        throwsFormatException,
      );
    },
  );
}
