import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:scavium_wallet/core/config/app_config.dart';
import 'package:scavium_wallet/core/services/secure_storage_service.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_registration_reverify_service.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_wallet_proof_service.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_client.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_registration_reverify_journal.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_errors.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_models.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_catalog.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_models.dart';

const owner = '0x22D35D752A4204CC58E3FA93E944A8cceD35c310';
const contract = '0x5bD9C106c62c47c19B61613E03E38AB952ef765e';
const registrationId = 'tokreg_existing_6571';
const tokenId = 'sctest-provisional-1';
const amount = '1000000000000000000';
const base = 'https://faucet.testnet.scavium.network';

class _Secure extends SecureStorageService {
  final values = <String, String>{};
  bool failWrite = false;
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> writeAndVerify(String key, String value) async {
    if (failWrite) throw StateError('Mock secure storage unavailable');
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
  }) async {
    expect(walletAddress.toLowerCase(), owner.toLowerCase());
    expect(message, startsWith('challenge-'));
    return '0xTEST_ONLY_SIGNATURE';
  }
}

Map<String, dynamic> registration({
  String status = 'pending',
  String reason = '',
  String id = registrationId,
  String token = tokenId,
  String contractAddress = contract,
  String value = amount,
}) => {
  'id': id,
  'token_id': token,
  'symbol': 'SCPROV1',
  'name': 'SCAVIUM Provisional Test 1',
  'address': contractAddress,
  'token_type': 'erc20',
  'decimals': 18,
  'amount_wei': value,
  'daily_budget_wei': amount,
  'status': status,
  'reason': reason,
  'created_at': '2026-12-14T12:33:56.123Z',
  'updated_at': '2026-12-14T12:33:56.123Z',
};

Map<String, dynamic> oldPostResponse({String status = 'pending'}) => {
  'ID': registrationId,
  'TokenID': tokenId,
  'Status': status,
  'Reason': 'verification_timeout',
};

http.Response challenge(int count) => http.Response(
  jsonEncode({
    'id': 'wch_fresh_$count',
    'address': owner,
    'message': 'challenge-$count',
    'expires_at':
        DateTime.now()
            .toUtc()
            .add(const Duration(minutes: 5))
            .toIso8601String(),
  }),
  201,
);

FaucetOwnerTokenRegistrationRequest originalRequest() =>
    const FaucetOwnerTokenRegistrationRequest(
      ownerAddress: owner,
      tokenId: tokenId,
      symbol: 'SCPROV1',
      name: 'SCAVIUM Provisional Test 1',
      contractAddress: contract,
      decimals: 18,
      claimAmountWei: amount,
      dailyBudgetWei: amount,
    );

FaucetRegistrationReverifyService _service(
  FaucetClient client,
  _Secure storage,
) => FaucetRegistrationReverifyService(
  client: client,
  proof: FaucetWalletProofService(client: client, signer: _Signer()),
  journal: FaucetRegistrationReverifyJournal(storage),
);

