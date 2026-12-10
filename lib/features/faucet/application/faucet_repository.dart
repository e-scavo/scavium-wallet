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

  Future<FaucetClaimResponse> claim(
    FaucetClaimRequest request, {
    void Function()? assertCurrent,
    void Function()? onPostStarted,
    Future<void> Function()? beforePost,
  }) async {
    assertCurrent?.call();
    if (!enableWalletProof) {
      if (beforePost != null) await beforePost();
      assertCurrent?.call();
      onPostStarted?.call();
      return client.submitClaim(request);
    }

    return _claimWithProof(
      request,
      retried: false,
      assertCurrent: assertCurrent,
      onPostStarted: onPostStarted,
      beforePost: beforePost,
    );
  }

  Future<FaucetClaimResponse> claimLegacy(FaucetClaimRequest request) {
    return client.submitClaim(request);
  }

  Future<FaucetClaimResponse> _claimWithProof(
    FaucetClaimRequest request, {
    required bool retried,
    void Function()? assertCurrent,
    void Function()? onPostStarted,
    Future<void> Function()? beforePost,
  }) async {
    try {
      assertCurrent?.call();
      final proof = await proofService.createProof(request.walletAddress);
      assertCurrent?.call();
      if (beforePost != null) await beforePost();
      assertCurrent?.call();
      onPostStarted?.call();
      return await client.submitClaim(request.withWalletProof(proof));
    } on FaucetException catch (error) {
      if (assertCurrent == null &&
          beforePost == null &&
          !retried &&
          retryChallengeOnce &&
          error.isRecoverableChallengeError) {
        return _claimWithProof(request, retried: true);
      }
      rethrow;
    }
  }
}

/// Session-scoped barrier survives route/PIN remount. The public key contains
/// no challenge, signature or metadata secret. Reconcile before restarting.
final faucetClaimUncertainKeyProvider = StateProvider<String?>((ref) => null);

final faucetClaimControllerProvider =
    AsyncNotifierProvider<FaucetClaimController, FaucetClaimResponse?>(
      FaucetClaimController.new,
    );

class FaucetClaimController extends AsyncNotifier<FaucetClaimResponse?> {
  @override
  Future<FaucetClaimResponse?> build() async => null;

  Future<FaucetClaimResponse> claim(
    FaucetClaimRequest request, {
    void Function()? assertCurrent,
    void Function(FaucetClaimResponse)? assertResponse,
    Future<void> Function()? beforePost,
  }) async {
    if (state.isLoading || ref.read(faucetClaimUncertainKeyProvider) != null) {
      throw const FaucetException(
        'A Faucet claim is in progress or requires reconciliation.',
      );
    }
    state = const AsyncLoading();
    var postStarted = false;
    final result = await AsyncValue.guard(() async {
      final response = await ref
          .read(faucetRepositoryProvider)
          .claim(
            request,
            assertCurrent: assertCurrent,
            beforePost: beforePost,
            onPostStarted: () {
              postStarted = true;
              if (assertCurrent != null) {
                ref.read(faucetClaimUncertainKeyProvider.notifier).state =
                    request.idempotencyKey ?? 'unavailable';
              }
            },
          );
      assertResponse?.call(response);
      return response;
    });
    final error = result.error;
    // A validated response or definite client-side rejection can clear the
    // pending marker. 409, timeout, network, 5xx and malformed responses
    // remain uncertain, even if the screen was unmounted in the meantime.
    if (postStarted &&
        assertCurrent != null &&
        (result.hasValue ||
            (error is FaucetException &&
                const {
                  400,
                  401,
                  403,
                  404,
                  422,
                  429,
                }.contains(error.statusCode)))) {
      ref.read(faucetClaimUncertainKeyProvider.notifier).state = null;
    }
    state = result;
    return result.requireValue;
  }
}
