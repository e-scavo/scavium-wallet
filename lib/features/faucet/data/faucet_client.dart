import 'package:scavium_wallet/features/faucet/domain/faucet_intent_6572.dart';
import 'dart:async';
import 'package:scavium_wallet/core/config/app_config.dart';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_claim_admission.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_claim_recovery.dart';

import 'package:http/http.dart' as http;
import 'package:scavium_wallet/features/faucet/domain/faucet_errors.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_models.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_models.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_catalog.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_mutation.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_campaign_funding.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_funding_reconciliation.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_funding_recovery.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_policy_6564.dart';

class FaucetClient {
  final http.Client client;
  final String baseUrl;
  final Duration timeout;

  /// Only wallet challenge and token registration/reverification use
  /// these longer route-specific budgets (Faucet Impl26/6571).
  final Duration challengeTimeout;
  final Duration registrationTimeout;

  const FaucetClient({
    required this.client,
    required this.baseUrl,
    this.timeout = const Duration(seconds: 15),
    this.challengeTimeout = const Duration(seconds: 20),
    this.registrationTimeout = const Duration(seconds: 40),
  });

  Future<bool> ownerContract6572() async => OwnerContract6572.advertised(
    await _getJson('/api/v1/config', expectedStatuses: const {200}),
    baseUrl,
  );

  Future<Map<String, dynamic>> issueOwnerIntent6572(
    OwnerIntent6572 intent,
    FaucetWalletProof proof,
  ) {
    if (intent['audience'] != audience6572(baseUrl) ||
        intent['owner_address'] != proof.walletAddress.toLowerCase() ||
        proof.challengeId.startsWith('wch_int_')) {
      invalid6572();
    }
    return _postJson(
      '/api/v1/wallet/intent-challenge',
      {
        'owner_address': intent['owner_address'],
        'wallet_challenge_id': proof.challengeId,
        'wallet_signature': proof.signature,
        'intent': intent.fields,
      },
      expectedStatuses: const {201},
      requestTimeout: challengeTimeout,
    );
  }

  Future<Map<String, dynamic>> executeOwnerIntent6572(
    OwnerIntent6572 intent,
    FaucetWalletProof proof,
  ) {
    if (intent['audience'] != audience6572(baseUrl)) invalid6572();
    final body = intent.body(proof);
    if (intent['operation'] == 'campaign_update') {
      return _putJson(
        intent.path,
        body,
        expectedStatuses: const {200},
        requestTimeout: registrationTimeout,
      );
    }
    return _postJson(
      intent.path,
      body,
      expectedStatuses:
          intent.deposit || intent['operation'] == 'campaign_create'
              ? const {201}
              : const {200},
      requestTimeout: registrationTimeout,
    );
  }

  Future<Map<String, dynamic>> readOwnerOperation6572(
    String key,
    FaucetWalletProof proof,
  ) {
    if (!key6572.hasMatch(key) ||
        !validOwnerAddress(proof.walletAddress) ||
        proof.challengeId.startsWith('wch_int_')) {
      invalid6572();
    }
    return _getJsonUri(
      _uri('/api/v1/wallet/operations/$key').replace(
        queryParameters: {
          'owner_address': proof.walletAddress,
          'wallet_challenge_id': proof.challengeId,
          'wallet_signature': proof.signature,
        },
      ),
      expectedStatuses: const {200},
      requestTimeout: challengeTimeout,
    );
  }

  Future<List<FaucetToken>> listTokens() async {
    final json = await _getJson(
      '/api/v1/tokens',
      expectedStatuses: const {200},
    );
    return FaucetTokenCatalogResponse.fromJson(json).tokens;
  }

  Future<FaucetClaimAdmission> claimAdmission() async =>
      FaucetClaimAdmission.fromJson(
        await _getJson('/api/v1/config', expectedStatuses: const {200}),
      );

  /// Public 6563 config; verify chain independently of the selected catalog.
  Future<int> claimChainId() async {
    final json = await _getJson(
      '/api/v1/config',
      expectedStatuses: const {200},
    );
    final chainId = json['chain_id'];
    if (chainId is! int || chainId <= 0) {
      throw const FaucetInvalidResponseError(
        'Faucet chain identity unavailable',
      );
    }
    return chainId;
  }

  /// Legacy omission is permitted only for an explicitly reviewed native
  /// default. The current public address status identifies that default.
  Future<String?> defaultClaimTokenId(String address) async {
    if (!validOwnerAddress(address)) {
      throw const FaucetException('Invalid claim recipient');
    }
    final json = await _getJson(
      '/api/v1/address/$address/status',
      expectedStatuses: const {200},
    );
    final id = json['default_token_id'];
    return id is String && validOwnerResourceId(id) ? id : null;
  }

  Future<FaucetCampaignCompatibility> campaignCompatibility(
    String tokenId,
    String campaignId,
  ) async {
    if (!validOwnerResourceId(tokenId) ||
        !validOwnerResourceId(campaignId) ||
        tokenId.trim() != tokenId ||
        campaignId.trim() != campaignId) {
      throw const FaucetException('Invalid public campaign pair');
    }
    final uri = _uri('/api/v1/campaigns/compatibility').replace(
      queryParameters: {'token_id': tokenId, 'campaign_id': campaignId},
    );
    final json = await _getJsonUri(uri, expectedStatuses: const {200});
    final result = FaucetCampaignCompatibility.fromJson(json);
    if (result.tokenId != tokenId || result.campaignId != campaignId) {
      throw const FaucetInvalidResponseError(
        'Campaign compatibility identity mismatch',
      );
    }
    return result;
  }

