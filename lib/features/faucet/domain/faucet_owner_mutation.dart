import 'dart:convert';
import 'dart:math';

import 'package:scavium_wallet/features/faucet/domain/faucet_errors.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_models.dart';
import 'package:web3dart/crypto.dart';

/// The stored payload is exact and excludes one-use proof and signatures.
class FaucetOwnerMutationIntent {
  final String baseUrl, ownerAddress, path, method, requestKey;
  final int chainId;
  final Map<String, dynamic> payload;

  const FaucetOwnerMutationIntent({
    required this.baseUrl,
    required this.ownerAddress,
    required this.chainId,
    required this.path,
    required this.method,
    required this.requestKey,
    required this.payload,
  });

  factory FaucetOwnerMutationIntent.token({
    required String baseUrl,
    required String owner,
    required int chain,
    required String tokenId,
    String? description,
    String? website,
    bool? published,
  }) {
    return FaucetOwnerMutationIntent(
      baseUrl: baseUrl,
      ownerAddress: owner,
      chainId: chain,
      path: '/api/v1/wallet/tokens/$tokenId',
      method: 'PUT',
      requestKey: newCatalogMutationKey(),
      payload: {
        'action': 'update',
        if (description != null) 'description': description,
        if (website != null) 'website': website,
        if (published != null) 'published': published,
      },
    )..validate();
  }

  factory FaucetOwnerMutationIntent.invitation({
    required String baseUrl,
    required String owner,
    required int chain,
    required String campaignId,
    required String code,
    required bool disable,
    int maxUses = 0,
  }) {
    return FaucetOwnerMutationIntent(
      baseUrl: baseUrl,
      ownerAddress: owner,
      chainId: chain,
      path: '/api/v1/wallet/campaigns/$campaignId/invitations',
      method: 'POST',
      requestKey: newCatalogMutationKey(),
      payload: {
        'action': disable ? 'disable' : 'create',
        'code': code,
        if (!disable) 'max_uses': maxUses,
      },
    )..validate();
  }

  factory FaucetOwnerMutationIntent.allowlist({
    required String baseUrl,
    required String owner,
    required int chain,
    required String campaignId,
    required String address,
    required bool remove,
    String note = '',
  }) {
    return FaucetOwnerMutationIntent(
      baseUrl: baseUrl,
      ownerAddress: owner,
      chainId: chain,
      path: '/api/v1/wallet/campaigns/$campaignId/allowlist',
      method: 'POST',
      requestKey: newCatalogMutationKey(),
      payload: {
        'action': remove ? 'remove' : 'add',
        'address': address,
        if (!remove) 'note': note,
      },
    )..validate();
  }

