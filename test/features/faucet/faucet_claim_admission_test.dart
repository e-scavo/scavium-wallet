import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:scavium_wallet/features/faucet/presentation/faucet_screen.dart';
import 'package:scavium_wallet/features/wallet/application/wallet_controller.dart';
import 'package:scavium_wallet/features/wallet/domain/imported_wallet_type.dart';
import 'package:scavium_wallet/features/wallet/domain/wallet_account.dart';
import 'package:scavium_wallet/features/wallet/domain/wallet_profile.dart';
import 'package:scavium_wallet/shared/widgets/scavium_primary_button.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_repository.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_wallet_proof_service.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_claim_journal.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_client.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_claim_admission.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_errors.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_models.dart';

import 'faucet_claim_review_test.dart' as r;
import 'faucet_funding_transfer_test.dart' show MemoryTransferStorage;

const chain = 1987374788;
const base = 'https://faucet.invalid';
const key = 'wallet-claim-11111111111111111111111111111111';
const otherKey = 'wallet-claim-22222222222222222222222222222222';
const correlation = '1234567890abcdef1234567890abcdef';
const recoveryCorrelation = 'abcdefabcdefabcdefabcdefabcdefab';
const txHash =
    '0x1111111111111111111111111111111111111111111111111111111111111111';
Map<String, dynamic> config({bool enabled = true}) => {
  'chain_id': chain,
  'captcha_provider': 'turnstile',
  'claim_admission': <String, dynamic>{
    'version': '6567',
    'policy': enabled ? 'captcha_or_wallet_proof' : 'captcha',
    'default_mode': 'captcha',
    'signed_api_enabled': enabled,
    'signed_api_mode': 'wallet_proof',
    'signed_api_requires_wallet_proof': true,
    'web_captcha_required': true,
    'browser_requests_must_use_captcha': true,
    'platform_attested': false,
  },
};
FaucetClaimAdmissionMode select(
  Map<String, dynamic> data, {
  bool web = false,
  bool proof = true,
  String captcha = '',
  int expected = chain,
}) => FaucetClaimAdmission.fromJson(data).select(
  isWeb: web,
  proofEnabled: proof,
  expectedChain: expected,
  captchaToken: captcha,
);

class Signer implements FaucetWalletMessageSigner {
  int count = 0;
  void Function()? onSign;
  @override
  Future<String> signExactMessage({
    required String walletAddress,
    required String message,
  }) async {
    expect(walletAddress, r.owner);
    expect(message, 'exact mock challenge');
    count++;
    onSign?.call();
    return 'mock-proof-not-a-secret';
  }
}