  Future<FaucetChallengeResponse> createChallenge(
    FaucetChallengeRequest request,
  ) async {
    final json = await _postJson(
      '/api/v1/wallet/challenge',
      request.toJson(),
      expectedStatuses: const {200, 201},
      requestTimeout: challengeTimeout,
    );
    return FaucetChallengeResponse.fromJson(json);
  }

  Future<FaucetClaimResponse> submitClaim(FaucetClaimRequest request) async {
    final key = request.idempotencyKey;
    if (key != null && !RegExp(r'^[a-zA-Z0-9._-]{1,128}$').hasMatch(key)) {
      throw const FaucetException('Invalid claim request key');
    }
    if (request.admissionMode == 'wallet_proof' &&
        (kIsWeb ||
            key == null ||
            request.walletChallengeId?.trim().isNotEmpty != true ||
            request.walletSignature?.trim().isNotEmpty != true)) {
      throw const FaucetException(
        'Signed admission requires native transport, key and wallet proof.',
      );
    }
    int? status;
    String? correlation;
    DateTime? observed;
    final json = await _postJson(
      '/api/v1/claim',
      request.toJson(),
      expectedStatuses:
          request.admissionMode == 'wallet_proof'
              ? const {202}
              : const {200, 201, 202},
      idempotencyKey: key,
      onResponse: (response) {
        status = response.statusCode;
        correlation = _safeRequestId(response.headers['x-request-id']);
        observed = DateTime.now().toUtc();
      },
    );
    if (request.admissionMode == 'wallet_proof' &&
        json['idempotency_key'] != null &&
        json['idempotency_key'] != key) {
      throw const FaucetInvalidResponseError('Claim response key mismatch.');
    }
    return FaucetClaimResponse.fromJson(
      json,
      httpStatus: status,
      requestId: correlation ?? _safeRequestId(json['request_id']),
      observedAtUtc: observed,
    );
  }

  /// Faucet 6568 read-only recovery. Never send a challenge or claim POST.
  /// The original key and invitation are headers, never URI parameters.
  Future<FaucetClaimResponse> recoverClaim({
    required FaucetClaimRecoveryScope scope,
    required String key,
    String? claimId,
  }) async {
    scope.validate();
    if (scope.baseUrl != baseUrl ||
        !RegExp(r'^wallet-claim-[a-f0-9]{32}$').hasMatch(key) ||
        (claimId != null && !validRecoveryClaimId(claimId))) {
      throw const FaucetException('Invalid saved claim recovery identity.');
    }
    final base = Uri.parse(baseUrl);
    if (base.scheme != 'https' &&
        !const {'localhost', '127.0.0.1', '::1'}.contains(base.host)) {
      throw const FaucetException(
        'Claim recovery requires HTTPS or a local test endpoint.',
      );
    }
    final uri =
        claimId != null
            ? _uri('/api/v1/claim/$claimId')
            : _uri('/api/v1/claim-result').replace(
              queryParameters: {
                'address': scope.address,
                'token_id': scope.tokenId,
                if (scope.campaignId.isNotEmpty)
                  'campaign_id': scope.campaignId,
              },
            );
    final request =
        http.Request('GET', uri)
          ..followRedirects = false
          ..headers.addAll({
            'Accept': 'application/json',
            'Cache-Control': 'no-store',
            if (claimId == null) 'Idempotency-Key': key,
            if (claimId == null && scope.invitation != null)
              'X-Claim-Invitation-Code': scope.invitation!,
          });
    late final http.Response response;
    try {
      response = await (() async =>
              http.Response.fromStream(await client.send(request)))()
          .timeout(timeout);
    } on TimeoutException {
      throw const FaucetTimeoutError(
        'Claim recovery timed out; retain the original journal.',
        httpMethod: 'GET',
      );
    } catch (_) {
      throw const FaucetNetworkError(
        'Claim recovery unavailable; retain the original journal.',
        httpMethod: 'GET',
      );
    }
    final body = _tryDecodeObject(response.body);
    final correlation =
        _safeRequestId(response.headers['x-request-id']) ??
        _safeRequestId(body['request_id']);
    if (response.statusCode != 200) {
      final rawCode = body['code'];
      final code =
          rawCode is String &&
                  RegExp(r'^[a-z][a-z0-9_]{0,79}$').hasMatch(rawCode)
              ? rawCode
              : null;
      throw FaucetException(
        'Claim result not established. Keep the saved claim and use only read-only recovery.',
        code: code,
        statusCode: response.statusCode,
        requestId: correlation,
        httpMethod: 'GET',
        endpointPath:
            claimId == null ? '/api/v1/claim-result' : '/api/v1/claim/{id}',
      );
    }
    try {
      // Do not accept numeric amounts, alias fields or malformed identity.
      for (final field in [
        'token_id',
        'token_type',
        'campaign_id',
        'tx_hash',
        'token_address',
        'token_symbol',
      ]) {
        final value = body[field];
        if (body.containsKey(field) &&
            (value is! String || value.trim() != value)) {
          throw const FaucetInvalidResponseError(
            'Invalid claim recovery response.',
          );
        }
      }
      if (body['id'] is! String ||
          body['address'] is! String ||
          body['amount_wei'] is! String ||
          body['token_id'] is! String ||
          body['token_type'] is! String ||
          body['status'] is! String ||
          (body.containsKey('campaign_id') && body['campaign_id'] is! String) ||
          (body.containsKey('tx_hash') && body['tx_hash'] is! String) ||
          (body.containsKey('token_address') &&
              body['token_address'] is! String) ||
          (body.containsKey('token_symbol') &&
              body['token_symbol'] is! String) ||
          (body.containsKey('token_decimals') &&
              body['token_decimals'] is! int) ||
          (body.containsKey('idempotency_key') &&
              body['idempotency_key'] != key)) {
        throw const FaucetInvalidResponseError(
          'Invalid claim recovery response.',
        );
      }
      final result = FaucetClaimResponse.fromJson(
        body,
        httpStatus: 200,
        requestId: correlation,
        observedAtUtc: DateTime.now().toUtc(),
      );
      scope.requireResponse(result, knownId: claimId);
      return result;
    } catch (_) {
      throw FaucetInvalidResponseError(
        'Claim recovery response identity or amount mismatch.',
        statusCode: 200,
        requestId: correlation,
        httpMethod: 'GET',
      );
    }
  }

