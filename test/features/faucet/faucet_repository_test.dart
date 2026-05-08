import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:scavium_wallet/features/faucet/application/faucet_repository.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_wallet_proof_service.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_client.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_errors.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_models.dart';
import 'package:scavium_wallet/features/wallet/domain/wallet_backup_payload.dart';
import 'package:scavium_wallet/features/wallet/domain/wallet_profile.dart';
import 'package:scavium_wallet/features/wallet/domain/wallet_repository.dart';
import 'package:web3dart/web3dart.dart';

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

  test('does not retry invalid signatures', () async {
    final client = _FakeClient(error: const FaucetInvalidSignatureError('bad signature'));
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

  _FakeClient({this.error}) : super(client: http.Client(), baseUrl: 'https://faucet.test');

  @override
  Future<FaucetChallengeResponse> createChallenge(FaucetChallengeRequest request) {
    throw UnimplementedError();
  }

  @override
  Future<FaucetClaimResponse> submitClaim(FaucetClaimRequest request) async {
    claimCalls++;
    if (error != null) throw error!;
    if (claimCalls == 1) {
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
      : super(client: client, walletRepository: _NeverWalletRepository());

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

class _NeverWalletRepository implements WalletRepository {
  @override
  Future<WalletProfile> addDerivedAccount({required String accountName}) => throw UnimplementedError();
  @override
  Future<WalletProfile> addPrivateKeyAccount({required String privateKey, required String accountName}) => throw UnimplementedError();
  @override
  Future<void> clearWallet() => throw UnimplementedError();
  @override
  Future<WalletProfile> createWalletFromNewMnemonic({required String accountName}) => throw UnimplementedError();
  @override
  EthPrivateKey credentialsFromMnemonic(String mnemonic) => throw UnimplementedError();
  @override
  Future<EthPrivateKey> credentialsForActiveAccount() => throw UnimplementedError();
  @override
  Future<void> enableBiometric(bool enabled) => throw UnimplementedError();
  @override
  Future<String> generateMnemonic() => throw UnimplementedError();
  @override
  Future<WalletProfile> importWalletFromMnemonic({required String mnemonic, required String accountName}) => throw UnimplementedError();
  @override
  Future<WalletProfile> importWalletFromPrivateKey({required String privateKey, required String accountName}) => throw UnimplementedError();
  @override
  Future<bool> isBiometricEnabled() => throw UnimplementedError();
  @override
  Future<WalletProfile?> loadWalletProfile() => throw UnimplementedError();
  @override
  Future<Map<String, String>> readImportedPrivateKeys() => throw UnimplementedError();
  @override
  Future<String?> readMnemonic() => throw UnimplementedError();
  @override
  Future<String?> readPrivateKey() => throw UnimplementedError();
  @override
  Future<WalletProfile> restoreWalletBackup(WalletBackupPayload payload) => throw UnimplementedError();
  @override
  Future<void> savePin(String pin) => throw UnimplementedError();
  @override
  Future<WalletProfile> setActiveAccount(String accountId) => throw UnimplementedError();
  @override
  Future<bool> validateMnemonic(String mnemonic) => throw UnimplementedError();
  @override
  Future<bool> validatePin(String pin) => throw UnimplementedError();
}
