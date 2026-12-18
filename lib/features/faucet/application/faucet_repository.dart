import 'package:flutter/foundation.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_claim_journal.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_claim_admission.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_claim_recovery.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:scavium_wallet/core/config/app_config.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_wallet_proof_service.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_client.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_errors.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_models.dart';
import 'package:scavium_wallet/features/wallet/data/wallet_repository_impl.dart';
import 'package:scavium_wallet/features/lock/application/app_lock_state_controller.dart';
import 'package:scavium_wallet/features/wallet/application/wallet_controller.dart';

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
  // The proof may cross multiple awaits (challenge, profile and key reads).
  // Never continue a pending intent after a lock/unlock or account transition,
  // even when the same account has become active again.
  var revision = 0;
  ref.listen(appLockStateControllerProvider, (previous, next) {
    if (previous != next) revision++;
  });
  ref.listen(walletControllerProvider, (previous, next) {
    if (previous?.valueOrNull?.activeAccount.address !=
        next.valueOrNull?.activeAccount.address) {
      revision++;
    }
  });
  void Function() captureContext() {
    final initial = revision;
    void assertCurrent() {
      if (initial != revision || ref.read(appLockStateControllerProvider)) {
        throw const FaucetInvalidSignatureError(
          'Wallet locked or active account changed during Faucet proof',
        );
      }
    }

    assertCurrent();
    return assertCurrent;
  }

  return FaucetWalletProofService(
    client: ref.read(faucetClientProvider),
    signer: RepositoryFaucetWalletMessageSigner(
      walletRepository: ref.read(walletRepositoryProvider),
      captureContext: captureContext,
    ),
    captureContext: captureContext,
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
    if (recover ||
        state.isLoading ||
        memoryKey != null ||
        intent == null ||
        assertCurrent == null ||
        assertResponse == null) {
      throw const FaucetException(
        'A Faucet claim is in progress or requires reconciliation.',
      );
    }
    state = const AsyncLoading();
    var postStarted = false;
    var reserved = false;
    final journal = ref.read(faucetClaimJournalProvider);
    final result = await AsyncValue.guard(() async {
      intent.requireRequest(request);
      await journal.requireNewIntent(intent);
      final response = await ref
          .read(faucetRepositoryProvider)
          .claim(
            request,
            assertCurrent: assertCurrent,
            beforePost: () async {
              if (beforePost != null) await beforePost();
              assertCurrent();
              await journal.reserve(intent, recover: false);
              reserved = true;
              ref.read(faucetClaimUncertainKeyProvider.notifier).state =
                  intent.key;
            },
            onPostStarted: () {
              postStarted = true;
              ref.read(faucetClaimUncertainKeyProvider.notifier).state =
                  intent.key;
            },
          );
      assertResponse(response);
      await journal.resolve(intent, response: response);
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
    if (reserved && !result.hasValue && (!postStarted || definiteRejection)) {
      try {
        await journal.resolve(intent);
        ref.read(faucetClaimUncertainKeyProvider.notifier).state = null;
      } catch (_) {
        // Durable uncertainty remains; never issue a replacement key.
      }
    }
    if (reserved && postStarted && !result.hasValue && !definiteRejection) {
      try {
        await journal.recordFailure(intent, error!);
      } catch (_) {
        // The pre-POST durable record remains authoritative and blocks writes.
      }
    }
    ref.invalidate(faucetPendingClaimProvider);
    ref.invalidate(faucetLastAcknowledgedClaimProvider);
    if (result.hasValue && terminalRecoveryClaim(result.requireValue.status)) {
      ref.read(faucetClaimUncertainKeyProvider.notifier).state = null;
    }
    state = result;
    return result.requireValue;
  }

  /// Explicit lookup only; no admission, challenge, sign or POST.
  Future<FaucetClaimResponse> recoverExisting(
    FaucetClaimIntent intent, {
    required String activeAddress,
    required int chainId,
    required void Function() assertCurrent,
  }) async {
    if (state.isLoading) {
      throw const FaucetException('Claim operation in progress.');
    }
    final memory = ref.read(faucetClaimUncertainKeyProvider);
    if (memory != null && memory != intent.key) {
      throw const FaucetException('Claim journal changed.');
    }
    final journal = ref.read(faucetClaimJournalProvider);
    final client = ref.read(faucetRepositoryProvider).client;
    state = const AsyncLoading();
    final result = await AsyncValue.guard(() async {
      assertCurrent();
      final scope = intent.scope;
      if (scope == null) {
        throw const FaucetException(
          'Restore the original reviewed context first.',
        );
      }
      scope.requireCurrent(client.baseUrl, chainId, activeAddress);
      return journal.reconcile(intent, (saved) async {
        final original = saved.scope!;
        original.requireCurrent(client.baseUrl, chainId, activeAddress);
        assertCurrent();
        if (await client.claimChainId() != chainId) {
          throw const FaucetException(
            'Faucet network differs from the original claim.',
          );
        }
        assertCurrent();
        final response = await client.recoverClaim(
          scope: original,
          key: saved.key,
          claimId: saved.claimId,
        );
        assertCurrent();
        return response;
      });
    });
    ref.invalidate(faucetPendingClaimProvider);
    ref.invalidate(faucetLastAcknowledgedClaimProvider);
    if (result.hasValue && terminalRecoveryClaim(result.requireValue.status)) {
      ref.read(faucetClaimUncertainKeyProvider.notifier).state = null;
    }
    state = result;
    return result.requireValue;
  }
}
