import 'dart:math';

import 'package:scavium_wallet/features/faucet/domain/faucet_errors.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_models.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_models.dart';

/// Explicit user intent. An absent selection is never the legacy mode.
const legacyNativeClaimSelection = '';

class FaucetClaimReview {
  final String selection;
  final FaucetToken token;
  final String address;
  final int chainId;
  final String campaignId;

  const FaucetClaimReview._({
    required this.selection,
    required this.token,
    required this.address,
    required this.chainId,
    required this.campaignId,
  });

  factory FaucetClaimReview.validate({
    required String? selection,
    required List<FaucetToken>? catalog,
    required String address,
    required int chainId,
    required String campaignId,
    required String nativeSymbol,
    required int nativeDecimals,
    String? defaultTokenId,
  }) {
    if (selection == null) {
      throw const FaucetException('Explicitly select the asset to request.');
    }
    if (!validOwnerAddress(address) || chainId <= 0) {
      throw const FaucetException('Select a valid account and network.');
    }
    if (catalog == null) {
      throw const FaucetException('Refresh the token catalog before claiming.');
    }
    final legacy = selection == legacyNativeClaimSelection;
    final id = legacy ? defaultTokenId : selection;
    if (id == null || !validOwnerResourceId(id)) {
      throw const FaucetException('The native default cannot be verified.');
    }
    final matches = catalog.where((t) => t.id == id).toList();
    if (matches.length != 1) {
      throw const FaucetException(
        'Selected token is missing or ambiguous. Refresh and select again.',
      );
    }
    final token = matches.single;
    final type = token.type.toLowerCase();
    if (type != 'native' && type != 'erc20') {
      throw const FaucetException('Unsupported Faucet token type.');
    }
    if (!validOwnerWei(token.amountWei, allowZero: false) ||
        BigInt.parse(token.amountWei).bitLength > 256 ||
        token.decimals < 0 ||
        token.decimals > 36 ||
        (type == 'erc20' && !validOwnerAddress(token.address ?? '')) ||
        (token.isNative &&
            (token.symbol != nativeSymbol ||
                token.decimals != nativeDecimals))) {
      throw const FaucetException(
        'Token identity or amount cannot be verified.',
      );
    }
    if (legacy && !token.isNative) {
      throw const FaucetException(
        'The backend default is not the native asset.',
      );
    }
    final campaign = campaignId.trim();
    if (campaign.isNotEmpty && !validOwnerResourceId(campaign)) {
      throw const FaucetException('Enter a valid campaign ID.');
    }
    // The catalog does not identify wallet-registered tokens. Require an
    // explicit campaign for every ERC20, conservatively, without guessing.
    if (!token.isNative && campaign.isEmpty) {
      throw const FaucetException(
        'An explicit campaign ID is required for ERC-20 claims.',
      );
    }
    return FaucetClaimReview._(
      selection: selection,
      token: token,
      address: address,
      chainId: chainId,
      campaignId: campaign,
    );
  }

  bool sameIntent(FaucetClaimReview other) =>
      selection == other.selection &&
      address.toLowerCase() == other.address.toLowerCase() &&
      chainId == other.chainId &&
      campaignId == other.campaignId &&
      token.id == other.token.id &&
      token.type.toLowerCase() == other.token.type.toLowerCase() &&
      token.address?.toLowerCase() == other.token.address?.toLowerCase() &&
      token.symbol == other.token.symbol &&
      token.decimals == other.token.decimals &&
      token.amountWei == other.token.amountWei;

  /// One key per reviewed intent. Never auto-replay an uncertain submission.
  static String newRequestKey() {
    final random = Random.secure();
    return 'wallet-claim-${List.generate(16, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0')).join()}';
  }

  FaucetClaimRequest request({
    String? idempotencyKey,
    String? invitationCode,
    String? captchaToken,
    String? fingerprint,
    String? admissionMode,
  }) => FaucetClaimRequest(
    walletAddress: address,
    idempotencyKey: idempotencyKey,
    tokenId: selection == legacyNativeClaimSelection ? null : token.id,
    campaignId: campaignId,
    invitationCode: invitationCode,
    captchaToken: captchaToken,
    fingerprint: fingerprint,
    admissionMode: admissionMode,
  );
}
