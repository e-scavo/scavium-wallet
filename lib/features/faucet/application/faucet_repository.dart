import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:scavium_wallet/core/config/app_config.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_wallet_proof_service.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_client.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_errors.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_models.dart';
import 'package:scavium_wallet/features/wallet/data/wallet_repository_impl.dart';

final faucetHttpClientProvider = Provider<http.Client>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return client;
});

final faucetClientProvider = Provider<FaucetClient>((ref) {
  return FaucetClient(
    client: ref.read(faucetHttpClientProvider),
    baseUrl: AppConfig.current.faucetBaseUrl,
  );
});

final faucetWalletProofServiceProvider = Provider<FaucetWalletProofService>((
  ref,
) {
  return FaucetWalletProofService(
    client: ref.read(faucetClientProvider),
    signer: RepositoryFaucetWalletMessageSigner(
      walletRepository: ref.read(walletRepositoryProvider),
    ),
  );
});

final faucetTokenCatalogProvider = FutureProvider<List<FaucetToken>>((
  ref,
) async {
  return ref.read(faucetClientProvider).listTokens();
});

final faucetRepositoryProvider = Provider<FaucetRepository>((ref) {
  return FaucetRepository(
    client: ref.read(faucetClientProvider),
    proofService: ref.read(faucetWalletProofServiceProvider),
    enableWalletProof: AppConfig.current.faucetEnableWalletProof,
    retryChallengeOnce: AppConfig.current.faucetChallengeRetryOnExpired,
  );
});

class FaucetRepository {
  final FaucetClient client;
  final FaucetWalletProofService proofService;
  final bool enableWalletProof;
  final bool retryChallengeOnce;

  const FaucetRepository({
    required this.client,
    required this.proofService,
    required this.enableWalletProof,
    required this.retryChallengeOnce,
  });

  Future<FaucetClaimResponse> claim(FaucetClaimRequest request) async {
    if (!enableWalletProof) {
      return client.submitClaim(request);
    }

    return _claimWithProof(request, retried: false);
  }

  Future<FaucetClaimResponse> claimLegacy(FaucetClaimRequest request) {
    return client.submitClaim(request);
  }

  Future<FaucetClaimResponse> _claimWithProof(
    FaucetClaimRequest request, {
    required bool retried,
  }) async {
    try {
      final proof = await proofService.createProof(request.walletAddress);
      return await client.submitClaim(request.withWalletProof(proof));
    } on FaucetException catch (error) {
      if (!retried && retryChallengeOnce && error.isRecoverableChallengeError) {
        return _claimWithProof(request, retried: true);
      }
      rethrow;
    }
  }
}

final faucetClaimControllerProvider =
    AsyncNotifierProvider<FaucetClaimController, FaucetClaimResponse?>(
      FaucetClaimController.new,
    );

class FaucetClaimController extends AsyncNotifier<FaucetClaimResponse?> {
  @override
  Future<FaucetClaimResponse?> build() async => null;

  Future<FaucetClaimResponse> claim(FaucetClaimRequest request) async {
    state = const AsyncLoading();
    final result = await AsyncValue.guard(() async {
      return ref.read(faucetRepositoryProvider).claim(request);
    });
    state = result;
    return result.requireValue;
  }
}