  // Faucet 6569 discovery. A provisional publication is NOT a distribution
  // authorization; these lists must never replace the live claim checks.
  Future<List<FaucetCatalogToken>> catalogTokens({
    int limit = 20,
    int offset = 0,
  }) async {
    _catalogPageValidate(limit, offset);
    final uri = _uri(
      '/api/v1/catalog/tokens',
    ).replace(queryParameters: {'limit': '$limit', 'offset': '$offset'});
    final json = await _getJsonUri(uri, expectedStatuses: const {200});
    return catalogRows(json, 'tokens', FaucetCatalogToken.fromJson);
  }

  Future<List<FaucetCatalogCampaign>> catalogCampaigns(
    String tokenId, {
    String? address,
    int limit = 20,
    int offset = 0,
  }) async {
    _catalogPageValidate(limit, offset);
    if (!validOwnerResourceId(tokenId) ||
        (address != null && !validOwnerAddress(address))) {
      throw const FaucetException('Invalid catalog campaign search');
    }
    final uri = _uri('/api/v1/catalog/campaigns').replace(
      queryParameters: {
        'token_id': tokenId,
        if (address != null) 'address': address,
        'limit': '$limit',
        'offset': '$offset',
      },
    );
    final json = await _getJsonUri(uri, expectedStatuses: const {200});
    final rows = catalogRows(json, 'campaigns', FaucetCatalogCampaign.fromJson);
    if (rows.any((c) => c.tokenId != tokenId)) {
      throw const FaucetInvalidResponseError(
        'Public campaign catalog identity mismatch',
      );
    }
    return rows;
  }

  void _catalogPageValidate(int limit, int offset) {
    if (limit < 1 || limit > 100 || offset < 0 || offset > 1000000) {
      throw ArgumentError('Invalid Faucet catalog pagination');
    }
  }

  Future<List<T>> _ownerCatalogRows<T>(
    String path,
    String key,
    FaucetWalletProof proof,
    T Function(Map<String, dynamic>) decode, {
    int limit = 20,
    int offset = 0,
  }) async {
    _catalogPageValidate(limit, offset);
    if (!validOwnerAddress(proof.walletAddress) ||
        proof.challengeId.isEmpty ||
        proof.signature.isEmpty) {
      throw const FaucetInvalidSignatureError('Invalid catalog owner proof');
    }
    // Query carries a one-use proof. Do not retain, log or report the full URL.
    final uri = _uri(path).replace(
      queryParameters: {
        'owner_address': proof.walletAddress,
        'wallet_challenge_id': proof.challengeId,
        'wallet_signature': proof.signature,
        'limit': '$limit',
        'offset': '$offset',
      },
    );
    final json = await _getJsonUri(uri, expectedStatuses: const {200});
    return catalogRows(json, key, decode);
  }

  Future<List<FaucetCatalogToken>> ownerCatalogTokens(
    FaucetWalletProof proof, {
    int limit = 20,
    int offset = 0,
  }) => _ownerCatalogRows(
    '/api/v1/wallet/tokens',
    'tokens',
    proof,
    (raw) {
      final token = FaucetCatalogToken.fromJson(raw);
      final lifecycle = token.ownerLifecycle;
      if (lifecycle?.managed == true) {
        lifecycle!.requireScope(
          proof.walletAddress,
          AppConfig.current.chainId,
          token.id,
        );
      }
      return token;
    },
    limit: limit,
    offset: offset,
  );

  Future<List<FaucetOwnerRegistrationEntry>> ownerCatalogRegistrations(
    FaucetWalletProof proof, {
    int limit = 20,
    int offset = 0,
  }) => _ownerCatalogRows(
    '/api/v1/wallet/token-registrations',
    'registrations',
    proof,
    FaucetOwnerRegistrationEntry.fromJson,
    limit: limit,
    offset: offset,
  );