void main() {
  test(
    '202 original POST uses Go exported fields; pending is a valid result',
    () async {
      final client = FaucetClient(
        baseUrl: base,
        client: MockClient((req) async {
          expect(req.url.path, '/api/v1/wallet/tokens/register');
          return http.Response(jsonEncode(oldPostResponse()), 202);
        }),
      );
      final response = await client.registerOwnerToken(
        originalRequest(),
        const FaucetWalletProof(
          walletAddress: owner,
          challengeId: 'wch_some',
          signature: '0xTEST',
        ),
      );
      expect(response.status, 'pending');
      expect(response.id, registrationId);
    },
  );

  test(
    '40s registration route budget is separate from other 15s calls',
    () async {
      final client = FaucetClient(
        baseUrl: base,
        timeout: const Duration(milliseconds: 1),
        registrationTimeout: const Duration(milliseconds: 120),
        client: MockClient((req) async {
          await Future<void>.delayed(const Duration(milliseconds: 30));
          return http.Response(jsonEncode(oldPostResponse()), 202);
        }),
      );
      expect(
        (await client.registerOwnerToken(
          originalRequest(),
          const FaucetWalletProof(
            walletAddress: owner,
            challengeId: 'wch_any',
            signature: '0xTEST',
          ),
        )).status,
        'pending',
      );
    },
  );

  test('challenge uses its dedicated 20s budget and fresh response', () async {
    final client = FaucetClient(
      baseUrl: base,
      timeout: const Duration(milliseconds: 1),
      challengeTimeout: const Duration(milliseconds: 120),
      client: MockClient((req) async {
        expect(req.url.path, '/api/v1/wallet/challenge');
        await Future<void>.delayed(const Duration(milliseconds: 30));
        return challenge(1);
      }),
    );
    expect(
      (await client.createChallenge(
        const FaucetChallengeRequest(walletAddress: owner),
      )).challengeId,
      'wch_fresh_1',
    );
  });

  test(
    '6571 lower-case DTO preserves exact economics and rejects bad types',
    () {
      final v = FaucetOwnerRegistrationEntry.fromJson(registration());
      expect(v.canReverify, isTrue);
      expect(v.amountWei, amount);
      expect(v.dailyBudgetWei, amount);
      expect(v.decimals, 18);
      expect(
        () => FaucetOwnerRegistrationEntry.fromJson({
          ...registration(),
          'amount_wei': 1000000000000000000,
        }),
        throwsA(isA<FaucetInvalidResponseError>()),
      );
      expect(
        () => FaucetOwnerRegistrationEntry.fromJson({
          ...registration(),
          'token_type': 'unknown',
        }),
        throwsA(isA<FaucetInvalidResponseError>()),
      );
      expect(
        FaucetOwnerRegistrationEntry.fromJson({...registration()}).sameOriginal(
          FaucetOwnerRegistrationEntry.fromJson(
            registration(status: 'approved', reason: 'verified_owner_onchain'),
          ),
        ),
        isTrue,
      );
    },
  );

  test('6571 strict reverify body and exact INTERNAL ID, HTTP 200', () async {
    final client = FaucetClient(
      baseUrl: base,
      client: MockClient((req) async {
        expect(req.method, 'POST');
        expect(
          req.url.path,
          '/api/v1/wallet/token-registrations/$registrationId/reverify',
        );
        expect(req.url.query, isEmpty);
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        expect(body.keys.toSet(), {
          'owner_address',
          'wallet_challenge_id',
          'wallet_signature',
        });
        expect(body['wallet_challenge_id'], 'wch_fresh');
        return http.Response(
          jsonEncode(
            registration(status: 'approved', reason: 'verified_owner_onchain'),
          ),
          200,
        );
      }),
    );
    final v = await client.reverifyOwnerRegistration(
      registrationId,
      const FaucetWalletProof(
        walletAddress: owner,
        challengeId: 'wch_fresh',
        signature: '0xFRESH',
      ),
    );
    expect(v.status, 'approved');
    expect(v.reason, 'verified_owner_onchain');
    expect(v.amountWei, amount);
  });

  test(
    'reverify rejects token ID as substitute for internal registration ID',
    () async {
      final client = FaucetClient(
        baseUrl: base,
        client: MockClient(
          (_) async => http.Response(
            jsonEncode(
              registration(
                status: 'approved',
                reason: 'verified_owner_onchain',
              ),
            ),
            200,
          ),
        ),
      );
      await expectLater(
        client.reverifyOwnerRegistration(
          tokenId,
          const FaucetWalletProof(
            walletAddress: owner,
            challengeId: 'wch_fresh',
            signature: '0xFRESH',
          ),
        ),
        throwsA(isA<FaucetInvalidResponseError>()),
      );
    },
  );

  test('http 200 malformed/mismatched response remains invalid', () async {
    final client = FaucetClient(
      baseUrl: base,
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({
            ...registration(
              status: 'approved',
              reason: 'verified_owner_onchain',
            ),
            'amount_wei': '2',
          }),
          200,
        ),
      ),
    );
    final v = await client.reverifyOwnerRegistration(
      registrationId,
      const FaucetWalletProof(
        walletAddress: owner,
        challengeId: 'wch_x',
        signature: '0xFRESH',
      ),
    );
    final storage = _Secure();
    final journal = FaucetRegistrationReverifyJournal(storage);
    final intent = FaucetRegistrationReverifyRecord(
      owner: owner.toLowerCase(),
      baseUrl: base,
      chainId: AppConfig.current.chainId,
      original: FaucetOwnerRegistrationEntry.fromJson(registration()),
      preparedUtc: DateTime.now().toUtc(),
    );
    await journal.prepare(intent);
    await expectLater(
      journal.resolve(intent, v),
      throwsA(isA<FaucetInvalidResponseError>()),
    );
    expect(
      (await journal.load(
        owner: owner,
        chain: AppConfig.current.chainId,
        base: base,
      ))!.unresolved,
      isTrue,
    );
  });

  test('explicit 200 approved stores immutable resolved history', () async {
    final storage = _Secure();
    final actions = <String>[];
    var challenges = 0;
    final client = FaucetClient(
      baseUrl: base,
      client: MockClient((req) async {
        actions.add('${req.method} ${req.url.path}');
        if (req.url.path.endsWith('/wallet/challenge')) {
          return challenge(++challenges);
        }
        if (req.method == 'GET') {
          return http.Response(
            jsonEncode({
              'registrations': [registration()],
            }),
            200,
          );
        }
        if (req.method == 'POST' &&
            req.url.path.endsWith('/$registrationId/reverify')) {
          return http.Response(
            jsonEncode(
              registration(
                status: 'approved',
                reason: 'verified_owner_onchain',
              ),
            ),
            200,
          );
        }
        throw StateError('Unexpected endpoint');
      }),
    );
    final repo = _service(client, storage);
    final approved = await repo.reverify(
      owner,
      FaucetOwnerRegistrationEntry.fromJson(registration()),
    );
    expect(approved.status, 'approved');
    expect(challenges, 2);
    expect(actions.where((v) => v.contains('/reverify')).length, 1);
    expect(await _service(client, storage).saved(owner), isNull);
    expect(storage.values.values.single, contains('"resolved_utc"'));
    expect(storage.values.values.single, contains('"prepared_utc"'));
    expect(storage.values.values.single, contains(registrationId));
    await expectLater(
      repo.reverify(
        owner,
        FaucetOwnerRegistrationEntry.fromJson(registration()),
      ),
      throwsA(isA<FaucetException>()),
    );
    expect(actions.where((v) => v.contains('/reverify')).length, 1);
  });

  test(
    'timeout after server commit remains durable; restart GET resolves',
    () async {
      final storage = _Secure();
      var committed = false;
      var challenges = 0;
      var postCount = 0;
      var reads = 0;
      final client = FaucetClient(
        baseUrl: base,
        registrationTimeout: const Duration(milliseconds: 25),
        client: MockClient((req) async {
          if (req.url.path.endsWith('/wallet/challenge')) {
            return challenge(++challenges);
          }
          if (req.method == 'GET' &&
              req.url.path.endsWith('/wallet/token-registrations')) {
            reads++;
            return http.Response(
              jsonEncode({
                'registrations': [
                  registration(
                    status: committed ? 'approved' : 'pending',
                    reason: committed ? 'verified_owner_onchain' : '',
                  ),
                ],
              }),
              200,
            );
          }
          if (req.method == 'POST' &&
              req.url.path.endsWith('/$registrationId/reverify')) {
            postCount++;
            committed = true;
            await Future<void>.delayed(const Duration(milliseconds: 60));
            return http.Response(
              jsonEncode(
                registration(
                  status: 'approved',
                  reason: 'verified_owner_onchain',
                ),
              ),
              200,
            );
          }
          return http.Response('{}', 404);
        }),
      );
      final initial = _service(client, storage);
      await expectLater(
        initial.reverify(
          owner,
          FaucetOwnerRegistrationEntry.fromJson(registration()),
        ),
        throwsA(isA<FaucetTimeoutError>()),
      );
      expect(postCount, 1);
      expect((await initial.saved(owner))!.unresolved, isTrue);
      await expectLater(
        initial.reverify(
          owner,
          FaucetOwnerRegistrationEntry.fromJson(registration()),
        ),
        throwsA(isA<FaucetException>()),
      );
      expect(postCount, 1);
      final afterRestart = _service(client, storage);
      final readOnly = await afterRestart.reconcile(owner);
      expect(readOnly!.status, 'approved');
      expect(reads, 2);
      expect(postCount, 1);
      expect(await afterRestart.saved(owner), isNull);
      expect(challenges, 3); // preflight GET, mutation, recovery GET.
    },
  );

  test('503 and conflict keep journal pending; no automatic retry', () async {
    for (final status in [503, 409]) {
      final storage = _Secure();
      var posts = 0;
      var count = 0;
      final client = FaucetClient(
        baseUrl: base,
        client: MockClient((req) async {
          if (req.url.path.endsWith('/wallet/challenge')) {
            return challenge(++count);
          }
          if (req.method == 'GET') {
            return http.Response(
              jsonEncode({
                'registrations': [registration()],
              }),
              200,
            );
          }
          posts++;
          return http.Response(
            jsonEncode({
              'code':
                  status == 503
                      ? 'owner_catalog_unavailable'
                      : 'resource_conflict',
            }),
            status,
          );
        }),
      );
      final repo = _service(client, storage);
      await expectLater(
        repo.reverify(
          owner,
          FaucetOwnerRegistrationEntry.fromJson(registration()),
        ),
        throwsA(isA<FaucetException>()),
      );
      expect(posts, 1);
      expect(
        (await _service(client, storage).reconcile(owner))!.status,
        'pending',
      );
      expect((await repo.saved(owner))!.unresolved, isTrue);
      expect(posts, 1);
    }
  });

  test(
    'challenge failure before reverify POST closes not-sent journal safely',
    () async {
      final storage = _Secure();
      var challenges = 0;
      var posts = 0;
      final client = FaucetClient(
        baseUrl: base,
        client: MockClient((req) async {
          if (req.url.path.endsWith('/wallet/challenge')) {
            challenges++;
            if (challenges == 2) {
              return http.Response(
                jsonEncode({'code': 'wallet_challenge_unavailable'}),
                503,
              );
            }
            return challenge(challenges);
          }
          if (req.method == 'GET') {
            return http.Response(
              jsonEncode({
                'registrations': [registration()],
              }),
              200,
            );
          }
          posts++;
          return http.Response('{}', 500);
        }),
      );
      final repo = _service(client, storage);
      await expectLater(
        repo.reverify(
          owner,
          FaucetOwnerRegistrationEntry.fromJson(registration()),
        ),
        throwsA(isA<FaucetException>()),
      );
      expect(posts, 0);
      expect(await repo.saved(owner), isNull);
      expect(storage.values.values.single, contains('"resolution":"not_sent"'));
    },
  );

  test(
    'pre-send failure can be re-authorized explicitly without losing history',
    () async {
      final storage = _Secure();
      var challenges = 0;
      var posts = 0;
      var failSecondChallenge = true;
      final client = FaucetClient(
        baseUrl: base,
        client: MockClient((req) async {
          if (req.url.path.endsWith('/wallet/challenge')) {
            challenges++;
            if (challenges == 2 && failSecondChallenge) {
              failSecondChallenge = false;
              return http.Response(
                jsonEncode({'code': 'wallet_challenge_unavailable'}),
                503,
              );
            }
            return challenge(challenges);
          }
          if (req.method == 'GET') {
            return http.Response(
              jsonEncode({
                'registrations': [registration()],
              }),
              200,
            );
          }
          posts++;
          return http.Response(
            jsonEncode(
              registration(
                status: 'approved',
                reason: 'verified_owner_onchain',
              ),
            ),
            200,
          );
        }),
      );
      final repo = _service(client, storage);
      await expectLater(
        repo.reverify(
          owner,
          FaucetOwnerRegistrationEntry.fromJson(registration()),
        ),
        throwsA(isA<FaucetException>()),
      );
      expect(posts, 0);
      expect(await repo.saved(owner), isNull);
      final result = await repo.reverify(
        owner,
        FaucetOwnerRegistrationEntry.fromJson(registration()),
      );
      expect(result.status, 'approved');
      expect(posts, 1);
      expect(storage.values.values.single, contains('"resolution":"not_sent"'));
      expect(storage.values.values.single, contains('"resolution":"approved"'));
      expect(await repo.saved(owner), isNull);
    },
  );

  test('failed encrypted persistence blocks signing and mutation', () async {
    final storage = _Secure()..failWrite = true;
    var challenges = 0;
    var posts = 0;
    final client = FaucetClient(
      baseUrl: base,
      client: MockClient((req) async {
        if (req.url.path.endsWith('/wallet/challenge')) {
          challenges++;
          return challenge(challenges);
        }
        if (req.method == 'GET') {
          return http.Response(
            jsonEncode({
              'registrations': [registration()],
            }),
            200,
          );
        }
        posts++;
        return http.Response('{}', 500);
      }),
    );
    await expectLater(
      _service(
        client,
        storage,
      ).reverify(owner, FaucetOwnerRegistrationEntry.fromJson(registration())),
      throwsA(isA<StateError>()),
    );
    expect(challenges, 1); // Only the read-only authenticated preflight.
    expect(posts, 0);
  });

  test('scope/account switch before mutation blocks sending', () async {
    final storage = _Secure();
    var calls = 0;
    final client = FaucetClient(
      baseUrl: base,
      client: MockClient((req) async {
        if (req.url.path.endsWith('/wallet/challenge')) {
          return challenge(++calls);
        }
        if (req.method == 'GET') {
          return http.Response(
            jsonEncode({
              'registrations': [registration()],
            }),
            200,
          );
        }
        throw StateError('Mutation should not be submitted');
      }),
    );
    var checks = 0;
    await expectLater(
      _service(client, storage).reverify(
        owner,
        FaucetOwnerRegistrationEntry.fromJson(registration()),
        assertCurrent: () {
          if (++checks > 2) throw const FaucetException('Account changed');
        },
      ),
      throwsA(isA<FaucetException>()),
    );
    expect(await _service(client, storage).saved(owner), isNull);
    expect(calls, 1); // Read-only preflight only.
  });

  test('fresh GET mismatch/approved state prevents extra mutation', () async {
    var count = 0;
    final client = FaucetClient(
      baseUrl: base,
      client: MockClient((req) async {
        if (req.url.path.endsWith('/wallet/challenge')) {
          return challenge(++count);
        }
        if (req.method == 'GET') {
          return http.Response(
            jsonEncode({
              'registrations': [
                registration(
                  status: 'approved',
                  reason: 'verified_owner_onchain',
                ),
              ],
            }),
            200,
          );
        }
        throw StateError('No mutation allowed');
      }),
    );
    final storage = _Secure();
    await expectLater(
      _service(
        client,
        storage,
      ).reverify(owner, FaucetOwnerRegistrationEntry.fromJson(registration())),
      throwsA(isA<FaucetException>()),
    );
    expect(await _service(client, storage).saved(owner), isNull);
  });
}
