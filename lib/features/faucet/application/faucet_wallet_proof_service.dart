import 'dart:convert';
import 'dart:typed_data';

import 'package:scavium_wallet/features/faucet/data/faucet_client.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_errors.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_models.dart';
import 'package:scavium_wallet/features/wallet/domain/wallet_repository.dart';
import 'package:web3dart/crypto.dart';

abstract class FaucetWalletMessageSigner {
  Future<String> signExactMessage({
    required String walletAddress,
    required String message,
  });
}

class RepositoryFaucetWalletMessageSigner implements FaucetWalletMessageSigner {
  final WalletRepository walletRepository;
  final void Function() Function()? captureContext;

  const RepositoryFaucetWalletMessageSigner({
    required this.walletRepository,
    this.captureContext,
  });

  @override
  Future<String> signExactMessage({
    required String walletAddress,
    required String message,
  }) async {
    final assertCurrent = captureContext?.call();
    final requestedAddress = walletAddress.trim();
    final profile = await walletRepository.loadWalletProfile();
    if (profile == null) {
      throw const FaucetInvalidSignatureError(
        'No wallet profile loaded for Faucet proof',
      );
    }
    if (!_sameAddress(profile.activeAccount.address, requestedAddress)) {
      throw const FaucetInvalidSignatureError(
        'Active account does not match Faucet challenge wallet address',
      );
    }

    assertCurrent?.call();
    final credentials = await walletRepository.credentialsForActiveAccount();
    // credentialsForActiveAccount reloads the profile asynchronously. A switch
    // between those reads must never sign the original challenge with another
    // account (or a mismatched stored credential).
    final current = await walletRepository.loadWalletProfile();
    if (!_sameAddress(credentials.address.hex, requestedAddress) ||
        current == null ||
        !_sameAddress(current.activeAccount.address, requestedAddress)) {
      throw const FaucetInvalidSignatureError(
        'Active signing account changed during Faucet proof',
      );
    }
    assertCurrent?.call();
    final signature = credentials.signPersonalMessageToUint8List(
      Uint8List.fromList(utf8.encode(message)),
    );

    return bytesToHex(signature, include0x: true);
  }
}

class FaucetWalletProofService {
  final FaucetClient client;
  final FaucetWalletMessageSigner signer;
  final void Function() Function()? captureContext;

  const FaucetWalletProofService({
    required this.client,
    required this.signer,
    this.captureContext,
  });

  Future<FaucetWalletProof> createProof(String walletAddress) async {
    final assertCurrent = captureContext?.call();
    final requestedAddress = walletAddress.trim();
    if (requestedAddress.isEmpty) {
      throw const FaucetInvalidChallengeError(
        'Faucet wallet address is required',
      );
    }

    final challenge = await client.createChallenge(
      FaucetChallengeRequest(walletAddress: requestedAddress),
    );

    assertCurrent?.call();
    if (!_sameAddress(challenge.walletAddress, requestedAddress)) {
      throw const FaucetInvalidChallengeError(
        'Faucet challenge address does not match the requested wallet',
      );
    }

    if (!challenge.expiresAt.isAfter(DateTime.now().toUtc())) {
      throw const FaucetExpiredChallengeError(
        'Faucet challenge expired before signing',
      );
    }

    final signature = await signer.signExactMessage(
      walletAddress: requestedAddress,
      message: challenge.message,
    );

    assertCurrent?.call();
    if (!challenge.expiresAt.isAfter(DateTime.now().toUtc())) {
      throw const FaucetExpiredChallengeError(
        'Faucet challenge expired during signing',
      );
    }
    return FaucetWalletProof(
      walletAddress: requestedAddress,
      challengeId: challenge.challengeId,
      signature: signature,
    );
  }
}

bool _sameAddress(String left, String right) {
  return left.trim().toLowerCase() == right.trim().toLowerCase();
}