  Future<List<FaucetOwnerInvitation>> ownerCampaignInvitations(
    String campaignId,
    FaucetWalletProof proof, {
    int limit = 20,
    int offset = 0,
  }) {
    if (!validOwnerResourceId(campaignId)) {
      throw const FaucetException('Invalid invitation campaign');
    }
    return _ownerCatalogRows(
      '/api/v1/wallet/campaigns/$campaignId/invitations',
      'invitations',
      proof,
      FaucetOwnerInvitation.fromJson,
      limit: limit,
      offset: offset,
    );
  }

  Future<List<FaucetOwnerAllowlistEntry>> ownerCampaignAllowlist(
    String campaignId,
    FaucetWalletProof proof, {
    int limit = 20,
    int offset = 0,
  }) {
    if (!validOwnerResourceId(campaignId)) {
      throw const FaucetException('Invalid allowlist campaign');
    }
    return _ownerCatalogRows(
      '/api/v1/wallet/campaigns/$campaignId/allowlist',
      'allowlist',
      proof,
      FaucetOwnerAllowlistEntry.fromJson,
      limit: limit,
      offset: offset,
    );
  }

  Future<List<FaucetOwnerClaimEntry>> ownerCampaignClaims(
    String campaignId,
    FaucetWalletProof proof, {
    int limit = 20,
    int offset = 0,
  }) {
    if (!validOwnerResourceId(campaignId)) {
      throw const FaucetException('Invalid claim history campaign');
    }
    return _ownerCatalogRows(
      '/api/v1/wallet/campaigns/$campaignId/claims',
      'claims',
      proof,
      (raw) {
        final claim = FaucetOwnerClaimEntry.fromJson(raw);
        if (claim.campaignId != campaignId) {
          throw const FaucetInvalidResponseError(
            'Owner claim response belongs to a different campaign',
          );
        }
        return claim;
      },
      limit: limit,
      offset: offset,
    );
  }

  /// Only the three allowlisted Faucet 6569 owner mutation routes. A validated
  /// signed acknowledgement is required before the journal may be cleared.
  Future<FaucetOwnerMutationResult> mutateOwnerCatalog(
    FaucetOwnerMutationIntent intent,
    FaucetWalletProof proof,
  ) async {
    intent.validate();
    if (intent.baseUrl != baseUrl ||
        proof.challengeId.isEmpty ||
        proof.signature.isEmpty ||
        proof.walletAddress.toLowerCase() !=
            intent.ownerAddress.toLowerCase()) {
      throw const FaucetInvalidSignatureError('Owner proof identity mismatch');
    }
    final body = <String, dynamic>{
      ...intent.payload,
      'request_key': intent.requestKey,
      'owner_address': intent.ownerAddress,
      'wallet_challenge_id': proof.challengeId,
      'wallet_signature': proof.signature,
    };
    final json =
        intent.method == 'PUT'
            ? await _putJson(intent.path, body, expectedStatuses: const {200})
            : await _postJson(intent.path, body, expectedStatuses: const {200});
    return FaucetOwnerMutationResult.fromJson(json);
  }

  // Faucet impl26/6558 owner endpoints. Each operation has a fresh proof.
  Future<FaucetOwnerTokenRegistration> registerOwnerToken(
    FaucetOwnerTokenRegistrationRequest request,
    FaucetWalletProof proof,
  ) async {
    final json = await _postJson(
      '/api/v1/wallet/tokens/register',
      request.toJson(proof),
      expectedStatuses: const {202},
      requestTimeout: registrationTimeout,
    );
    return FaucetOwnerTokenRegistration.fromJson(json);
  }

  /// Explicit owner-only 6571 re-verification of ONE existing registration.
  /// Does not submit a new registration and must never retry automatically.
  /// The HTTP 200 response is the lower-case OwnerRegistration6569 DTO, not
  /// the upper-case JSON of the original 202 registration POST.
  Future<FaucetOwnerRegistrationEntry> reverifyOwnerRegistration(
    String registrationId,
    FaucetWalletProof proof,
  ) async {
    if (!validOwnerResourceId(registrationId) ||
        !validOwnerAddress(proof.walletAddress) ||
        proof.challengeId.isEmpty ||
        proof.signature.isEmpty) {
      throw const FaucetInvalidSignatureError(
        'Invalid re-verification identity or wallet proof',
      );
    }
    final json = await _postJson(
      '/api/v1/wallet/token-registrations/$registrationId/reverify',
      <String, dynamic>{
        'owner_address': proof.walletAddress,
        'wallet_challenge_id': proof.challengeId,
        'wallet_signature': proof.signature,
      },
      expectedStatuses: const {200},
      requestTimeout: registrationTimeout,
    );
    final entry = FaucetOwnerRegistrationEntry.fromJson(json);
    if (entry.id != registrationId || entry.status != 'approved') {
      throw const FaucetInvalidResponseError(
        'Re-verification response identity or status mismatch',
      );
    }
    return entry;
  }

