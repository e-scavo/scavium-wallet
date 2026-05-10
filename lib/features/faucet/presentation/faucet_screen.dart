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
import 'package:scavium_wallet/shared/widgets/scavium_secondary_button.dart';

class FaucetScreen extends ConsumerStatefulWidget {
  const FaucetScreen({super.key});

  @override
  ConsumerState<FaucetScreen> createState() => _FaucetScreenState();
}

class _FaucetScreenState extends ConsumerState<FaucetScreen> {
  final _campaignController = TextEditingController();
  final _invitationController = TextEditingController();
  final _captchaController = TextEditingController();
  final _fingerprintController = TextEditingController();
  String? _selectedTokenId;

  @override
  void dispose() {
    _campaignController.dispose();
    _invitationController.dispose();
    _captchaController.dispose();
    _fingerprintController.dispose();
    super.dispose();
  }

  Future<void> _claim(String address) async {
    try {
      final selectedTokenId = _effectiveSelectedTokenId();
      final request = FaucetClaimRequest(
        walletAddress: address,
        tokenId: selectedTokenId,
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

  String? _effectiveSelectedTokenId() {
    final selectedTokenId = _selectedTokenId;
    if (selectedTokenId == null || selectedTokenId.trim().isEmpty) {
      return null;
    }

    final tokens = ref.read(faucetTokenCatalogProvider).valueOrNull;
    if (tokens == null) {
      return selectedTokenId;
    }

    final stillAvailable = tokens.any((token) => token.id == selectedTokenId);
    return stillAvailable ? selectedTokenId : null;
  }

  @override
  Widget build(BuildContext context) {
    final profileState = ref.watch(walletControllerProvider);
    final claimState = ref.watch(faucetClaimControllerProvider);
    final tokensState = ref.watch(faucetTokenCatalogProvider);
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
                      'SCAVIUM Faucet',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: ScavoSpacing.xs),
                Text(
                  'Request public testnet funds for development, wallet testing and transaction validation. The Wallet loads the Faucet token catalog dynamically, lets you choose the asset, signs the exact challenge message returned by the Faucet and submits a single-use wallet proof with the claim.',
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
                  'Token to request',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: ScavoSpacing.xs),
                Text(
                  'Select one enabled Faucet token. When no catalog item is selected, the claim omits token_id and the Faucet applies its default legacy/native behavior.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: ScavoSpacing.md),
                tokensState.when(
                  data:
                      (tokens) => _TokenPicker(
                        tokens: tokens,
                        selectedTokenId: _selectedTokenId,
                        onChanged:
                            (value) => setState(() => _selectedTokenId = value),
                        onRefresh:
                            () => ref.invalidate(faucetTokenCatalogProvider),
                      ),
                  loading:
                      () => const Row(
                        children: [
                          SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          SizedBox(width: ScavoSpacing.sm),
                          Text('Loading Faucet token catalog...'),
                        ],
                      ),
                  error:
                      (error, _) => _TokenCatalogError(
                        error: error,
                        onRefresh:
                            () => ref.invalidate(faucetTokenCatalogProvider),
                      ),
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
                const SizedBox(height: ScavoSpacing.xs),
                Text(
                  'Use these fields only when the Faucet deployment requires campaigns, invitations, captcha or abuse-control fingerprinting.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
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
                  if (result.tokenId != null)
                    _InfoRow(label: 'Token ID', value: result.tokenId!),
                  if (result.tokenSymbol != null)
                    _InfoRow(label: 'Token', value: result.tokenSymbol!),
                  if (result.tokenType != null)
                    _InfoRow(label: 'Type', value: result.tokenType!),
                  if (result.tokenDecimals != null)
                    _InfoRow(
                      label: 'Decimals',
                      value: '${result.tokenDecimals}',
                    ),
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

class _TokenPicker extends StatelessWidget {
  final List<FaucetToken> tokens;
  final String? selectedTokenId;
  final ValueChanged<String?> onChanged;
  final VoidCallback onRefresh;

  const _TokenPicker({
    required this.tokens,
    required this.selectedTokenId,
    required this.onChanged,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selected = _selectedToken(tokens, selectedTokenId);
    final effectiveSelectedTokenId = selected?.id;

    if (tokens.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Token catalog is empty. The claim will use the Faucet default token by omitting token_id.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: ScavoSpacing.sm),
          ScaviumSecondaryButton(onPressed: onRefresh, text: 'Refresh catalog'),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DropdownButtonFormField<String?>(
          initialValue: effectiveSelectedTokenId,
          decoration: const InputDecoration(labelText: 'Faucet token'),
          items: [
            const DropdownMenuItem<String?>(
              value: null,
              child: Text('Default Faucet token (legacy/native fallback)'),
            ),
            ...tokens.map(
              (token) => DropdownMenuItem<String?>(
                value: token.id,
                child: Text(token.displayName),
              ),
            ),
          ],
          onChanged: onChanged,
        ),
        const SizedBox(height: ScavoSpacing.sm),
        if (selected != null)
          _SelectedTokenDetails(token: selected)
        else if (selectedTokenId != null)
          Text(
            'The previously selected Faucet token is no longer present in the catalog. The next claim will omit token_id and use the backend default unless another token is selected.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.error,
            ),
          )
        else
          Text(
            'No explicit token_id will be sent. This preserves compatibility with existing Faucet deployments and uses the backend default.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        const SizedBox(height: ScavoSpacing.sm),
        ScaviumSecondaryButton(
          onPressed: onRefresh,
          text: 'Refresh token catalog',
        ),
      ],
    );
  }
}

FaucetToken? _selectedToken(List<FaucetToken> tokens, String? selectedTokenId) {
  if (selectedTokenId == null) return null;
  for (final token in tokens) {
    if (token.id == selectedTokenId) return token;
  }
  return null;
}

class _SelectedTokenDetails extends StatelessWidget {
  final FaucetToken token;

  const _SelectedTokenDetails({required this.token});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _InfoRow(label: 'Token ID', value: token.id),
        _InfoRow(label: 'Symbol', value: token.symbol),
        _InfoRow(label: 'Name', value: token.name),
        _InfoRow(label: 'Type', value: token.type),
        _InfoRow(label: 'Decimals', value: '${token.decimals}'),
        if (token.amountWei.isNotEmpty)
          _InfoRow(label: 'Amount wei', value: token.amountWei),
        if (token.dailyBudgetWei != null)
          _InfoRow(label: 'Daily budget', value: token.dailyBudgetWei!),
        if (token.address != null)
          _InfoRow(label: 'Address', value: token.address!),
      ],
    );
  }
}

class _TokenCatalogError extends StatelessWidget {
  final Object error;
  final VoidCallback onRefresh;

  const _TokenCatalogError({required this.error, required this.onRefresh});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Token catalog unavailable. You can still request the default Faucet token using the legacy/native fallback.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.error,
          ),
        ),
        const SizedBox(height: ScavoSpacing.xs),
        Text(
          faucetUserMessage(error),
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: ScavoSpacing.sm),
        ScaviumSecondaryButton(
          onPressed: onRefresh,
          text: 'Retry token catalog',
        ),
      ],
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
