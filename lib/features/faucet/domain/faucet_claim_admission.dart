import 'package:scavium_wallet/features/faucet/domain/faucet_errors.dart';

/// The platform is a UI restriction, never a credential sent to Faucet.
enum FaucetClaimAdmissionMode { walletProof, captcha, legacy }

class FaucetClaimAdmission {
  final int chainId;
  final String? captchaProvider;
  final String? captchaSiteKey;
  final bool signedAvailable;
  final bool known;
  final bool captchaRequired;

  const FaucetClaimAdmission._(
    this.chainId,
    this.captchaProvider,
    this.captchaSiteKey,
    this.signedAvailable,
    this.known,
    this.captchaRequired,
  );

  factory FaucetClaimAdmission.fromJson(Map<String, dynamic> json) {
    final chain = json['chain_id'];
    if (chain is! int || chain <= 0) {
      throw const FaucetInvalidResponseError(
        'Faucet chain identity unavailable',
      );
    }
    final provider = json['captcha_provider'];
    final supported =
        provider is String &&
        const {
          'disabled',
          'turnstile',
          'hcaptcha',
          'recaptcha',
          'dev',
        }.contains(provider);
    final key = json['captcha_site_key'];
    final siteKey =
        provider == 'turnstile' &&
                key is String &&
                RegExp(r'^[A-Za-z0-9_-]{1,256}$').hasMatch(key)
            ? key
            : null;
    final raw = json['claim_admission'];
    // Legacy configurations never imply a signed exception.
    if (!json.containsKey('claim_admission')) {
      return FaucetClaimAdmission._(
        chain,
        provider is String ? provider : null,
        siteKey,
        false,
        supported,
        provider != 'disabled',
      );
    }
    final valid =
        raw is Map &&
        supported &&
        raw['version'] == '6567' &&
        const {'captcha', 'captcha_or_wallet_proof'}.contains(raw['policy']) &&
        raw['default_mode'] == 'captcha' &&
        raw['signed_api_mode'] == 'wallet_proof' &&
        raw['signed_api_enabled'] is bool &&
        raw['signed_api_requires_wallet_proof'] == true &&
        raw['web_captcha_required'] is bool &&
        raw['web_captcha_required'] == (provider != 'disabled') &&
        raw['browser_requests_must_use_captcha'] == true &&
        raw['platform_attested'] == false &&
        (raw['signed_api_enabled'] == false ||
            raw['policy'] == 'captcha_or_wallet_proof');
    return FaucetClaimAdmission._(
      chain,
      provider is String ? provider : null,
      siteKey,
      valid && raw['signed_api_enabled'] == true,
      valid,
      provider != 'disabled',
    );
  }

  FaucetClaimAdmissionMode select({
    required bool isWeb,
    required bool proofEnabled,
    required int expectedChain,
    required String captchaToken,
  }) {
    if (chainId != expectedChain || !known || !proofEnabled) {
      throw const FaucetException(
        'Faucet admission policy, chain or wallet proof unavailable. Refresh before claiming.',
      );
    }
    if (!isWeb && signedAvailable) return FaucetClaimAdmissionMode.walletProof;
    if (captchaRequired) {
      if (!isWeb || captchaToken.trim().isEmpty) {
        throw const FaucetException(
          'Faucet requires CAPTCHA. Complete supported verification or use the public Faucet.',
        );
      }
      return FaucetClaimAdmissionMode.captcha;
    }
    return FaucetClaimAdmissionMode.legacy;
  }
}