  Future<List<FaucetOwnerCampaign>> listOwnerCampaigns(
    FaucetWalletProof proof, {
    int limit = 50,
    int offset = 0,
  }) async {
    if (limit < 1 || limit > 100 || offset < 0) {
      throw ArgumentError('Invalid owner campaign pagination');
    }
    // The existing 6558 backend requires one-time signed proof in GET query.
    // Never log/cache this URL. A POST proof-body endpoint is requested for
    // Faucet 6559+; do not silently substitute an admin API here.
    final uri = _uri('/api/v1/wallet/campaigns').replace(
      queryParameters: {
        'owner_address': proof.walletAddress,
        'wallet_challenge_id': proof.challengeId,
        'wallet_signature': proof.signature,
        'limit': '$limit',
        'offset': '$offset',
      },
    );
    final json = await _getJsonUri(uri, expectedStatuses: const {200});
    final rows = json['campaigns'];
    if (rows == null) return const <FaucetOwnerCampaign>[];
    if (rows is! List) {
      throw const FaucetInvalidResponseError('Invalid owner campaign list');
    }
    return List<FaucetOwnerCampaign>.unmodifiable(
      rows.map((row) {
        if (row is! Map) {
          throw const FaucetInvalidResponseError('Invalid owner campaign row');
        }
        final campaign = FaucetOwnerCampaign.fromJson(
          Map<String, dynamic>.from(row),
        );
        if (!validOwnerAddress(campaign.ownerAddress) ||
            campaign.ownerAddress.toLowerCase() !=
                proof.walletAddress.toLowerCase()) {
          throw const FaucetInvalidResponseError(
            'Owner campaign response belongs to a different account',
          );
        }
        final lifecycle = campaign.ownerLifecycle;
        if (lifecycle?.managed == true) {
          lifecycle!.requireScope(
            proof.walletAddress,
            AppConfig.current.chainId,
            campaign.tokenId,
            campaignId: campaign.id,
          );
        }
        return campaign;
      }),
    );
  }

  Future<FaucetOwnerCampaign> createOwnerCampaign(
    FaucetOwnerCampaignRequest request,
    FaucetWalletProof proof,
  ) async {
    final json = await _postJson(
      '/api/v1/wallet/campaigns',
      request.toJson(proof),
      expectedStatuses: const {201},
      requestTimeout: registrationTimeout,
    );
    return FaucetOwnerCampaign.fromJson(json);
  }

  Future<FaucetOwnerCampaign> updateOwnerCampaign(
    FaucetOwnerCampaignRequest request,
    FaucetWalletProof proof,
  ) async {
    final json = await _putJson(
      '/api/v1/wallet/campaigns/${request.id}',
      request.toJson(proof),
      expectedStatuses: const {200},
      requestTimeout: registrationTimeout,
    );
    return FaucetOwnerCampaign.fromJson(json);
  }

  Future<void> disableOwnerCampaign({
    required String ownerAddress,
    required String id,
    required FaucetWalletProof proof,
    required String requestKey,
  }) async {
    if (!validOwnerAddress(ownerAddress) ||
        !validOwnerResourceId(id) ||
        !validOwnerResourceId(requestKey)) {
      throw ArgumentError('Invalid owner campaign disable request');
    }
    if (ownerAddress.toLowerCase() != proof.walletAddress.toLowerCase()) {
      throw const FaucetInvalidSignatureError('Owner wallet mismatch');
    }
    final json = await _postJson(
      '/api/v1/wallet/campaigns/$id/disable',
      {
        'id': id,
        'owner_address': ownerAddress,
        'wallet_challenge_id': proof.challengeId,
        'wallet_signature': proof.signature,
        'request_key': requestKey,
      },
      expectedStatuses: const {200},
      requestTimeout: registrationTimeout,
    );
    if (json['status'] != 'disabled' || json['id'] != id) {
      throw const FaucetInvalidResponseError(
        'Invalid campaign disable response',
      );
    }
  }

  // Faucet Impl26/6562. Distinct from global-admin wallet endpoints.
  // This funding API is DEV-only until Faucet 6562 is deployed in TESTNET.
  Future<FaucetCampaignFunding> getOwnerCampaignFunding(
    String campaignId,
    FaucetWalletProof proof,
  ) async {
    if (!validOwnerResourceId(campaignId) ||
        !validOwnerAddress(proof.walletAddress)) {
      throw ArgumentError('Invalid owner campaign funding query');
    }
    // A one-use proof in the query: never log, cache or expose this URI.
    final uri = _uri('/api/v1/wallet/campaigns/$campaignId/funding').replace(
      queryParameters: <String, String>{
        'owner_address': proof.walletAddress,
        'wallet_challenge_id': proof.challengeId,
        'wallet_signature': proof.signature,
      },
    );
    final json = await _getJsonUri(
      uri,
      expectedStatuses: const {200},
      requestTimeout: registrationTimeout,
    );
    final snapshot = FaucetCampaignFunding.fromJson(json);
    if (snapshot.campaignId != campaignId) {
      throw const FaucetInvalidResponseError(
        'Funding response campaign identity mismatch',
      );
    }
    return snapshot;
  }

