import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:scavium_wallet/core/services/secure_storage_service.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_intent_service_6572.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_wallet_proof_service.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_client.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_intent_journal_6572.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_intent_6572.dart';
import 'package:web3dart/crypto.dart';
import 'package:web3dart/web3dart.dart';

// Synthetic fixture only. Every HTTP request is intercepted by MockClient.
class _Memory extends SecureStorageService {
  final values = <String, String>{};
  bool fail = false;
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> writeAndVerify(String key, String value) async {
    if (fail) throw StateError('Storage unavailable');
    values[key] = value;
  }
}

class _Signer implements FaucetWalletMessageSigner {
  int specific = 0;
  final key = EthPrivateKey.fromHex('1'.padLeft(64, '0'));
  @override
  Future<String> signExactMessage({
    required String walletAddress,
    required String message,
  }) async {
    expect(walletAddress, key.address.hex.toLowerCase());
    if (message.startsWith('SCAVIUM Faucet owner intent v6572')) specific++;
    return bytesToHex(
      key.signPersonalMessageToUint8List(
        Uint8List.fromList(utf8.encode(message)),
      ),
      include0x: true,
    );
  }
}

class _Fixture {
  final fixtures = object6572(
    jsonDecode(
      File(
        'docs/faucet6572_contract/SCAVIUM_Faucet_Impl26_FIXTURES_OWNER_ECONOMICO_Corte6572.json',
      ).readAsStringSync(),
    ),
  );
  final storage = _Memory();
  final signer = _Signer();
  late final FaucetIntentJournal6572 journal = FaucetIntentJournal6572(storage);
  late final OwnerIntent6572 intent = OwnerIntent6572.fromJson(
    challenge('token_enable_verified')['intent'],
  );
  late final FaucetClient client = FaucetClient(
    baseUrl: intent['audience'],
    client: MockClient(_handle),
  );
  late final FaucetIntentService6572 service = FaucetIntentService6572(
    client,
    FaucetWalletProofService(client: client, signer: signer),
    journal,
  );
  int generic = 0, issues = 0, mutations = 0, reads = 0;
  bool committed = false,
      loseMutation = false,
      loseIssuance = false,
      expire = false,
      invalidFence = false,
      corruptEcho = false;
  Map<String, dynamic> challenge(String name) => Map.of(
    object6572(
      object6572(object6572(fixtures['intent_vectors'])[name])['challenge'],
    ),
  );
  Map<String, dynamic> body(String name) => Map.of(
    object6572(object6572(object6572(fixtures['http_cases'])[name])['body']),
  );
  Future<List<OwnerIntentRecord6572>> saved() =>
      service.saved(intent['owner_address']);
  http.Response ok(Map<String, dynamic> json, int code) => http.Response(
    jsonEncode(json),
    code,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
  Future<http.Response> _handle(http.Request req) async {
    if (req.url.path == '/api/v1/config') {
      return ok(body('config_managed'), 200);
    }
    if (req.url.path == '/api/v1/wallet/challenge') {
      generic++;
      return ok({
        'id': 'wch_fixture_$generic',
        'address': intent['owner_address'],
        'message': 'fixture identity $generic',
        'expires_at':
            DateTime.now()
                .toUtc()
                .add(const Duration(minutes: 2))
                .toIso8601String(),
      }, 201);
    }
    if (req.url.path == '/api/v1/wallet/intent-challenge') {
      issues++;
      final posted = object6572(jsonDecode(req.body));
      expect(posted['intent'], intent.fields);
      expect((await saved()).single.phase, 'preparing');
      if (loseIssuance && issues == 1) {
        throw http.ClientException('simulated lost issuance');
      }
      final ch = challenge(
        issues == 1 ? 'token_enable_verified' : 'token_enable_reissued',
      );
      final now = DateTime.now().toUtc();
      String canonical(DateTime d) => d
          .toIso8601String()
          .replaceFirst(RegExp(r'0+Z$'), 'Z')
          .replaceFirst('.Z', 'Z');
      final issued = canonical(now),
          expires = canonical(now.add(const Duration(seconds: 120)));
      ch['message'] = (ch['message'] as String)
          .replaceAll(ch['issued_at'] as String, issued)
          .replaceAll(ch['expires_at'] as String, expires);
      ch['issued_at'] = issued;
      ch['expires_at'] = expires;
      if (invalidFence && issues > 1) ch['previous_generation_fenced'] = false;
      if (corruptEcho) {
        ch['intent'] = {
          ...object6572(ch['intent']),
          'resource_id': 'other-token',
        };
      }
      return ok(ch, 201);
    }
    if (req.url.path == intent.path) {
      mutations++;
      final row = (await saved()).single;
      expect(row.phase, 'submitting');
      expect(
        object6572(jsonDecode(req.body))['request_key'],
        intent['request_key'],
      );
      expect(signer.specific, mutations);
      if (loseMutation && mutations == 1) {
        committed = !expire;
        throw http.ClientException('simulated lost mutation');
      }
      committed = true;
      final result = body('mutation_token_enable_verified');
      result['attempt_generation'] = '$issues';
      return ok(result, 200);
    }
    if (req.url.path == '/api/v1/wallet/operations/${intent['request_key']}') {
      reads++;
      return ok(
        body(
          committed
              ? 'recovery_committed_token_enable'
              : expire
              ? 'recovery_expired'
              : 'recovery_issued',
        ),
        200,
      );
    }
    fail('Unexpected HTTP path: ${req.url.path}');
  }

  Future<Map<String, dynamic>?> submit({
    bool consent = true,
    OwnerIntentRecord6572? recovery,
  }) => service.submit(
    intent,
    confirm: (_) async => consent,
    assertCurrent: () {},
    recovery: recovery,
  );
}

void main() {
  test(
    'journal before issuance and specific consent, one mutation, receipt validated',
    () async {
      final f = _Fixture();
      expect(await f.submit(), isNotNull);
      expect(f.mutations, 1);
      expect(f.issues, 1);
      expect(f.signer.specific, 1);
      expect((await f.saved()).single.phase, 'committed');
    },
  );
  test('decline consent never sends mutation or specific signature', () async {
    final f = _Fixture();
    expect(await f.submit(consent: false), isNull);
    expect(f.mutations, 0);
    expect(f.signer.specific, 0);
    expect((await f.saved()).single.phase, 'issued');
  });
  test('lost commit response recovered by receipt without resend', () async {
    final f = _Fixture()..loseMutation = true;
    await expectLater(f.submit(), throwsA(anything));
    final row = (await f.saved()).single;
    expect(row.phase, 'submitting');
    final r = await f.service.recover(row, assertCurrent: () {});
    expect(r['status'], 'committed');
    expect(f.mutations, 1);
    expect(f.issues, 1);
    expect((await f.saved()).single.phase, 'committed');
  });
  test(
    'expired attempt requires explicit new fence for same key and payload',
    () async {
      final f =
          _Fixture()
            ..loseMutation = true
            ..expire = true;
      await expectLater(f.submit(), throwsA(anything));
      final row = (await f.saved()).single;
      expect(await f.submit(recovery: row), isNotNull);
      expect(f.issues, 2);
      expect(f.mutations, 2);
      expect((await f.saved()).single.generation, '2');
      expect((await f.saved()).single.history.single['generation'], '1');
    },
  );
  test('invalid fence blocks replacement signature and mutation', () async {
    final f =
        _Fixture()
          ..loseMutation = true
          ..expire = true
          ..invalidFence = true;
    await expectLater(f.submit(), throwsA(anything));
    final row = (await f.saved()).single;
    await expectLater(f.submit(recovery: row), throwsA(anything));
    expect(f.issues, 2);
    expect(f.mutations, 1);
    expect(f.signer.specific, 1);
  });
  test('lost issuance, active attempt blocks replacement', () async {
    final f = _Fixture()..loseIssuance = true;
    await expectLater(f.submit(), throwsA(anything));
    final row = (await f.saved()).single;
    expect(row.phase, 'preparing');
    await expectLater(f.submit(recovery: row), throwsA(anything));
    expect(f.issues, 1);
    expect(f.mutations, 0);
    expect(f.signer.specific, 0);
  });
  test('server substituted intention is never specifically signed', () async {
    final f = _Fixture()..corruptEcho = true;
    await expectLater(f.submit(), throwsA(anything));
    expect(f.mutations, 0);
    expect(f.signer.specific, 0);
  });
  test('secure journal failure prevents issuing an intention', () async {
    final f = _Fixture();
    f.storage.fail = true;
    await expectLater(f.submit(), throwsA(anything));
    expect(f.issues, 0);
    expect(f.mutations, 0);
    expect(f.signer.specific, 0);
  });
}
