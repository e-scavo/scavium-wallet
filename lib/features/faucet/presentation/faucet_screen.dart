import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:scavium_wallet/app/theme/tokens/scavo_tokens.dart';
import 'package:scavium_wallet/core/config/app_config.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_repository.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_errors.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_models.dart';
import 'package:scavium_wallet/features/wallet/application/wallet_controller.dart';
import 'package:scavium_wallet/shared/widgets/feedback/app_snackbar.dart';
import 'package:scavium_wallet/shared/widgets/scavium_card.dart';
import 'package:scavium_wallet/shared/widgets/scavium_primary_button.dart';
import 'package:scavium_wallet/shared/widgets/scavium_scaffold.dart';

class FaucetScreen extends ConsumerStatefulWidget {
  const FaucetScreen({super.key});

  @override
  ConsumerState<FaucetScreen> createState() => _FaucetScreenState();
}

class _FaucetScreenState extends ConsumerState<FaucetScreen> {
  final _tokenController = TextEditingController();
  final _campaignController = TextEditingController();
  final _invitationController = TextEditingController();
  final _captchaController = TextEditingController();
  final _fingerprintController = TextEditingController();

  @override
  void dispose() {
    _tokenController.dispose();
    _campaignController.dispose();
    _invitationController.dispose();
    _captchaController.dispose();
    _fingerprintController.dispose();
    super.dispose();
  }

  Future<void> _claim(String address) async {
    try {
      final request = FaucetClaimRequest(
        walletAddress: address,
        tokenId: _tokenController.text,
        campaignId: _campaignController.text,
        invitationCode: _invitationController.text,
        captchaToken: _captchaController.text,
        fingerprint: _fingerprintController.text,
      );
      final result = await ref
          .read(faucetClaimControllerProvider.notifier)
          .claim(request);

      if (!mounted) return;
      AppSnackbar.showSuccess(
        context,
        'Faucet claim submitted: ${result.status}',
      );
    } catch (error) {
      if (!mounted) return;
      AppSnackbar.showError(context, faucetUserMessage(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final profileState = ref.watch(walletControllerProvider);
    final claimState = ref.watch(faucetClaimControllerProvider);
    final profile = profileState.valueOrNull;
    final account = profile?.activeAccount;
    final result = claimState.valueOrNull;
    final theme = Theme.of(context);

    return ScaviumScaffold(
      appBar: AppBar(title: const Text('Faucet')),
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          ScaviumCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      LucideIcons.droplets,
                      size: ScavoIconSize.section,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: ScavoSpacing.xs),
                    Text(
                      'Wallet proof claim',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: ScavoSpacing.xs),
                Text(
                  'SCAVIUM Wallet requests a Faucet challenge, signs the exact returned message with the active account, and submits a single-use proof with the claim.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: ScavoSpacing.md),
                _InfoRow(
                  label: 'Faucet',
                  value: AppConfig.current.faucetBaseUrl,
                ),
                _InfoRow(
                  label: 'Wallet proof',
                  value:
                      AppConfig.current.faucetEnableWalletProof
                          ? 'enabled'
                          : 'disabled',
                ),
                _InfoRow(
                  label: 'Active account',
                  value: account?.address ?? 'No wallet loaded',
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          ScaviumCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Optional claim metadata',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: ScavoSpacing.sm),
                _FaucetTextField(
                  controller: _tokenController,
                  label: 'Token ID',
                  hint: 'default token when empty',
                  maxLength: 96,
                ),
                const SizedBox(height: ScavoSpacing.sm),
                _FaucetTextField(
                  controller: _campaignController,
                  label: 'Campaign ID',
                  hint: 'optional',
                  maxLength: 96,
                ),
                const SizedBox(height: ScavoSpacing.sm),
                _FaucetTextField(
                  controller: _invitationController,
                  label: 'Invitation code',
                  hint: 'optional',
                  maxLength: 128,
                ),
                const SizedBox(height: ScavoSpacing.sm),
                _FaucetTextField(
                  controller: _captchaController,
                  label: 'Captcha token',
                  hint: 'required only if Faucet policy requires it',
                  maxLength: 4096,
                ),
                const SizedBox(height: ScavoSpacing.sm),
                _FaucetTextField(
                  controller: _fingerprintController,
                  label: 'Fingerprint',
                  hint: 'optional abuse-control fingerprint',
                  maxLength: 256,
                ),
                const SizedBox(height: ScavoSpacing.md),
                ScaviumPrimaryButton(
                  onPressed:
                      account == null || claimState.isLoading
                          ? null
                          : () => _claim(account.address),
                  text: 'Request Faucet claim',
                  isLoading: claimState.isLoading,
                ),
              ],
            ),
          ),
          if (result != null) ...[
            const SizedBox(height: 16),
            ScaviumCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Latest Faucet response',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: ScavoSpacing.sm),
                  _InfoRow(label: 'Claim ID', value: result.claimId),
                  _InfoRow(label: 'Status', value: result.status),
                  if (result.amountWei.isNotEmpty)
                    _InfoRow(label: 'Amount wei', value: result.amountWei),
                  if (result.txHash != null)
                    _InfoRow(label: 'Tx hash', value: result.txHash!),
                  if (result.tokenSymbol != null)
                    _InfoRow(label: 'Token', value: result.tokenSymbol!),
                  if (result.reason != null)
                    _InfoRow(label: 'Reason', value: result.reason!),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: ScavoSpacing.xxs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 112,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: SelectableText(value, style: theme.textTheme.bodySmall),
          ),
        ],
      ),
    );
  }
}

class _FaucetTextField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String hint;
  final int maxLength;

  const _FaucetTextField({
    required this.controller,
    required this.label,
    required this.hint,
    required this.maxLength,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      maxLength: maxLength,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        counterText: '',
      ),
    );
  }
}
