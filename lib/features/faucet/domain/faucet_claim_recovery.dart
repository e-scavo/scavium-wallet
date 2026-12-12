import 'package:scavium_wallet/features/faucet/domain/faucet_errors.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_models.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_models.dart';

final _claimId = RegExp(r'^[A-Za-z0-9._-]{1,128}$');
final _hash = RegExp(r'^0x[0-9a-fA-F]{64}$');
final _requestId = RegExp(r'^(?:[a-f0-9]{32}|[0-9]{13,20})$');
final _headerValue = RegExp(r'^[!-~]{1,128}$');

bool validRecoveryClaimId(String value) =>
    _claimId.hasMatch(value) && value != '.' && value != '..';
bool validRecoveryHash(String value) =>
    _hash.hasMatch(value) && !RegExp(r'^0x0{64}$').hasMatch(value);
String? safeClaimRequestId(Object? value) =>
    value is String && _requestId.hasMatch(value) ? value : null;

const recoveryClaimStatuses = {
  'received',
  'validated',
  'queued',
  'sending',
  'sent',
  'confirmed',
  'failed',
  'rejected',
  'paused',
};

/// The backend can resume failed/paused claims. Keep those under recovery
/// rather than authorizing a replacement. A confirmed or rejected claim is
/// archived, never interpreted as an authorization to replay it.
bool terminalRecoveryClaim(String status) =>
    status == 'confirmed' || status == 'rejected';

/// Immutable economic scope from the original reviewed intent. Stored only
/// in secure storage; the invitation is needed for the exact-key GET.
/// No CAPTCHA, wallet proof, fingerprint, or challenge is retained here.
class FaucetClaimRecoveryScope {
  final String baseUrl;
  final int chainId;
  final String address;
  final String selection;
  final String? admissionMode;
  final String tokenId;
  final String tokenType;
  final String? contract;
  final String amountWei;
  final int decimals;
  final String symbol;
  final String campaignId;
  final String? invitation;

  const FaucetClaimRecoveryScope({
    required this.baseUrl,
    required this.chainId,
    required this.address,
    required this.selection,
    required this.admissionMode,
    required this.tokenId,
    required this.tokenType,
    required this.contract,
    required this.amountWei,
    required this.decimals,
    required this.symbol,
    required this.campaignId,
    required this.invitation,
  });

  void validate() {
    final uri = Uri.tryParse(baseUrl);
    if (uri == null ||
        !const {'http', 'https'}.contains(uri.scheme) ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        chainId <= 0 ||
        !validOwnerAddress(address) ||
        address != address.trim() ||
        !validOwnerResourceId(tokenId) ||
        tokenId != tokenId.trim() ||
        (selection != tokenId &&
            !(selection.isEmpty && tokenType == 'native')) ||
        (admissionMode != null && admissionMode != 'wallet_proof') ||
        !const {'native', 'erc20'}.contains(tokenType) ||
        (tokenType == 'erc20' &&
            (!validOwnerAddress(contract ?? '') || campaignId.isEmpty)) ||
        (contract != null && !validOwnerAddress(contract!)) ||
        !validOwnerWei(amountWei, allowZero: false) ||
        amountWei != amountWei.trim() ||
        BigInt.parse(amountWei).bitLength > 256 ||
        decimals < 0 ||
        decimals > 36 ||
        symbol.isEmpty ||
        (campaignId.isNotEmpty &&
            (!validOwnerResourceId(campaignId) ||
                campaignId != campaignId.trim())) ||
        (invitation != null && !_headerValue.hasMatch(invitation!))) {
      throw const FaucetException('Invalid original claim recovery context.');
    }
  }

  void requireCurrent(String base, int chain, String activeAddress) {
    validate();
    if (base != baseUrl ||
        chain != chainId ||
        activeAddress.toLowerCase() != address.toLowerCase()) {
      throw const FaucetException(
        'Restore the original claim account and network.',
      );
    }
  }

  void requireResponse(
    FaucetClaimResponse response, {
    String? knownId,
    String? knownHash,
    bool strict = true,
  }) {
    final hash = response.txHash;
    if (!validRecoveryClaimId(response.claimId) ||
        (knownId != null && response.claimId != knownId) ||
        response.walletAddress.toLowerCase() != address.toLowerCase() ||
        response.amountWei != amountWei ||
        (strict && response.tokenId != tokenId) ||
        (response.tokenId != null && response.tokenId != tokenId) ||
        (strict && response.tokenType != tokenType) ||
        (response.tokenType != null && response.tokenType != tokenType) ||
        (response.campaignId ?? '') != campaignId ||
        (response.tokenAddress != null &&
            response.tokenAddress!.toLowerCase() != contract?.toLowerCase()) ||
        (response.tokenDecimals != null &&
            response.tokenDecimals != decimals) ||
        (response.tokenSymbol != null && response.tokenSymbol != symbol) ||
        !recoveryClaimStatuses.contains(response.status) ||
        (hash != null && !validRecoveryHash(hash)) ||
        (hash != null &&
            knownHash != null &&
            hash.toLowerCase() != knownHash.toLowerCase()) ||
        (const {'sent', 'confirmed'}.contains(response.status) &&
            hash == null)) {
      throw const FaucetInvalidResponseError(
        'Claim recovery identity or result mismatch.',
      );
    }
  }

  Map<String, dynamic> toJson() => {
    'base_url': baseUrl,
    'chain_id': chainId,
    'address': address,
    'selection': selection,
    'admission_mode': admissionMode,
    'token_id': tokenId,
    'token_type': tokenType,
    'contract': contract,
    'amount_wei': amountWei,
    'decimals': decimals,
    'symbol': symbol,
    'campaign_id': campaignId,
    'invitation': invitation,
  };

  factory FaucetClaimRecoveryScope.fromJson(Object? raw) {
    if (raw is! Map) throw const FormatException('Invalid recovery scope');
    final scope = FaucetClaimRecoveryScope(
      baseUrl: raw['base_url'] as String,
      chainId: raw['chain_id'] as int,
      address: raw['address'] as String,
      selection: raw['selection'] as String,
      admissionMode: raw['admission_mode'] as String?,
      tokenId: raw['token_id'] as String,
      tokenType: raw['token_type'] as String,
      contract: raw['contract'] as String?,
      amountWei: raw['amount_wei'] as String,
      decimals: raw['decimals'] as int,
      symbol: raw['symbol'] as String,
      campaignId: raw['campaign_id'] as String,
      invitation: raw['invitation'] as String?,
    );
    scope.validate();
    return scope;
  }
}
