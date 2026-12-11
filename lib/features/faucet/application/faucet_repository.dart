import 'package:flutter/foundation.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_claim_journal.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_claim_admission.dart';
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
    if (request.admissionMode == 'wallet_proof') {
      await _requireSignedAdmission();
      assertCurrent?.call();
    }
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

  Future<void> _requireSignedAdmission() async {
    final admission = await client.claimAdmission();
    if (admission.select(
          isWeb: kIsWeb,
          proofEnabled: enableWalletProof,
          expectedChain: AppConfig.current.chainId,
          captchaToken: '',
        ) !=
        FaucetClaimAdmissionMode.walletProof) {
      throw const FaucetException('Signed Faucet admission unavailable.');
    }
  }

  Future<FaucetClaimResponse> claimLegacy(FaucetClaimRequest request) {
    if (request.admissionMode == 'wallet_proof') {
      throw const FaucetException(
        'Signed admission cannot use the legacy sender.',
      );
    }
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
      if (request.admissionMode == 'wallet_proof') {
        await _requireSignedAdmission();
        assertCurrent?.call();
      }
      if (beforePost != null) await beforePost();
      assertCurrent?.call();
      onPostStarted?.call();
      return await client.submitClaim(request.withWalletProof(proof));
    } on FaucetException catch (error) {
      if (request.admissionMode != 'wallet_proof' &&
          assertCurrent == null &&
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

/// In-memory companion to the durable claim intent. No proof or metadata secret.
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
    FaucetClaimIntent? intent,
    bool recover = false,
  }) async {
    final memoryKey = ref.read(faucetClaimUncertainKeyProvider);
    if (state.isLoading ||
        (memoryKey != null && (!recover || memoryKey != intent?.key))) {
      throw const FaucetException(
        'A Faucet claim is in progress or requires reconciliation.',
      );
    }
    state = const AsyncLoading();
    var postStarted = false;
    var reserved = false;
    var previousUncertainty = false;
    final journal =
        intent == null ? null : ref.read(faucetClaimJournalProvider);
    final result = await AsyncValue.guard(() async {
      if (request.admissionMode == 'wallet_proof' &&
          (intent == null || assertCurrent == null || assertResponse == null)) {
        throw const FaucetException(
          'Signed claim requires durable reviewed intent.',
        );
      }
      if (intent != null) {
        final pending = await journal!.pending();
        if ((pending != null && (!recover || !pending.matches(intent))) ||
            (pending == null && recover) ||
            intent.key != request.idempotencyKey) {
          throw const FaucetException('Original claim intent does not match.');
        }
      }
      final response = await ref
          .read(faucetRepositoryProvider)
          .claim(
            request,
            assertCurrent: assertCurrent,
            beforePost: () async {
              if (beforePost != null) await beforePost();
              assertCurrent?.call();
              if (intent != null) {
                previousUncertainty = await journal!.reserve(
                  intent,
                  recover: recover,
                );
                reserved = true;
                ref.read(faucetClaimUncertainKeyProvider.notifier).state =
                    intent.key;
              }
            },
            onPostStarted: () {
              postStarted = true;
              if (assertCurrent != null) {
                ref.read(faucetClaimUncertainKeyProvider.notifier).state =
                    request.idempotencyKey ?? 'unavailable';
              }
            },
          );
      assertResponse?.call(response);
      if (intent != null) await journal!.resolve(intent, response: response);
      return response;
    });
    final error = result.error;
    // A validated response or definite client-side rejection can clear the
    // pending marker. 409, timeout, network, 5xx and malformed responses
    // remain uncertain, even if the screen was unmounted in the meantime.
    final definiteRejection =
        error is FaucetException &&
        error.httpMethod == 'POST' &&
        error.endpointPath?.endsWith('/api/v1/claim') == true &&
        error.requestId != null &&
        const {
          'claim_rejected',
          'invalid_claim_admission_mode',
          'captcha_failed',
          'rate_limited',
          'daily_budget_exceeded',
          'origin_not_allowed',
        }.contains(error.code) &&
        const {400, 401, 403, 404, 422, 429}.contains(error.statusCode);
    // A rejection of a recovery cannot disprove the original ambiguous POST.
    if (reserved &&
        !previousUncertainty &&
        !result.hasValue &&
        (!postStarted || definiteRejection)) {
      try {
        await journal!.resolve(intent!);
        ref.read(faucetClaimUncertainKeyProvider.notifier).state = null;
      } catch (_) {
        // Durable uncertainty remains; never issue a replacement key.
      }
    }
    if (intent != null) ref.invalidate(faucetPendingClaimProvider);
    if ((intent == null || result.hasValue) &&
        postStarted &&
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
