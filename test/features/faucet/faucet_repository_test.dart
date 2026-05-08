import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:scavium_wallet/features/faucet/application/faucet_repository.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_wallet_proof_service.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_client.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_errors.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_models.dart';

void main() {
  test('retries wallet proof once for invalid challenge responses', () async {
    final client = _FakeClient();
    final proofService = _FakeProofService(client);
    final repository = FaucetRepository(
      client: client,
      proofService: proofService,
      enableWalletProof: true,
      retryChallengeOnce: true,
    );

    final result = await repository.claim(
      const FaucetClaimRequest(walletAddress: _address),
    );

    expect(result.claimId, 'clm_ok');
    expect(proofService.calls, 2);
    expect(client.claimCalls, 2);
  });

  test('submits legacy claim directly when wallet proof is disabled', () async {
    final client = _FakeClient(firstCallSucceeds: true);
    final proofService = _FakeProofService(client);
    final repository = FaucetRepository(
      client: client,
      proofService: proofService,
      enableWalletProof: false,
      retryChallengeOnce: true,
    );

    final result = await repository.claim(
      const FaucetClaimRequest(walletAddress: _address),
    );

    expect(result.claimId, 'clm_ok');
    expect(proofService.calls, 0);
    expect(client.claimCalls, 1);
  });

  test('does not retry invalid signatures', () async {
    final client = _FakeClient(
      error: const FaucetInvalidSignatureError('bad signature'),
    );
    final proofService = _FakeProofService(client);
    final repository = FaucetRepository(
      client: client,
      proofService: proofService,
      enableWalletProof: true,
      retryChallengeOnce: true,
    );

    await expectLater(
      repository.claim(const FaucetClaimRequest(walletAddress: _address)),
      throwsA(isA<FaucetInvalidSignatureError>()),
    );
    expect(proofService.calls, 1);
    expect(client.claimCalls, 1);
  });
}

const _address = '0x52908400098527886E0F7030069857D2E4169EE7';

class _FakeClient extends FaucetClient {
  int claimCalls = 0;
  final FaucetException? error;
  final bool firstCallSucceeds;

  _FakeClient({this.error, this.firstCallSucceeds = false})
    : super(client: http.Client(), baseUrl: 'https://faucet.test');

  @override
  Future<FaucetChallengeResponse> createChallenge(
    FaucetChallengeRequest request,
  ) async {
    return FaucetChallengeResponse(
      challengeId: 'wch_fake',
      walletAddress: request.walletAddress,
      message: 'fake message',
      expiresAt: DateTime.now().toUtc().add(const Duration(minutes: 5)),
    );
  }

  @override
  Future<FaucetClaimResponse> submitClaim(FaucetClaimRequest request) async {
    claimCalls++;
    if (error != null) throw error!;
    if (!firstCallSucceeds && claimCalls == 1) {
      throw const FaucetInvalidChallengeError('invalid challenge');
    }
    return const FaucetClaimResponse(
      claimId: 'clm_ok',
      walletAddress: _address,
      status: 'received',
      amountWei: '1',
    );
  }
}

class _FakeProofService extends FaucetWalletProofService {
  int calls = 0;

  _FakeProofService(FaucetClient client)
    : super(client: client, signer: _FakeSigner());

  @override
  Future<FaucetWalletProof> createProof(String walletAddress) async {
    calls++;
    return FaucetWalletProof(
      walletAddress: walletAddress,
      challengeId: 'wch_$calls',
      signature: '0xsigned$calls',
    );
  }
}

class _FakeSigner implements FaucetWalletMessageSigner {
  @override
  Future<String> signExactMessage({
    required String walletAddress,
    required String message,
  }) async {
    return '0xfakesigned';
  }
}