class Harness {
  final storage = MemoryTransferStorage();
  final signer = Signer();
  late final FaucetClient client;
  late final FaucetRepository repo;
  late final FaucetClaimJournal journal;
  bool enabled = true;
  int challengeStatus = 201;
  int claimStatus = 202;
  bool corrupt = false;
  bool committed = false;
  int recoveryStatus = 200;
  String recoveredState = 'confirmed';
  String? recoveredHash = txHash;
  Map<String, dynamic> recoveryOverrides = {};
  final recoveryRequests = <http.Request>[];
  int challenges = 0;
  final keys = <String>[];
  final payloads = <Map<String, dynamic>>[];
  Harness() {
    journal = FaucetClaimJournal(storage);
    client = FaucetClient(
      baseUrl: base,
      client: MockClient((req) async {
        if (req.url.path == '/api/v1/config') {
          expect(req.method, 'GET');
          return http.Response(jsonEncode(config(enabled: enabled)), 200);
        }
        if (req.url.path == '/api/v1/tokens') {
          return http.Response(
            jsonEncode({
              'tokens': [
                {
                  'id': 'sctest1',
                  'symbol': 'SCTEST1',
                  'name': 'Pilot',
                  'type': 'erc20',
                  'decimals': 18,
                  'amount_wei': r.erc20.amountWei,
                  'address': r.erc20.address,
                },
              ],
            }),
            200,
          );
        }
        if (req.url.path == '/api/v1/campaigns/compatibility') {
          return http.Response(
            jsonEncode({
              'chain_id': '$chain',
              'token_id': 'sctest1',
              'campaign_id': 'sctest1-pilot-1',
              'token_type': 'erc20',
              'amount_wei': r.erc20.amountWei,
              'public_eligible_now': true,
              'reason': 'eligible',
              'explicit_campaign_required': true,
            }),
            200,
          );
        }
        if (req.url.path == '/api/v1/claim-result' ||
            req.url.path == '/api/v1/claim/claim_test') {
          expect(req.method, 'GET');
          expect(req.body, isEmpty);
          recoveryRequests.add(req);
          if (recoveryStatus != 200) {
            return http.Response(
              jsonEncode({
                'code':
                    recoveryStatus == 404
                        ? 'claim_not_found'
                        : 'claim_unavailable',
              }),
              recoveryStatus,
              headers: {'x-request-id': recoveryCorrelation},
            );
          }
          return http.Response(
            jsonEncode({
              'id': 'claim_test',
              'address': r.owner,
              'amount_wei': r.erc20.amountWei,
              'token_id': 'sctest1',
              'token_type': 'erc20',
              'campaign_id': 'sctest1-pilot-1',
              'status': recoveredState,
              if (recoveredHash != null) 'tx_hash': recoveredHash,
              ...recoveryOverrides,
            }),
            200,
            headers: {'x-request-id': recoveryCorrelation},
          );
        }
        if (req.url.path == '/api/v1/wallet/challenge') {
          challenges++;
          expect(jsonDecode(req.body), {'address': r.owner});
          if (challengeStatus != 201) {
            return http.Response(
              jsonEncode({
                'code': 'wallet_challenge_rate_limited',
                'request_id': correlation,
              }),
              challengeStatus,
              headers: {'retry-after': '60'},
            );
          }
          return http.Response(
            jsonEncode({
              'id': 'challenge-$challenges',
              'address': r.owner,
              'message': 'exact mock challenge',
              'expires_at':
                  DateTime.now()
                      .toUtc()
                      .add(const Duration(minutes: 2))
                      .toIso8601String(),
            }),
            201,
          );
        }
        expect(req.url.path, '/api/v1/claim');
        expect(req.method, 'POST');
        final body = Map<String, dynamic>.from(jsonDecode(req.body) as Map);
        final seenKey = req.headers['idempotency-key']!;
        keys.add(seenKey);
        payloads.add(body);
        expect((await journal.pending())?.key, seenKey);
        expect(body['admission_mode'], 'wallet_proof');
        expect(body.containsKey('captcha_token'), isFalse);
        expect(body['wallet_challenge_id'], 'challenge-$challenges');
        expect(body['wallet_signature'], 'mock-proof-not-a-secret');
        expect(body['address'], r.owner);
        expect(body['token_id'], 'sctest1');
        expect(body['campaign_id'], 'sctest1-pilot-1');
        if (claimStatus != 202) {
          return http.Response(
            jsonEncode({
              'code':
                  claimStatus == 403 ? 'claim_rejected' : 'claim_unavailable',
              'details':
                  committed
                      ? {
                        'outcome': 'claim_committed',
                        'recovery_required': true,
                        'claim_id': 'claim_test',
                      }
                      : {'reason': 'invalid_wallet_signature'},
              'request_id': correlation,
            }),
            claimStatus,
          );
        }
        return http.Response(
          jsonEncode({
            'id': 'claim_test',
            'address': r.owner,
            'status': 'received',
            'token_id': 'sctest1',
            'token_type': 'erc20',
            'campaign_id': 'sctest1-pilot-1',
            'amount_wei': corrupt ? '2' : r.erc20.amountWei,
            'idempotency_key': seenKey,
          }),
          202,
          headers: {'x-request-id': correlation},
        );
      }),
    );
    repo = FaucetRepository(
      client: client,
      proofService: FaucetWalletProofService(client: client, signer: signer),
      enableWalletProof: true,
      retryChallengeOnce: true,
    );
  }
  ProviderContainer container() => ProviderContainer(
    overrides: [
      faucetRepositoryProvider.overrideWithValue(repo),
      faucetClaimJournalProvider.overrideWithValue(FaucetClaimJournal(storage)),
    ],
  );
  FaucetClaimRequest request([String requestKey = key]) => r.review().request(
    idempotencyKey: requestKey,
    admissionMode: 'wallet_proof',
    captchaToken: 'stale-captcha',
    fingerprint: 'test-fingerprint',
  );
  Future<FaucetClaimResponse> submit(
    ProviderContainer c, {
    String requestKey = key,
    bool recover = false,
  }) async {
    try {
      await c.read(faucetClaimControllerProvider.future);
    } catch (_) {
      /* Previous result is intentionally uncertain. */
    }
    final req = request(requestKey);
    final intent = FaucetClaimIntent.reviewed(r.review(), req, base);
    return c
        .read(faucetClaimControllerProvider.notifier)
        .claim(
          req,
          intent: intent,
          recover: recover,
          assertCurrent: () {},
          assertResponse: (result) {
            if (result.amountWei != r.erc20.amountWei ||
                result.walletAddress != r.owner) {
              throw const FaucetInvalidResponseError('Mock response mismatch');
            }
          },
        );
  }
}

