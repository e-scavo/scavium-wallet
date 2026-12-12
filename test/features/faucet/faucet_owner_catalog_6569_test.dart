import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:scavium_wallet/core/config/app_config.dart';
import 'package:scavium_wallet/core/services/secure_storage_service.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_owner_catalog_repository.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_wallet_proof_service.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_client.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_owner_mutation_journal.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_errors.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_catalog.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_mutation.dart';

const owner = '0x22D35D752A4204CC58E3FA93E944A8cceD35c310';
const otherOwner = '0x3c6Ac9a74F72b467b5CAB7c8c81a6Dba6B102a9E';
const tokenContract = '0xE8169c2f1285302629a0a99cB852a9f9829047E9';
final base = AppConfig.current.faucetBaseUrl;
final chain = AppConfig.current.chainId;

class _Storage extends SecureStorageService {
  final values = <String, String>{};
  bool failWrite = false;
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> writeAndVerify(String key, String value) async {
    if (failWrite) throw StateError('Mock secure store unavailable');
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    values.remove(key);
  }
}

class _Signer implements FaucetWalletMessageSigner {
  @override
  Future<String> signExactMessage({
    required String walletAddress,
    required String message,
  }) async => 'test-only-fake-signature';
}

Map<String, dynamic> token({
  String state = 'provisional',
  bool published = true,
  bool distributable = false,
}) => {
  'id': 'sctest1',
  'symbol': 'SCTEST1',
  'name': 'Pilot',
  'type': 'erc20',
  'address': tokenContract,
  'decimals': 18,
  'amount_wei': '1000000000000000000',
  'published': published,
  'curation_status': state,
  'distribution_enabled': distributable,
  'description': 'Testnet pilot',
  'website': '',
};

Map<String, dynamic> campaign() => {
  'id': 'sctest1-pilot-1',
  'token_id': 'sctest1',
  'name': 'Pilot',
  'amount_wei': '1000000000000000000',
  'public_eligible_now': true,
  'reason': 'eligible',
  'live_admission_required': true,
};