  void validate() {
    final base = Uri.tryParse(baseUrl);
    if (base == null ||
        (base.scheme != 'https' &&
            !(base.scheme == 'http' &&
                const {'localhost', '127.0.0.1', '::1'}.contains(base.host))) ||
        base.userInfo.isNotEmpty ||
        base.hasQuery ||
        base.hasFragment ||
        !validOwnerAddress(ownerAddress) ||
        chainId <= 0 ||
        !RegExp(r'^wallet-[a-f0-9]{32}$').hasMatch(requestKey)) {
      throw const FaucetException('Invalid owner mutation scope');
    }
    final token = RegExp(
      r'^/api/v1/wallet/tokens/([a-zA-Z0-9][a-zA-Z0-9._-]{0,95})$',
    ).firstMatch(path);
    final invitation = RegExp(
      r'^/api/v1/wallet/campaigns/([a-zA-Z0-9][a-zA-Z0-9._-]{0,95})/invitations$',
    ).firstMatch(path);
    final allowlist = RegExp(
      r'^/api/v1/wallet/campaigns/([a-zA-Z0-9][a-zA-Z0-9._-]{0,95})/allowlist$',
    ).firstMatch(path);
    final keys = payload.keys.toSet();
    if (token != null && method == 'PUT') {
      if (payload['action'] != 'update' ||
          !const {
            'action',
            'description',
            'website',
            'published',
          }.containsAll(keys) ||
          keys.length == 1) {
        throw const FaucetException('Invalid token metadata request');
      }
      final description = payload['description'];
      final website = payload['website'];
      final published = payload['published'];
      if (description != null &&
              (description is! String ||
                  utf8.encode(description).length > 2000) ||
          website != null &&
              (website is! String ||
                  utf8.encode(website).length > 512 ||
                  (website.isNotEmpty && !_validWebsite(website))) ||
          published != null && published is! bool) {
        throw const FaucetException('Invalid token metadata fields');
      }
    } else if (invitation != null && method == 'POST') {
      final code = payload['code'];
      final action = payload['action'];
      if (code is! String ||
          code.isEmpty ||
          code.length > 128 ||
          code.trim() != code ||
          code.runes.any((r) => r < 33 || r > 126) ||
          !const {'create', 'disable'}.contains(action) ||
          !const {'action', 'code', 'max_uses'}.containsAll(keys) ||
          (action == 'create' &&
              (!RegExp(r'^[a-f0-9]{32,64}$').hasMatch(code) ||
                  payload['max_uses'] is! int ||
                  (payload['max_uses'] as int) < 1 ||
                  (payload['max_uses'] as int) > 1000000)) ||
          (action == 'disable' && keys.contains('max_uses'))) {
        throw const FaucetException('Invalid campaign invitation request');
      }
    } else if (allowlist != null && method == 'POST') {
      final action = payload['action'];
      final note = payload['note'];
      if (!const {'add', 'remove'}.contains(action) ||
          !validOwnerAddress(
            payload['address'] is String ? payload['address'] as String : '',
          ) ||
          !const {'action', 'address', 'note'}.containsAll(keys) ||
          (action == 'add' &&
              (note is! String || utf8.encode(note).length > 512)) ||
          (action == 'remove' && keys.contains('note'))) {
        throw const FaucetException('Invalid campaign allowlist request');
      }
    } else {
      throw const FaucetException('Unsupported owner mutation endpoint');
    }
  }

  static bool _validWebsite(String value) {
    final u = Uri.tryParse(value);
    return u != null &&
        u.scheme == 'https' &&
        u.host.isNotEmpty &&
        u.userInfo.isEmpty &&
        !u.hasFragment;
  }

  String get digest => bytesToHex(
    keccakUtf8(
      jsonEncode([
        baseUrl,
        chainId,
        ownerAddress.toLowerCase(),
        method,
        path,
        requestKey,
        _canonicalPayload(),
      ]),
    ),
  );

  Map<String, dynamic> _canonicalPayload() {
    final keys = payload.keys.toList()..sort();
    return {for (final k in keys) k: payload[k]};
  }

  Map<String, dynamic> toJson() {
    validate();
    return {
      'base_url': baseUrl,
      'chain_id': chainId,
      'owner_address': ownerAddress,
      'method': method,
      'path': path,
      'request_key': requestKey,
      'payload': _canonicalPayload(),
      'digest': digest,
    };
  }

  factory FaucetOwnerMutationIntent.fromJson(Object? value) {
    if (value is! Map ||
        value['base_url'] is! String ||
        value['owner_address'] is! String ||
        value['chain_id'] is! int ||
        value['method'] is! String ||
        value['path'] is! String ||
        value['request_key'] is! String ||
        value['payload'] is! Map) {
      throw const FormatException('Corrupt owner mutation journal');
    }
    final intent = FaucetOwnerMutationIntent(
      baseUrl: value['base_url'] as String,
      ownerAddress: value['owner_address'] as String,
      chainId: value['chain_id'] as int,
      method: value['method'] as String,
      path: value['path'] as String,
      requestKey: value['request_key'] as String,
      payload: Map<String, dynamic>.from(value['payload'] as Map),
    );
    intent.validate();
    if (value['digest'] != intent.digest) {
      throw const FormatException('Owner mutation journal digest mismatch');
    }
    return intent;
  }
}

String newCatalogMutationKey() {
  final random = Random.secure();
  return 'wallet-${List<int>.generate(16, (_) => random.nextInt(256)).map((v) => v.toRadixString(16).padLeft(2, '0')).join()}';
}

String newOwnerInvitationCode() {
  final random = Random.secure();
  return List<int>.generate(
    16,
    (_) => random.nextInt(256),
  ).map((v) => v.toRadixString(16).padLeft(2, '0')).join();
}