class ClaimantController extends WalletController {
  @override
  Future<WalletProfile?> build() async => WalletProfile(
    type: ImportedWalletType.privateKey,
    account: WalletAccount(
      name: 'Mock claimant',
      address: r.owner,
      accountIndex: 0,
      isImportedByPrivateKey: true,
    ),
    hasMnemonic: false,
    biometricEnabled: false,
  );
}

void main() {
  testWidgets(
    'native screen hides CAPTCHA, cancellation is read-only, explicit confirmation sends one signed claim',
    (tester) async {
      final h = Harness();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            walletControllerProvider.overrideWith(ClaimantController.new),
            faucetClientProvider.overrideWithValue(h.client),
            faucetRepositoryProvider.overrideWithValue(h.repo),
            faucetClaimJournalProvider.overrideWithValue(h.journal),
          ],
          child: const MaterialApp(home: FaucetScreen()),
        ),
      );
      await tester.pumpAndSettle();
      final dropdown = find.byType(DropdownButton<String>);
      await tester.ensureVisible(dropdown);
      await tester.tap(dropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text('SCTEST1 (ERC20) · sctest1').last);
      await tester.pumpAndSettle();
      final campaign = find.widgetWithText(TextField, 'Campaign ID');
      // Impl24 adds an independent discovery card ahead of the campaign form.
      // ListView may not build the form until the test scrolls to it.
      // ensureVisible alone requires an already-mounted element.
      await tester.scrollUntilVisible(
        campaign,
        240,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.enterText(campaign, 'sctest1-pilot-1');
      await tester.pumpAndSettle();
      final check = find.text('Check public campaign compatibility');
      await tester.ensureVisible(check);
      await tester.tap(check);
      await tester.pumpAndSettle();
      final button = find.widgetWithText(
        ScaviumPrimaryButton,
        'Review Faucet claim',
      );
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      expect(find.text('Captcha token'), findsNothing);
      expect(tester.widget<ScaviumPrimaryButton>(button).onPressed, isNotNull);
      await tester.tap(button);
      // The busy button intentionally animates underneath the review dialog.
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(
        find.textContaining('Signed wallet proof (no CAPTCHA)'),
        findsOneWidget,
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(h.challenges, 0);
      expect(h.keys, isEmpty);
      await tester.ensureVisible(button);
      await tester.tap(button);
      // The busy button intentionally animates underneath the review dialog.
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.tap(find.text('Confirm claim'));
      await tester.pumpAndSettle();
      expect(h.keys.length, 1);
      expect(h.signer.count, 1);
      expect(h.payloads.single['admission_mode'], 'wallet_proof');
      expect((await h.journal.pending())?.status, 'received');
    },
  );

  test(
    '6567 opt-in native, default and legacy fail closed, Web remains CAPTCHA',
    () {
      expect(select(config()), FaucetClaimAdmissionMode.walletProof);
      expect(
        select(config(), web: true, captcha: 'token'),
        FaucetClaimAdmissionMode.captcha,
      );
      expect(
        () => select(config(), web: true),
        throwsA(isA<FaucetException>()),
      );
      expect(
        () => select(config(enabled: false)),
        throwsA(isA<FaucetException>()),
      );
      expect(
        () => select(config(), proof: false),
        throwsA(isA<FaucetException>()),
      );
      expect(
        () => select(config(), expected: 1),
        throwsA(isA<FaucetException>()),
      );
      expect(
        () => select({'chain_id': chain, 'captcha_provider': 'turnstile'}),
        throwsA(isA<FaucetException>()),
      );
      expect(
        select({'chain_id': chain, 'captcha_provider': 'disabled'}),
        FaucetClaimAdmissionMode.legacy,
      );
    },
  );
  for (final entry
      in <String, Object?>{
        'version': 6567,
        'policy': 'future',
        'default_mode': 'wallet_proof',
        'signed_api_enabled': 'true',
        'signed_api_mode': 'future',
        'signed_api_requires_wallet_proof': false,
        'web_captcha_required': false,
        'browser_requests_must_use_captcha': false,
        'platform_attested': true,
      }.entries) {
    test('malformed capability ${entry.key} cannot authorize', () {
      final data = config();
      (data['claim_admission'] as Map)[entry.key] = entry.value;
      expect(() => select(data), throwsA(isA<FaucetException>()));
    });
  }
  test('missing capability field and null object fail closed', () {
    final data = config();
    (data['claim_admission'] as Map).remove('signed_api_enabled');
    expect(() => select(data), throwsA(isA<FaucetException>()));
    expect(
      () => select({
        'chain_id': chain,
        'captcha_provider': 'disabled',
        'claim_admission': null,
      }),
      throwsA(isA<FaucetException>()),
    );
  });
  test(
    'signed claim persists key before one POST, exact identity and safe response',
    () async {
      final h = Harness();
      final c = h.container();
      addTearDown(c.dispose);
      final result = await h.submit(c);
      expect(result.httpStatus, 202);
      expect(result.requestId, correlation);
      expect(result.claimId, 'claim_test');
      expect(h.keys, [key]);
      expect(h.signer.count, 1);
      expect((await h.journal.pending())?.status, 'received');
      expect(
        jsonDecode(h.storage.value!)['last_acknowledged']['claim_id'],
        'claim_test',
      );
      expect(h.storage.value, isNot(contains('mock-proof')));
      expect(h.storage.value, isNot(contains('test-fingerprint')));
      expect(h.storage.value, isNot(contains('stale-captcha')));
    },
  );
  test(
    'policy revoked after signing: no claim POST or pending reservation',
    () async {
      final h = Harness();
      h.signer.onSign = () => h.enabled = false;
      final c = h.container();
      addTearDown(c.dispose);
      await expectLater(h.submit(c), throwsA(isA<FaucetException>()));
      expect(h.keys, isEmpty);
      expect(h.signer.count, 1);
      expect(await h.journal.pending(), isNull);
    },
  );
  test('challenge 429 has no signing, claim POST or automatic retry', () async {
    final h = Harness()..challengeStatus = 429;
    final c = h.container();
    addTearDown(c.dispose);
    await expectLater(
      h.submit(c),
      throwsA(
        isA<FaucetRateLimitedError>().having(
          (e) => e.details['retry_after_seconds'],
          'Retry-After',
          60,
        ),
      ),
    );
    expect(h.challenges, 1);
    expect(h.signer.count, 0);
    expect(h.keys, isEmpty);
  });
  test('proof rejected once, no automatic fallback or retry', () async {
    final h = Harness()..claimStatus = 403;
    final c = h.container();
    addTearDown(c.dispose);
    await expectLater(h.submit(c), throwsA(isA<FaucetInvalidSignatureError>()));
    expect(h.keys, [key]);
    expect(h.challenges, 1);
    expect(await h.journal.pending(), isNull);
  });
  test(
    'uncertainty survives remount; new key and replay blocked; GET resolves same key',
    () async {
      final h = Harness()..claimStatus = 500;
      final first = h.container();
      await expectLater(h.submit(first), throwsA(isA<FaucetException>()));
      first.dispose();
      final saved = (await h.journal.pending())!;
      expect(saved.key, key);
      expect(saved.requestIds, [correlation]);
      final second = h.container();
      addTearDown(second.dispose);
      await expectLater(
        h.submit(second, requestKey: otherKey),
        throwsA(isA<FaucetException>()),
      );
      await expectLater(
        h.submit(second, recover: true),
        throwsA(isA<FaucetException>()),
      );
      Future<FaucetClaimResponse> recover() => second
          .read(faucetClaimControllerProvider.notifier)
          .recoverExisting(
            saved,
            activeAddress: r.owner,
            chainId: chain,
            assertCurrent: () {},
          );
      for (final status in [404, 503, 400, 302]) {
        h.recoveryStatus = status;
        await expectLater(recover(), throwsA(isA<FaucetException>()));
        expect((await h.journal.pending())?.key, key);
      }
      h.recoveryStatus = 200;
      h.enabled = false; // no dependency on current admission policy
      final result = await recover();
      expect(result.claimId, 'claim_test');
      expect(result.status, 'confirmed');
      expect(result.txHash, txHash);
      expect(h.keys, [key]);
      expect(h.challenges, 1);
      expect(h.signer.count, 1);
      expect(h.recoveryRequests.length, 5);
      for (final request in h.recoveryRequests) {
        expect(request.url.path, '/api/v1/claim-result');
        expect(request.url.queryParameters, {
          'address': r.owner,
          'token_id': 'sctest1',
          'campaign_id': 'sctest1-pilot-1',
        });
        expect(request.headers['idempotency-key'], key);
        expect(request.url.toString(), isNot(contains(key)));
      }
      expect(await h.journal.pending(), isNull);
      final ack = jsonDecode(h.storage.value!)['last_acknowledged'];
      expect(ack['key'], key);
      expect(ack['digest'], saved.digest);
      expect(ack['request_ids'], [correlation, recoveryCorrelation]);
      expect(ack['financial_reconciliation_verified'], false);
    },
  );
  test('durable commit 503 retains claim ID; restart prefers ID GET', () async {
    final h =
        Harness()
          ..claimStatus = 503
          ..committed = true;
    final first = h.container();
    await expectLater(h.submit(first), throwsA(isA<FaucetException>()));
    first.dispose();
    final saved = (await h.journal.pending())!;
    expect(saved.claimId, 'claim_test');
    expect(saved.status, 'claim_committed');
    final c = h.container();
    addTearDown(c.dispose);
    await c.read(faucetClaimControllerProvider.future);
    final result = await c
        .read(faucetClaimControllerProvider.notifier)
        .recoverExisting(
          saved,
          activeAddress: r.owner,
          chainId: chain,
          assertCurrent: () {},
        );
    expect(result.status, 'confirmed');
    expect(h.recoveryRequests.single.url.path, '/api/v1/claim/claim_test');
    expect(h.recoveryRequests.single.headers['idempotency-key'], isNull);
    expect(h.keys, [key]);
    expect(h.challenges, 1);
    expect(await h.journal.pending(), isNull);
  });
  test(
    'accepted nonterminal state is tracked across restart, rejects identity drift',
    () async {
      final h = Harness();
      final first = h.container();
      await h.submit(first);
      first.dispose();
      final c = h.container();
      addTearDown(c.dispose);
      await c.read(faucetClaimControllerProvider.future);
      Future<FaucetClaimResponse> recover() async => c
          .read(faucetClaimControllerProvider.notifier)
          .recoverExisting(
            (await h.journal.pending())!,
            activeAddress: r.owner,
            chainId: chain,
            assertCurrent: () {},
          );
      h.recoveredState = 'sent';
      await recover();
      expect((await h.journal.pending())?.txHash, txHash);
      h.recoveredState = 'confirmed';
      for (final invalid in <Map<String, dynamic>>[
        {'id': 'claim_other'},
        {'amount_wei': 1000000000000000000},
        {'amount_wei': '2'},
        {'campaign_id': 'other'},
        {'token_id': 'native'},
        {'token_type': 'native'},
        {'address': '0x3333333333333333333333333333333333333333'},
        {'tx_hash': '0x${'2' * 64}'},
        {'status': 'unknown'},
      ]) {
        h.recoveryOverrides = invalid;
        await expectLater(
          recover(),
          throwsA(isA<FaucetInvalidResponseError>()),
        );
        expect((await h.journal.pending())?.status, 'sent');
      }
      h.recoveryOverrides = {};
      h.recoveredHash = null;
      await expectLater(recover(), throwsA(isA<FaucetInvalidResponseError>()));
      h.recoveredHash = txHash;
      await recover();
      expect(await h.journal.pending(), isNull);
      expect(h.keys, [key]);
    },
  );
  test(
    'malformed accepted identity remains uncertain; storage failure blocks POST',
    () async {
      final h = Harness()..corrupt = true;
      final c = h.container();
      addTearDown(c.dispose);
      await expectLater(
        h.submit(c),
        throwsA(isA<FaucetInvalidResponseError>()),
      );
      expect((await h.journal.pending())?.key, key);
      final bad = Harness();
      bad.storage.failWrite = true;
      final c2 = bad.container();
      addTearDown(c2.dispose);
      await expectLater(bad.submit(c2), throwsA(isA<StateError>()));
      expect(bad.keys, isEmpty);
    },
  );
  test(
    'pending key cannot be recovered with changed campaign or metadata',
    () async {
      final h = Harness();
      final req = h.request();
      final intent = FaucetClaimIntent.reviewed(r.review(), req, base);
      await h.journal.reserve(intent, recover: false);
      final altered = FaucetClaimIntent.reviewed(
        r.review(),
        r.review().request(
          idempotencyKey: key,
          admissionMode: 'wallet_proof',
          fingerprint: 'different',
        ),
        base,
      );
      await expectLater(
        h.journal.reserve(altered, recover: true),
        throwsA(isA<FaucetException>()),
      );
      expect((await h.journal.pending())?.matches(intent), true);
    },
  );
}
