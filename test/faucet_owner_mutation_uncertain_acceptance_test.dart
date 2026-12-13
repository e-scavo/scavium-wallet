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
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_mutation.dart';

const _owner = '0x22D35D752A4204CC58E3FA93E944A8cceD35c310';
const _other = '0x3c6Ac9a74F72b467b5CAB7c8c81a6Dba6B102a9E';
final _base = AppConfig.current.faucetBaseUrl;
final _chain = AppConfig.current.chainId;

class _Disk extends SecureStorageService {
  final Map<String, String> data = {};
  bool denyDelete = false;

  @override
  Future<String?> read(String key) async => data[key];

  @override
  Future<void> writeAndVerify(String key, String value) async {
    data[key] = value;
    if (data[key] != value) throw StateError('Secure write failed');
  }

  @override
  Future<void> delete(String key) async {
    if (denyDelete) throw StateError('Simulated secure delete failure');
    data.remove(key);
  }
}

class _Signer implements FaucetWalletMessageSigner {
  @override
  Future<String> signExactMessage({
    required String walletAddress,
    required String message,
  }) async => 'fake-test-only-signature';
}

class _ChangingSigner implements FaucetWalletMessageSigner {
  final void Function() onSign;
  _ChangingSigner(this.onSign);
  @override
  Future<String> signExactMessage({
    required String walletAddress,
    required String message,
  }) async {
    onSign();
    return 'fake-test-only-signature';
  }
}

FaucetOwnerCatalogRepository _repo(_Server server, _Disk disk) {
  final client = FaucetClient(
    client: MockClient(server.handle),
    baseUrl: _base,
    timeout: const Duration(milliseconds: 200),
  );
  return FaucetOwnerCatalogRepository(
    client: client,
    proofService: FaucetWalletProofService(client: client, signer: _Signer()),
    journal: FaucetOwnerMutationJournal(disk),
  );
}

class _Server {
  final List<Map<String, dynamic>> received = [];
  final List<String> methods = [];
  int challengeCount = 0;
  int applied = 0;
  bool responseLost = true;
  bool networkDrop = false;
  bool altered = false;
  bool failReplayConflict = false;

  Future<http.Response> handle(http.Request request) async {
    methods.add(request.method);
    if (request.url.path == '/api/v1/wallet/challenge') {
      challengeCount++;
      return http.Response(
        jsonEncode({
          'id': 'ch-$challengeCount',
          'address': _owner,
          'message': 'sign exactly challenge $challengeCount',
          'expires_at':
              DateTime.now()
                  .toUtc()
                  .add(const Duration(minutes: 5))
                  .toIso8601String(),
        }),
        201,
      );
    }
    if (request.method != 'POST' && request.method != 'PUT') {
      return http.Response('{}', 404);
    }
    final body = jsonDecode(request.body) as Map<String, dynamic>;
    received.add(body);
    if (received.length == 1) {
      applied++;
      if (networkDrop) {
        throw http.ClientException('Simulated response connection loss');
      }
      if (responseLost) {
        // The server already committed; the response arrives after the client
        // deadline. This is not an unsuccessful mutation.
        await Future<void>.delayed(const Duration(milliseconds: 600));
      }
      return http.Response(
        jsonEncode({'status': 'ok', 'replayed': false}),
        200,
      );
    }
    if (failReplayConflict) {
      return http.Response(jsonEncode({'code': 'owner_catalog_conflict'}), 409);
    }
    if (received.length > 2) throw StateError('Unexpected third mutation');
    return http.Response(jsonEncode({'status': 'ok', 'replayed': true}), 200);
  }
}

FaucetOwnerMutationIntent _intent(String action) => switch (action) {
  'token' => FaucetOwnerMutationIntent.token(
    baseUrl: _base,
    owner: _owner,
    chain: _chain,
    tokenId: 'sctest1',
    description: 'Recovery audit with lost HTTP response',
  ),
  'invite-create' => FaucetOwnerMutationIntent.invitation(
    baseUrl: _base,
    owner: _owner,
    chain: _chain,
    campaignId: 'sctest1-accept-invite-1',
    code: newOwnerInvitationCode(),
    disable: false,
    maxUses: 1,
  ),
  'invite-disable' => FaucetOwnerMutationIntent.invitation(
    baseUrl: _base,
    owner: _owner,
    chain: _chain,
    campaignId: 'sctest1-accept-invite-1',
    code: newOwnerInvitationCode(),
    disable: true,
  ),
  'allow-add' => FaucetOwnerMutationIntent.allowlist(
    baseUrl: _base,
    owner: _owner,
    chain: _chain,
    campaignId: 'sctest1-accept-allowlist-1',
    address: _other,
    remove: false,
    note: 'Recovery audit',
  ),
  'allow-remove' => FaucetOwnerMutationIntent.allowlist(
    baseUrl: _base,
    owner: _owner,
    chain: _chain,
    campaignId: 'sctest1-accept-allowlist-1',
    address: _other,
    remove: true,
  ),
  _ => throw ArgumentError(action),
};