  /// Exact-hash ledger lookup. Never turn 404, 409, 503 or malformed
  /// responses into absence. Do not retain the one-use proof URI.
  Future<FaucetFundingReconciliation> getOwnerFundingDepositStatus(
    FaucetFundingRecoveryRecord expected,
    FaucetWalletProof proof,
  ) async {
    final request = expected.request;
    request.validate();
    if (!expected.submissionBlocked ||
        request.ownerAddress.toLowerCase() !=
            proof.walletAddress.toLowerCase() ||
        proof.challengeId.isEmpty ||
        proof.signature.isEmpty) {
      throw const FaucetInvalidSignatureError(
        'Invalid funding reconciliation proof or scope',
      );
    }
    final uri = _uri(
      '/api/v1/wallet/campaigns/${request.campaignId}/funding/deposits/${request.txHash.toLowerCase()}',
    ).replace(
      queryParameters: <String, String>{
        'owner_address': proof.walletAddress,
        'wallet_challenge_id': proof.challengeId,
        'wallet_signature': proof.signature,
        'asset': request.asset,
      },
    );
    final json = await _getJsonUri(
      uri,
      expectedStatuses: const {200},
      requestTimeout: challengeTimeout,
    );
    try {
      return FaucetFundingReconciliation.fromJson(json, expected);
    } on FaucetInvalidResponseError {
      throw FaucetInvalidResponseError(
        'Funding reconciliation response identity or amount is invalid',
        statusCode: 200,
        endpointPath: uri.path,
        httpMethod: 'GET',
      );
    }
  }

  /// Register an already-confirmed direct owner deposit (not a transfer).
  /// Never retry automatically after timeout/503/unknown outcome. A 201 may
  /// contain credited_chain_snapshot_pending: the ledger is committed.
  Future<FaucetFundingDepositResult> registerOwnerCampaignFundingDeposit(
    FaucetFundingDepositRequest request,
    FaucetWalletProof proof,
  ) async {
    final body = request.toJson(
      proofAddress: proof.walletAddress,
      challengeId: proof.challengeId,
      signature: proof.signature,
    );
    final json = await _postJson(
      '/api/v1/wallet/campaigns/${request.campaignId}/funding/deposits',
      body,
      expectedStatuses: const {201},
      requestTimeout: registrationTimeout,
    );
    return FaucetFundingDepositResult.fromCreatedResponse(
      json,
      request.campaignId,
    );
  }

  Future<Map<String, dynamic>> _getJson(
    String path, {
    required Set<int> expectedStatuses,
  }) async {
    return _getJsonUri(_uri(path), expectedStatuses: expectedStatuses);
  }

  Future<Map<String, dynamic>> _getJsonUri(
    Uri uri, {
    required Set<int> expectedStatuses,
    Duration? requestTimeout,
  }) async {
    late final http.Response response;
    try {
      response = await client
          .get(
            uri,
            headers: const <String, String>{'Accept': 'application/json'},
          )
          .timeout(requestTimeout ?? timeout);
    } on TimeoutException {
      throw FaucetTimeoutError(
        'Faucet request timed out',
        endpointPath: uri.path,
        httpMethod: 'GET',
      );
    } on http.ClientException catch (_) {
      // A GET owner-campaign URI carries a one-use proof in its query.
      // Never retain it in an error via ClientException.message.
      throw FaucetNetworkError(
        'Faucet network error',
        endpointPath: uri.path,
        httpMethod: 'GET',
      );
    } catch (_) {
      throw FaucetNetworkError(
        'Faucet network error',
        endpointPath: uri.path,
        httpMethod: 'GET',
      );
    }

    if (!expectedStatuses.contains(response.statusCode)) {
      final decoded = _tryDecodeObject(response.body);
      throw _mapHttpError(
        response.statusCode,
        decoded,
        endpointPath: uri.path,
        httpMethod: 'GET',
      );
    }

    return _decodeObject(utf8.decode(response.bodyBytes));
  }

  Future<Map<String, dynamic>> _postJson(
    String path,
    Map<String, dynamic> body, {
    required Set<int> expectedStatuses,
    String? idempotencyKey,
    void Function(http.Response)? onResponse,
    Duration? requestTimeout,
  }) async {
    final uri = _uri(path);

    late final http.Response response;
    try {
      response = await client
          .post(
            uri,
            headers: <String, String>{
              'Accept': 'application/json',
              'Content-Type': 'application/json',
              if (idempotencyKey != null) 'Idempotency-Key': idempotencyKey,
            },
            body: jsonEncode(body),
          )
          .timeout(requestTimeout ?? timeout);
    } on TimeoutException {
      throw FaucetTimeoutError(
        'Faucet request timed out',
        endpointPath: uri.path,
        httpMethod: 'POST',
      );
    } on http.ClientException catch (_) {
      // A GET owner-campaign URI carries a one-use proof in its query.
      // Never retain it in an error via ClientException.message.
      throw FaucetNetworkError(
        'Faucet network error',
        endpointPath: uri.path,
        httpMethod: 'POST',
      );
    } catch (_) {
      throw FaucetNetworkError(
        'Faucet network error',
        endpointPath: uri.path,
        httpMethod: 'POST',
      );
    }

    if (!expectedStatuses.contains(response.statusCode)) {
      final decoded = Map<String, dynamic>.from(
        _tryDecodeObject(response.body),
      );
      final correlation = _safeRequestId(response.headers['x-request-id']);
      if (correlation != null &&
          _safeRequestId(decoded['request_id']) == null) {
        decoded['request_id'] = correlation;
      }
      throw _mapHttpError(
        response.statusCode,
        decoded,
        endpointPath: uri.path,
        httpMethod: 'POST',
        retryAfter: response.headers['retry-after'],
      );
    }

    onResponse?.call(response);
    return _decodeObject(utf8.decode(response.bodyBytes));
  }

