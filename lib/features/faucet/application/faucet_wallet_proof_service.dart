import 'dart:convert';
import 'dart:typed_data';

import 'package:scavium_wallet/features/faucet/data/faucet_client.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_errors.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_models.dart';
import 'package:scavium_wallet/features/wallet/domain/wallet_repository.dart';
import 'package:web3dart/crypto.dart';

class FaucetWalletProofService {
  final FaucetClient client;
  final WalletRepository walletRepository;

  const FaucetWalletProofService({
    required this.client,
    required this.walletRepository,
  });

  Future<FaucetWalletProof> createProof(String walletAddress) async {
    final requestedAddress = walletAddress.trim();
    final challenge = await client.createChallenge(
      FaucetChallengeRequest(walletAddress: requestedAddress),
    );

    if (!_sameAddress(challenge.walletAddress, requestedAddress)) {
      throw const FaucetInvalidChallengeError(
        'Faucet challenge address does not match the requested wallet',
      );
    }

    if (!challenge.expiresAt.isAfter(DateTime.now().toUtc())) {
      throw const FaucetExpiredChallengeError('Faucet challenge expired before signing');
    }

    final profile = await walletRepository.loadWalletProfile();
    if (profile == null) {
      throw const FaucetInvalidSignatureError('No wallet profile loaded for Faucet proof');
    }
    if (!_sameAddress(profile.activeAccount.address, requestedAddress)) {
      throw const FaucetInvalidSignatureError(
        'Active account does not match Faucet challenge wallet address',
      );
    }

    final credentials = await walletRepository.credentialsForActiveAccount();
    final signature = credentials.signPersonalMessageToUint8List(
      Uint8List.fromList(utf8.encode(challenge.message)),
    );

    return FaucetWalletProof(
      walletAddress: requestedAddress,
      challengeId: challenge.challengeId,
      signature: bytesToHex(signature, include0x: true),
    );
  }

  bool _sameAddress(String left, String right) {
    return left.trim().toLowerCase() == right.trim().toLowerCase();
  }
}