void main() {
  for (final kind in [
    'token',
    'invite-create',
    'invite-disable',
    'allow-add',
    'allow-remove',
  ]) {
    test(
      '$kind: commit then HTTP timeout, restart, exact idempotent retry',
      () async {
        final storage = _Disk();
        final server = _Server();
        final repository = _repo(server, storage);
        final original = _intent(kind);
        await expectLater(
          repository.submit(original),
          throwsA(isA<FaucetTimeoutError>()),
        );
        expect(server.applied, 1);
        expect(server.received, hasLength(1));
        expect(server.challengeCount, 1);
        expect((await repository.unresolved(_owner))?.digest, original.digest);
        expect(
          await repository.journal.load(
            owner: _other,
            chain: _chain,
            base: _base,
          ),
          isNull,
        );
        expect(
          await repository.journal.load(
            owner: _owner,
            chain: _chain + 1,
            base: _base,
          ),
          isNull,
        );

        // A replacement operation is blocked before challenge and HTTP send.
        final replacement = _intent(kind);
        await expectLater(
          repository.submit(replacement),
          throwsA(isA<FaucetException>()),
        );
        expect(server.received, hasLength(1));
        expect(server.challengeCount, 1);

        // Fresh Dart repository and journal model the Wallet restart.
        final restarted = _repo(server, storage);
        final pending = await restarted.unresolved(_owner);
        expect(pending, isNotNull);
        expect(pending!.digest, original.digest);
        expect(pending.requestKey, original.requestKey);
        expect(pending.payload, original.payload);
        final result = await restarted.retrySaved(_owner);
        expect(result.replayed, true);
        expect(server.applied, 1); // No second side effect.
        expect(server.received, hasLength(2));
        expect(server.challengeCount, 2);
        expect(server.received[0]['request_key'], original.requestKey);
        expect(server.received[1]['request_key'], original.requestKey);
        for (final entry in original.payload.entries) {
          expect(server.received[0][entry.key], entry.value);
          expect(server.received[1][entry.key], entry.value);
        }
        expect(
          server.received[0]['wallet_challenge_id'],
          isNot(server.received[1]['wallet_challenge_id']),
        );
        expect(await restarted.unresolved(_owner), isNull);
      },
    );
  }

  test(
    'a connection drop after commit preserves intent until replay',
    () async {
      final disk = _Disk();
      final server = _Server()..networkDrop = true;
      final repo = _repo(server, disk);
      final original = _intent('allow-add');
      await expectLater(
        repo.submit(original),
        throwsA(isA<FaucetNetworkError>()),
      );
      expect((await repo.unresolved(_owner))!.digest, original.digest);
      final result = await _repo(server, disk).retrySaved(_owner);
      expect(result.replayed, true);
      expect(server.applied, 1);
      expect(await repo.unresolved(_owner), isNull);
    },
  );

  test(
    'secure deletion fails after valid ACK: replay completes cleanly',
    () async {
      final disk = _Disk()..denyDelete = true;
      final server = _Server()..responseLost = false;
      final repo = _repo(server, disk);
      final original = _intent('invite-create');
      await expectLater(repo.submit(original), throwsA(isA<StateError>()));
      expect((await repo.unresolved(_owner))!.digest, original.digest);
      disk.denyDelete = false;
      final result = await _repo(server, disk).retrySaved(_owner);
      expect(result.replayed, true);
      expect(server.applied, 1);
      expect(await repo.unresolved(_owner), isNull);
    },
  );

  test(
    'changed server state causes 409 and keeps original intent blocked',
    () async {
      final disk = _Disk();
      final server = _Server()..failReplayConflict = true;
      final repo = _repo(server, disk);
      final original = _intent('token');
      await expectLater(
        repo.submit(original),
        throwsA(isA<FaucetTimeoutError>()),
      );
      await expectLater(
        _repo(server, disk).retrySaved(_owner),
        throwsA(isA<FaucetException>()),
      );
      expect((await repo.unresolved(_owner))!.requestKey, original.requestKey);
      expect(server.applied, 1);
    },
  );

  test(
    'challenge failure after persisted intent is recoverable without a mutation',
    () async {
      final disk = _Disk();
      final server = _Server()..responseLost = false;
      int challengeCount = 0;
      final client = FaucetClient(
        baseUrl: _base,
        client: MockClient((req) async {
          if (req.url.path.endsWith('/wallet/challenge') &&
              challengeCount++ == 0) {
            return http.Response('{"code":"owner_catalog_unavailable"}', 503);
          }
          return server.handle(req);
        }),
      );
      final repo = FaucetOwnerCatalogRepository(
        client: client,
        proofService: FaucetWalletProofService(
          client: client,
          signer: _Signer(),
        ),
        journal: FaucetOwnerMutationJournal(disk),
      );
      final original = _intent('allow-remove');
      await expectLater(repo.submit(original), throwsA(isA<FaucetException>()));
      expect(server.applied, 0);
      expect((await repo.unresolved(_owner))?.digest, original.digest);
      final retry = await repo.retrySaved(_owner);
      expect(retry.replayed, false);
      expect(server.applied, 1);
      expect(server.received.single['request_key'], original.requestKey);
      expect(await repo.unresolved(_owner), isNull);
    },
  );

  test(
    'active owner changes after signing: no mutation sent; same intent survives',
    () async {
      final disk = _Disk();
      final server = _Server()..responseLost = false;
      bool ownerChanged = false;
      final client = FaucetClient(
        baseUrl: _base,
        client: MockClient(server.handle),
      );
      final repo = FaucetOwnerCatalogRepository(
        client: client,
        proofService: FaucetWalletProofService(
          client: client,
          signer: _ChangingSigner(() => ownerChanged = true),
        ),
        journal: FaucetOwnerMutationJournal(disk),
      );
      final original = _intent('token');
      void checkOwner() {
        if (ownerChanged) throw const FaucetException('Active owner changed');
      }

      await expectLater(
        repo.submit(original, assertCurrent: checkOwner),
        throwsA(isA<FaucetException>()),
      );
      expect(server.applied, 0);
      expect(server.received, isEmpty);
      expect((await repo.unresolved(_owner))?.digest, original.digest);
      final retry = await _repo(server, disk).retrySaved(_owner);
      expect(retry.replayed, false);
      expect(server.applied, 1);
      expect(await repo.unresolved(_owner), isNull);
    },
  );
}
