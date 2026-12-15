import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_intent_6572.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_models.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_catalog.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_models.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_campaign_funding.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_policy_6564.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_intent_journal_6572.dart';
import 'package:web3dart/crypto.dart';

void main() {
  final fixtures = object6572(
    jsonDecode(
      File(
        'docs/faucet6572_contract/SCAVIUM_Faucet_Impl26_FIXTURES_OWNER_ECONOMICO_Corte6572.json',
      ).readAsStringSync(),
    ),
  );
  final vectors = object6572(fixtures['intent_vectors']);
  final cases = object6572(fixtures['http_cases']);
  Map<String, dynamic> body(String name) =>
      object6572(object6572(cases[name])['body']);
  for (final entry in vectors.entries) {
    test('6572 LP1 and EIP-191 normative ${entry.key}', () async {
      final v = object6572(entry.value);
      final raw = object6572(v['challenge']);
      final intent = OwnerIntent6572.fromJson(raw['intent']);
      expect(bytesToHex(intent.bytes()), v['canonical_intent_hex']);
      expect(
        bytesToHex(intent.bytes(request: true)),
        v['canonical_request_hex'],
      );
      expect(await intent.digest(), raw['intent_sha256']);
      expect(await intent.digest(request: true), raw['request_sha256']);
      final generation = BigInt.parse(raw['attempt_generation'] as String);
      final now = DateTime.parse(
        raw['issued_at'] as String,
      ).add(const Duration(seconds: 1));
      final challenge = await OwnerIntentChallenge6572.verify(
        raw,
        intent,
        now: now,
        previousGeneration:
            generation > BigInt.one ? generation - BigInt.one : null,
      );
      final message = utf8.encode(challenge.message);
      final digest = keccak256(
        Uint8List.fromList([
          ...utf8.encode('\x19Ethereum Signed Message:\n${message.length}'),
          ...message,
        ]),
      );
      expect(
        bytesToHex(digest, include0x: true).replaceFirst('0x', ''),
        (v['eip191_digest'] as String).replaceFirst('0x', ''),
      );
      final sig = hexToBytes(v['signature'] as String);
      final pub = ecRecover(
        digest,
        MsgSignature(
          BigInt.parse(bytesToHex(sig.sublist(0, 32)), radix: 16),
          BigInt.parse(bytesToHex(sig.sublist(32, 64)), radix: 16),
          sig[64],
        ),
      );
      expect(
        bytesToHex(publicKeyToAddress(pub), include0x: true),
        v['recovered_address'],
      );
      final result = intent.body(
        FaucetWalletProof(
          walletAddress: intent['owner_address'],
          challengeId: challenge.id,
          signature: v['signature'] as String,
        ),
      );
      final corresponding =
          cases.values
              .map(object6572)
              .where(
                (c) =>
                    c['path'] == intent.path &&
                    c['request_body'] is Map &&
                    (c['request_body'] as Map)['wallet_challenge_id'] ==
                        challenge.id,
              )
              .toList();
      for (final c in corresponding) {
        expect(result, c['request_body']);
      }
      await expectLater(
        OwnerIntentChallenge6572.verify(
          {...raw, 'message': '${challenge.message}\n'},
          intent,
          now: now,
          previousGeneration:
              generation > BigInt.one ? generation - BigInt.one : null,
        ),
        throwsFormatException,
      );
      await expectLater(
        OwnerIntentChallenge6572.verify(
          raw,
          intent,
          now: now.add(const Duration(minutes: 3)),
          previousGeneration:
              generation > BigInt.one ? generation - BigInt.one : null,
        ),
        throwsFormatException,
      );
    });
  }
  test('discovery exact capability and audience', () {
    expect(
      OwnerContract6572.advertised(
        body('config_managed'),
        'https://faucet.fixture.invalid',
      ),
      isTrue,
    );
    expect(
      OwnerContract6572.advertised(
        body('config_legacy'),
        'https://faucet.fixture.invalid',
      ),
      isFalse,
    );
    expect(
      OwnerContract6572.advertised(
        body('config_capability_disabled'),
        'https://faucet.fixture.invalid',
      ),
      isFalse,
    );
    expect(
      OwnerContract6572.advertised(
        body('config_managed'),
        'https://wrong.fixture.invalid',
      ),
      isFalse,
    );
  });
  for (final name in cases.keys.where((k) => k.startsWith('token_'))) {
    test('owner token fixture $name', () {
      for (final raw in body(name)['tokens'] as List) {
        final data = object6572(raw);
        final model = FaucetCatalogToken.fromJson(data);
        expect(model.ownerLifecycle?.raw, data['owner_lifecycle']);
      }
    });
  }
  for (final name in cases.keys.where((k) => k.startsWith('campaign_'))) {
    test('owner campaign fixture $name', () {
      final data = object6572((body(name)['campaigns'] as List).single);
      final model = FaucetOwnerCampaign.fromJson(data);
      expect(model.ownerLifecycle?.raw, data['owner_lifecycle']);
      if (model.ownerLifecycle?.managed == true) {
        expect(model.budgetWei, model.ownerLifecycle!.raw['budget_wei']);
        expect(model.updatedAt, data['UpdatedAt']);
      }
    });
  }
  test('funding exact amounts and durable policy renewal', () {
    final f = FaucetCampaignFunding.fromJson(body('funding_disabled_positive'));
    expect(f.budgetWei, BigInt.parse('123456789012345678901234'));
    expect(f.gasCreditedWei, BigInt.parse('9007199254740993000'));
    FaucetDepositPolicy p(String n) =>
        FaucetDepositPolicy.fromJson(object6572(body(n)['deposit_policy']));
    final origin = p('funding_policy_origin');
    final renewal = p('funding_policy_renewed');
    final rotated = p('funding_policy_rotated');
    expect(origin.compatibleOrigin(renewal, 'erc20'), isTrue);
    expect(origin.compatibleOrigin(rotated, 'erc20'), isFalse);
    expect(
      FaucetDepositPolicy.fromJson(origin.toJson()).policyId,
      origin.policyId,
    );
  });
  test(
    'deposit renewal keeps request digest, changes signed intent, preserves history',
    () async {
      OwnerIntent6572 i(String k) => OwnerIntent6572.fromJson(
        object6572(object6572(vectors[k])['challenge'])['intent'],
      );
      final original = i('deposit_erc20_original'),
          current = i('deposit_erc20_renewed');
      final row = (await OwnerIntentRecord6572.initial(
        original,
      )).step('submitting', generation: '1');
      final next = await row.renew(current);
      expect(next.requestDigest, row.requestDigest);
      expect(next.intentDigest, isNot(row.intentDigest));
      expect(next.knows(row.intentDigest, '1'), isTrue);
      expect(
        (await OwnerIntentRecord6572.fromJson(next.toJson())).toJson(),
        next.toJson(),
      );
    },
  );
  test(
    'full deposit policies preserved and rotated recipient rejected',
    () async {
      OwnerIntent6572 i(String k) => OwnerIntent6572.fromJson(
        object6572(object6572(vectors[k])['challenge'])['intent'],
      );
      final original = i('deposit_erc20_original'),
          current = i('deposit_erc20_renewed');
      final origin = object6572(
        body('funding_policy_origin')['deposit_policy'],
      );
      final renewed = object6572(
        body('funding_policy_renewed')['deposit_policy'],
      );
      final rotated = object6572(
        body('funding_policy_rotated')['deposit_policy'],
      );
      final a = {'origin_policy': origin, 'current_policy': origin};
      final b = {'origin_policy': origin, 'current_policy': renewed};
      final row = (await OwnerIntentRecord6572.initial(
        original,
        depositEvidence: a,
      )).step('submitting', generation: '1');
      final next = await row.renew(current, depositEvidence: b);
      expect(next.history.single['deposit_evidence'], a);
      expect(
        (await OwnerIntentRecord6572.fromJson(next.toJson())).depositEvidence,
        b,
      );
      await expectLater(
        row.renew(
          current,
          depositEvidence: {'origin_policy': origin, 'current_policy': rotated},
        ),
        throwsFormatException,
      );
    },
  );
  test('strict decimal/time parsing, no float and no truncation', () {
    expect(
      nanos6572('2026-12-14T19:10:00.123456789Z') -
          nanos6572('2026-12-14T19:10:00.123456788Z'),
      BigInt.one,
    );
    for (final v in ['01', '1.0', '-1', '1e18']) {
      expect(() => uint6572(v), throwsFormatException);
    }
    for (final v in [
      '2026-02-30T12:00:00Z',
      '2026-12-14T19:10:00.1234567891Z',
      '2026-12-14T19:10:00.100Z',
    ]) {
      expect(() => nanos6572(v), throwsFormatException);
    }
  });
}