  Future<Map<String, dynamic>> _putJson(
    String path,
    Map<String, dynamic> body, {
    required Set<int> expectedStatuses,
    Duration? requestTimeout,
  }) async {
    final uri = _uri(path);
    late final http.Response response;
    try {
      response = await client
          .put(
            uri,
            headers: const <String, String>{
              'Accept': 'application/json',
              'Content-Type': 'application/json',
            },
            body: jsonEncode(body),
          )
          .timeout(requestTimeout ?? timeout);
    } on TimeoutException {
      throw FaucetTimeoutError(
        'Faucet request timed out',
        endpointPath: uri.path,
        httpMethod: 'PUT',
      );
    } on http.ClientException catch (_) {
      throw FaucetNetworkError(
        'Faucet network error',
        endpointPath: uri.path,
        httpMethod: 'PUT',
      );
    } catch (_) {
      throw FaucetNetworkError(
        'Faucet network error',
        endpointPath: uri.path,
        httpMethod: 'PUT',
      );
    }
    if (!expectedStatuses.contains(response.statusCode)) {
      throw _mapHttpError(
        response.statusCode,
        _tryDecodeObject(response.body),
        endpointPath: uri.path,
        httpMethod: 'PUT',
      );
    }
    return _decodeObject(utf8.decode(response.bodyBytes));
  }

  Uri _uri(String path) {
    final trimmed = baseUrl.trim();
    if (trimmed.isEmpty) {
      throw const FaucetInvalidResponseError(
        'Faucet base URL is not configured',
      );
    }

    final base = Uri.parse(trimmed);
    final basePath = base.path.replaceAll(RegExp(r'/+$'), '');
    final requestPath = path.startsWith('/') ? path : '/$path';
    return base.replace(path: '$basePath$requestPath');
  }