void main() {
  test('catalog 6569 distinguishes publication and distribution', () {
    final t = FaucetCatalogToken.fromJson(token());
    expect(t.published, isTrue);
    expect(t.distributionEnabled, isFalse);
    expect(t.curationStatus, 'provisional');
    final c = FaucetCatalogCampaign.fromJson(campaign());
    expect(c.amountWei, '1000000000000000000');
    expect(c.publicEligibleNow, isTrue);
  });

  test('catalog rejects invalid status, wei and identity', () {
    expect(
      () => FaucetCatalogToken.fromJson(token(state: 'approved')),
      throwsA(isA<FaucetInvalidResponseError>()),
    );
    expect(
      () => FaucetCatalogToken.fromJson({...token(), 'amount_wei': 1e18}),
      throwsA(isA<FaucetInvalidResponseError>()),
    );
    expect(
      () => FaucetCatalogCampaign.fromJson({
        ...campaign(),
        'token_id': 'bad token',
      }),
      throwsA(isA<FaucetInvalidResponseError>()),
    );
  });

  test('public catalogs use only GET and enforce pair identity', () async {
    final seen = <http.Request>[];
    final client = FaucetClient(
      baseUrl: base,
      client: MockClient((req) async {
        seen.add(req);
        if (req.url.path.endsWith('/tokens')) {
          return http.Response(
            jsonEncode({
              'tokens': [token()],
            }),
            200,
          );
        }
        return http.Response(
          jsonEncode({
            'campaigns': [campaign()],
          }),
          200,
        );
      }),
    );
    final tokens = await client.catalogTokens();
    final campaigns = await client.catalogCampaigns('sctest1', address: owner);
    expect(tokens.single.curationStatus, 'provisional');
    expect(campaigns.single.id, 'sctest1-pilot-1');
    expect(seen, hasLength(2));
    expect(seen.every((r) => r.method == 'GET'), isTrue);
    expect(seen.last.url.queryParameters['address'], owner);
    expect(seen.last.url.queryParameters['token_id'], 'sctest1');
    expect(
      seen.last.url.queryParameters.containsKey('wallet_signature'),
      isFalse,
    );
  });

  test(
    'owner catalogs each consume a fresh proof and respect pagination',
    () async {
      int challenge = 0;
      final seen = <http.Request>[];
      final client = FaucetClient(
        baseUrl: base,
        client: MockClient((req) async {
          seen.add(req);
          if (req.url.path.endsWith('/wallet/challenge')) {
            challenge++;
            return http.Response(
              jsonEncode({
                'id': 'ch-$challenge',
                'address': owner,
                'message': 'sign this',
                'expires_at':
                    DateTime.now()
                        .toUtc()
                        .add(const Duration(minutes: 5))
                        .toIso8601String(),
              }),
              201,
            );
          }
          if (req.url.path.endsWith('/wallet/tokens')) {
            return http.Response(
              jsonEncode({
                'tokens': [token()],
              }),
              200,
            );
          }
          return http.Response(
            jsonEncode({
              'registrations': [
                {
                  'id': 'registration-1',
                  'token_id': 'sctest1',
                  'symbol': 'SCTEST1',
                  'name': 'Pilot',
                  'address': tokenContract,
                  'status': 'approved',
                  'created_at': '2026-12-12T12:00:00Z',
                  'updated_at': '2026-12-12T12:00:00Z',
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
          signer: _Signer(),
        ),
        journal: FaucetOwnerMutationJournal(_Storage()),
      );
      expect((await repo.myTokens(owner)).single.id, 'sctest1');
      expect((await repo.myRegistrations(owner)).single.tokenId, 'sctest1');
      expect(challenge, 2);
      final gets = seen.where((r) => r.method == 'GET').toList();
      expect(gets, hasLength(2));
      expect(gets[0].url.queryParameters['wallet_challenge_id'], 'ch-1');
      expect(gets[1].url.queryParameters['wallet_challenge_id'], 'ch-2');
    },
  );

  test('mutation request validates endpoints, secrets and exact payload', () {
    final intent = FaucetOwnerMutationIntent.invitation(
      baseUrl: base,
      owner: owner,
      chain: chain,
      campaignId: 'sctest1-pilot-1',
      code: newOwnerInvitationCode(),
      maxUses: 2,
      disable: false,
    );
    expect(
      FaucetOwnerMutationIntent.fromJson(intent.toJson()).digest,
      intent.digest,
    );
    expect(
      () => FaucetOwnerMutationIntent.fromJson({
        ...intent.toJson(),
        'payload': {...intent.payload, 'max_uses': 3},
      }),
      throwsA(isA<FormatException>()),
    );
    expect(
      () => FaucetOwnerMutationIntent.token(
        baseUrl: base,
        owner: owner,
        chain: chain,
        tokenId: 'sctest1',
        website: 'http://example.org',
      ),
      throwsA(isA<FaucetException>()),
    );
  });

  test(
    'unknown outcome survives restart; exact retry uses same key and payload',
    () async {
      final storage = _Storage();
      final journal = FaucetOwnerMutationJournal(storage);
      int status = 503;
      int challenges = 0;
      final sent = <Map<String, dynamic>>[];
      final client = FaucetClient(
        baseUrl: base,
        client: MockClient((req) async {
          if (req.url.path.endsWith('/wallet/challenge')) {
            challenges++;
            return http.Response(
              jsonEncode({
                'id': 'ch-$challenges',
                'address': owner,
                'message': 'exact owner challenge',
                'expires_at':
                    DateTime.now()
                        .toUtc()
                        .add(const Duration(minutes: 5))
                        .toIso8601String(),
              }),
              201,
            );
          }
          if (req.url.path.endsWith('/tokens/sctest1')) {
            sent.add(jsonDecode(req.body) as Map<String, dynamic>);
            if (status == 503) {
              return http.Response(
                jsonEncode({'code': 'owner_catalog_unavailable'}),
                status,
              );
            }
            return http.Response(
              jsonEncode({'status': 'ok', 'replayed': true}),
              200,
            );
          }
          return http.Response('{}', 404);
        }),
      );
      final repo = FaucetOwnerCatalogRepository(
        client: client,
        proofService: FaucetWalletProofService(
          client: client,
          signer: _Signer(),
        ),
        journal: journal,
      );
      final intent = FaucetOwnerMutationIntent.token(
        baseUrl: base,
        owner: owner,
        chain: chain,
        tokenId: 'sctest1',
        description: 'Updated',
      );
      await expectLater(repo.submit(intent), throwsA(isA<FaucetException>()));
      expect((await repo.unresolved(owner))!.digest, intent.digest);
      expect(sent, hasLength(1));

      final different = FaucetOwnerMutationIntent.token(
        baseUrl: base,
        owner: owner,
        chain: chain,
        tokenId: 'sctest1',
        description: 'Different',
      );
      await expectLater(
        repo.submit(different),
        throwsA(isA<FaucetException>()),
      );
      expect(sent, hasLength(1)); // No second mutation or challenge was sent.

      status = 200;
      final afterRestart = FaucetOwnerCatalogRepository(
        client: client,
        proofService: FaucetWalletProofService(
          client: client,
          signer: _Signer(),
        ),
        journal: FaucetOwnerMutationJournal(storage),
      );
      final result = await afterRestart.retrySaved(owner);
      expect(result.replayed, isTrue);
      expect(challenges, 2);
      expect(sent, hasLength(2));
      expect(sent.first['request_key'], sent.last['request_key']);
      expect(sent.first['description'], sent.last['description']);
      expect(
        sent.first['wallet_challenge_id'],
        isNot(sent.last['wallet_challenge_id']),
      );
      expect(await afterRestart.unresolved(owner), isNull);
    },
  );

  test(
    'journal is isolated by owner and rejects corrupted persisted scope',
    () async {
      final storage = _Storage();
      final journal = FaucetOwnerMutationJournal(storage);
      final intent = FaucetOwnerMutationIntent.allowlist(
        baseUrl: base,
        owner: owner,
        chain: chain,
        campaignId: 'sctest1-pilot-1',
        address: otherOwner,
        remove: false,
        note: 'Owner only',
      );
      await journal.prepare(intent);
      expect(
        (await journal.load(owner: owner, chain: chain, base: base))!.digest,
        intent.digest,
      );
      expect(
        await journal.load(owner: otherOwner, chain: chain, base: base),
        isNull,
      );
      final storageKey = storage.values.keys.single;
      final data =
          jsonDecode(storage.values[storageKey]!) as Map<String, dynamic>;
      data['owner_address'] = otherOwner;
      storage.values[storageKey] = jsonEncode(data);
      await expectLater(
        journal.load(owner: owner, chain: chain, base: base),
        throwsA(isA<FormatException>()),
      );
    },
  );

  test(
    'malformed mutation acknowledgement preserves durable uncertainty',
    () async {
      final storage = _Storage();
      final client = FaucetClient(
        baseUrl: base,
        client: MockClient((req) async {
          if (req.url.path.endsWith('/wallet/challenge')) {
            return http.Response(
              jsonEncode({
                'id': 'ch-any',
                'address': owner,
                'message': 'sign',
                'expires_at':
                    DateTime.now()
                        .toUtc()
                        .add(const Duration(minutes: 5))
                        .toIso8601String(),
              }),
              201,
            );
          }
          return http.Response(
            jsonEncode({'status': 'ok', 'replayed': 'not-bool'}),
            200,
          );
        }),
      );
      final repo = FaucetOwnerCatalogRepository(
        client: client,
        proofService: FaucetWalletProofService(
          client: client,
          signer: _Signer(),
        ),
        journal: FaucetOwnerMutationJournal(storage),
      );
      final intent = FaucetOwnerMutationIntent.token(
        baseUrl: base,
        owner: owner,
        chain: chain,
        tokenId: 'sctest1',
        description: 'safe description',
      );
      await expectLater(
        repo.submit(intent),
        throwsA(isA<FaucetInvalidResponseError>()),
      );
      expect((await repo.unresolved(owner))!.digest, intent.digest);
    },
  );

  test('failure to persist prevents any challenge or mutation', () async {
    final storage = _Storage()..failWrite = true;
    int hits = 0;
    final client = FaucetClient(
      baseUrl: base,
      client: MockClient((req) async {
        hits++;
        return http.Response('{}', 500);
      }),
    );
    final repo = FaucetOwnerCatalogRepository(
      client: client,
      proofService: FaucetWalletProofService(client: client, signer: _Signer()),
      journal: FaucetOwnerMutationJournal(storage),
    );
    await expectLater(
      repo.submit(
        FaucetOwnerMutationIntent.allowlist(
          baseUrl: base,
          owner: owner,
          chain: chain,
          campaignId: 'sctest1-pilot-1',
          address: otherOwner,
          remove: false,
          note: 'Pilot',
        ),
      ),
      throwsA(isA<StateError>()),
    );
    expect(hits, 0);
  });
}