  Map<String, dynamic> _decodeObject(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
      throw const FaucetInvalidResponseError(
        'Faucet returned a non-object JSON response',
      );
    } on FaucetInvalidResponseError {
      rethrow;
    } catch (_) {
      throw const FaucetInvalidResponseError('Faucet returned invalid JSON');
    }
  }

  Map<String, dynamic> _tryDecodeObject(String body) {
    if (body.trim().isEmpty) return const <String, dynamic>{};
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
    } catch (_) {
      // Error bodies may be HTML/plain-text when a proxy fails. Preserve the
      // HTTP status mapping instead of leaking raw backend/proxy payloads.
    }
    return const <String, dynamic>{};
  }

  String? _safeRequestId(Object? value) =>
      value is String &&
              RegExp(r'^(?:[a-f0-9]{32}|[0-9]{13,20})$').hasMatch(value)
          ? value
          : null;

  FaucetException _mapHttpError(
    int statusCode,
    Map<String, dynamic> body, {
    required String endpointPath,
    required String httpMethod,
    String? retryAfter,
  }) {
    // The Go ErrorEnvelope has a top-level request_id. Keep only a
    // conservative correlation ID; never copy server messages or proof fields.
    final rawRequestId = body['request_id'];
    final requestId =
        rawRequestId is String &&
                RegExp(
                  r'^(?:[a-f0-9]{32}|[0-9]{13,20})$',
                ).hasMatch(rawRequestId)
            ? rawRequestId
            : null;
    final code = body['code'] is String ? body['code'] as String : null;
    final message =
        body['message'] is String ? body['message'] as String : null;
    final details =
        body['details'] is Map
            ? Map<String, dynamic>.from(body['details'] as Map)
            : <String, dynamic>{};
    if (statusCode == 503 &&
        code == 'claim_unavailable' &&
        httpMethod == 'POST' &&
        endpointPath.endsWith('/api/v1/claim') &&
        details['outcome'] == 'claim_committed' &&
        details['recovery_required'] == true) {
      final id = details['claim_id'];
      return FaucetServerError(
        'Claim committed; recover its existing result.',
        code: code,
        statusCode: statusCode,
        requestId: requestId,
        endpointPath: endpointPath,
        httpMethod: httpMethod,
        details: {
          'outcome': 'claim_committed',
          'recovery_required': true,
          if (id is String && validRecoveryClaimId(id)) 'claim_id': id,
        },
      );
    }
    final reason =
        details['reason'] is String ? details['reason'] as String : '';
    final normalized = '${code ?? ''} ${message ?? ''} $reason'.toLowerCase();
    if (statusCode == 429 && code == 'wallet_challenge_rate_limited') {
      final delay = int.tryParse(retryAfter ?? '');
      return FaucetRateLimitedError(
        'Faucet challenge issuance is rate limited.',
        code: code,
        statusCode: statusCode,
        requestId: requestId,
        endpointPath: endpointPath,
        httpMethod: httpMethod,
        details: {if (delay != null && delay > 0) 'retry_after_seconds': delay},
      );
    }
    const admissionReasons = <String, String>{
      'wallet_proof_admission_disabled':
          'Signed Faucet admission is disabled. Refresh policy.',
      'captcha_required_for_browser': 'Browser claims require CAPTCHA.',
      'wallet_proof_incomplete': 'Faucet wallet proof is incomplete.',
      'wallet_proof_admission_unavailable':
          'Signed Faucet admission unavailable. Do not retry automatically.',
      'invalid_claim_admission_policy': 'Faucet admission policy unavailable.',
    };
    if (admissionReasons.containsKey(reason) ||
        code == 'invalid_claim_admission_mode') {
      return FaucetException(
        admissionReasons[reason] ?? 'Invalid Faucet admission mode.',
        code: code,
        statusCode: statusCode,
        requestId: requestId,
        endpointPath: endpointPath,
        httpMethod: httpMethod,
      );
    }
    const messages6564 = <String, String>{
      'invalid_campaign_pair': 'Invalid public token and campaign pair.',
      'campaign_pair_not_found':
          'Public campaign pair not found or incompatible.',
      'campaign_compatibility_unavailable':
          'Campaign compatibility unavailable. Check again manually.',
      'funding_policy_stale':
          'Funding policy expired or rotated. Refresh funding.',
      'funding_deposit_unconfirmed':
          'Deposit lacks required canonical confirmations.',
      'funding_deposit_already_credited':
          'Deposit already credited. Reconcile without replay.',
      'funding_deposit_invalid': 'Deposit evidence rejected.',
      'funding_deposit_attribution_conflict':
          'Deposit attribution conflicts with this funding scope.',
    };
    if (messages6564.containsKey(code)) {
      return FaucetException(
        messages6564[code]!,
        code: code,
        statusCode: statusCode,
        requestId: requestId,
        endpointPath: endpointPath,
        httpMethod: httpMethod,
      );
    }

    if (code == 'origin_not_allowed' ||
        statusCode == 403 && normalized.contains('origin')) {
      return FaucetOriginNotAllowedError(
        'Faucet origin not allowed',
        code: code,
        statusCode: statusCode,
        requestId: requestId,
        endpointPath: endpointPath,
        httpMethod: httpMethod,
        details: details,
      );
    }
    if (normalized.contains('expired')) {
      return FaucetExpiredChallengeError(
        'Faucet wallet challenge expired',
        code: code,
        statusCode: statusCode,
        requestId: requestId,
        endpointPath: endpointPath,
        httpMethod: httpMethod,
        details: details,
      );
    }
    if (normalized.contains('invalid_wallet_challenge') ||
        normalized.contains('wallet challenge')) {
      return FaucetInvalidChallengeError(
        'Faucet wallet challenge is invalid, expired, or already used',
        code: code,
        statusCode: statusCode,
        requestId: requestId,
        endpointPath: endpointPath,
        httpMethod: httpMethod,
        details: details,
      );
    }
    if (normalized.contains('invalid_wallet_signature') ||
        normalized.contains('wallet_signature_mismatch') ||
        normalized.contains('wallet_signature') ||
        normalized.contains('signature')) {
      return FaucetInvalidSignatureError(
        'Faucet wallet signature was rejected',
        code: code,
        statusCode: statusCode,
        requestId: requestId,
        endpointPath: endpointPath,
        httpMethod: httpMethod,
        details: details,
      );
    }
    if (code == 'invalid_token' || normalized.contains('invalid_token')) {
      return FaucetInvalidTokenError(
        'Selected Faucet token is invalid or unavailable',
        code: code,
        statusCode: statusCode,
        requestId: requestId,
        endpointPath: endpointPath,
        httpMethod: httpMethod,
        details: details,
      );
    }
    if (code == 'daily_budget_exceeded' || normalized.contains('budget')) {
      return FaucetBudgetExceededError(
        'Faucet daily budget exceeded',
        code: code,
        statusCode: statusCode,
        requestId: requestId,
        endpointPath: endpointPath,
        httpMethod: httpMethod,
        details: details,
      );
    }
    if (code == 'captcha_failed' || normalized.contains('captcha')) {
      return FaucetCaptchaRequiredError(
        'Faucet captcha failed or is required',
        code: code,
        statusCode: statusCode,
        requestId: requestId,
        endpointPath: endpointPath,
        httpMethod: httpMethod,
        details: details,
      );
    }
    if (code == 'rate_limited' || statusCode == 429) {
      if (normalized.contains('cooldown')) {
        return FaucetCooldownError(
          'Faucet cooldown is active',
          code: code,
          statusCode: statusCode,
          requestId: requestId,
          endpointPath: endpointPath,
          httpMethod: httpMethod,
          details: details,
        );
      }
      return FaucetRateLimitedError(
        'Faucet rate limit is active',
        code: code,
        statusCode: statusCode,
        requestId: requestId,
        endpointPath: endpointPath,
        httpMethod: httpMethod,
        details: details,
      );
    }
    if (statusCode >= 500 || code == 'faucet_unavailable') {
      return FaucetServerError(
        'Faucet server error',
        code: code,
        statusCode: statusCode,
        requestId: requestId,
        endpointPath: endpointPath,
        httpMethod: httpMethod,
        details: details,
      );
    }

    return FaucetException(
      endpointPath.endsWith('/api/v1/claim') ||
              endpointPath.endsWith('/api/v1/wallet/challenge')
          ? 'Faucet request rejected.'
          : message ?? 'Faucet request failed',
      code: code,
      statusCode: statusCode,
      requestId: requestId,
      endpointPath: endpointPath,
      httpMethod: httpMethod,
      details: details,
    );
  }
}
