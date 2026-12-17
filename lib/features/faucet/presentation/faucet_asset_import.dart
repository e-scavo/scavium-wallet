import 'package:flutter/material.dart';
import 'package:scavium_wallet/shared/widgets/exact_asset_amount.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scavium_wallet/core/config/app_config.dart';
import 'package:scavium_wallet/features/assets/application/assets_controller.dart';
import 'package:scavium_wallet/features/assets/application/token_registry_controller.dart';
import 'package:scavium_wallet/features/assets/data/token_registry_repository_impl.dart';
import 'package:scavium_wallet/features/assets/domain/token_info.dart';
import 'package:scavium_wallet/features/blockchain/data/scavium_rpc_service.dart';
import 'package:scavium_wallet/features/blockchain/domain/erc20_contract_inspection.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_claim_journal.dart';
import 'package:scavium_wallet/features/lock/application/app_lock_state_controller.dart';
import 'package:scavium_wallet/features/wallet/application/wallet_controller.dart';

final _importBusyProvider = StateProvider<bool>((ref) => false);

String faucetAmountLabel(String raw, int? decimals, String? symbol) {
  final value = raw.length <= 78 ? BigInt.tryParse(raw) : null;
  if (!RegExp(r'^[0-9]+$').hasMatch(raw) ||
      value == null ||
      value.isNegative ||
      value.bitLength > 256 ||
      decimals == null ||
      decimals < 0 ||
      decimals > 36 ||
      symbol == null ||
      symbol.trim().isEmpty) {
    return '$raw base units';
  }
  return '${formatAssetUnits(value, decimals)} $symbol ($raw base units)';
}

/// Keep the same strict metadata fallback as the compact label.
class FaucetAmountText extends StatelessWidget {
  final String raw;
  final int? decimals;
  final String? symbol;
  final TextStyle? style;
  const FaucetAmountText({
    super.key,
    required this.raw,
    required this.decimals,
    required this.symbol,
    this.style,
  });

  @override
  Widget build(BuildContext context) {
    final compact = faucetAmountLabel(raw, decimals, symbol);
    if (compact == '$raw base units') return Text(compact, style: style);
    return ExactAssetAmount(
      units: BigInt.parse(raw),
      decimals: decimals!,
      symbol: symbol!,
      suffix: ' ($raw base units)',
      style: style,
      selectable: true,
    );
  }
}

String faucetEligibilityLabel(String reason) =>
    reason == 'cooldown_active'
        ? 'Cooldown active — wait before requesting again (cooldown_active)'
        : reason;

String faucetOwnerHint(String? owner, String account) {
  if (owner == null || !TokenInfo.isValidContractAddress(owner)) {
    return 'owner() hint unavailable; no ownership established.';
  }
  final matches = owner.toLowerCase() == account.toLowerCase();
  return 'owner() hint: $owner · ${matches ? 'matches' : 'does not match'} '
      'selected account; not proof of authority.';
}

/// Only confirmed, intact, current-scope saved results offer this convenience.
/// Claim acknowledgement is not financial reconciliation or an ownership proof.
FaucetClaimIntent? confirmedAssetClaim(
  Map<String, dynamic>? acknowledgement,
  String? account,
) {
  if (acknowledgement == null || account == null) return null;
  try {
    final intent = FaucetClaimIntent.fromJson(acknowledgement);
    final scope = intent.scope;
    if (intent.status != 'confirmed' ||
        intent.claimId == null ||
        intent.txHash == null ||
        scope == null ||
        scope.tokenType != 'erc20') {
      return null;
    }
    scope.requireCurrent(
      AppConfig.current.faucetBaseUrl,
      AppConfig.current.chainId,
      account,
    );
    return intent;
  } catch (_) {
    return null;
  }
}

/// Explicit local import only. The existing installation-wide registry is
/// reused; portfolio balances are read for the active account by AssetsController.
/// Catalog names may be aliases, so on-chain name is authoritative for display.
/// Contract, symbol and decimals must agree; tracked records additionally bind
/// their saved name and runtime fingerprint when present.
class FaucetAssetImport extends ConsumerStatefulWidget {
  final String? account;
  final String? contract;
  final String type;
  final String symbol;
  final int decimals;
  final String? expectedName;
  final String? expectedCodeSha256;
  final bool enabled;

  const FaucetAssetImport({
    super.key,
    required this.account,
    required this.contract,
    required this.type,
    required this.symbol,
    required this.decimals,
    this.expectedName,
    this.expectedCodeSha256,
    this.enabled = true,
  });

  @override
  ConsumerState<FaucetAssetImport> createState() => _FaucetAssetImportState();
}

class _FaucetAssetImportState extends ConsumerState<FaucetAssetImport> {
  int _revision = 0;
  bool _working = false;
  Erc20ContractInspection? _inspection;
  String? _note;

  String? get _contract {
    final address = widget.contract;
    if (widget.type.toLowerCase() != 'erc20' ||
        address == null ||
        !TokenInfo.isValidContractAddress(address) ||
        widget.decimals < 0 ||
        widget.decimals > 36 ||
        widget.symbol.trim().isEmpty) {
      return null;
    }
    final normalized = TokenInfo.normalizeContractAddress(address);
    return normalized == '0x0000000000000000000000000000000000000000'
        ? null
        : normalized;
  }

  @override
  void didUpdateWidget(covariant FaucetAssetImport oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.account != widget.account ||
        oldWidget.contract != widget.contract ||
        oldWidget.type != widget.type ||
        oldWidget.symbol != widget.symbol ||
        oldWidget.decimals != widget.decimals ||
        oldWidget.expectedName != widget.expectedName ||
        oldWidget.expectedCodeSha256 != widget.expectedCodeSha256 ||
        oldWidget.enabled != widget.enabled) {
      _revision++;
      _inspection = null;
      _note = null;
    }
  }

  bool _current(int revision, String account, String contract) {
    if (!mounted ||
        revision != _revision ||
        !widget.enabled ||
        _contract != contract ||
        widget.account?.toLowerCase() != account) {
      return false;
    }
    final profile = ref.read(walletControllerProvider);
    return !ref.read(appLockStateControllerProvider) &&
        !profile.isLoading &&
        !profile.hasError &&
        profile.asData?.value?.activeAccount.address.toLowerCase() == account;
  }

  bool _matches(TokenInfo token) =>
      token.symbol == widget.symbol &&
      token.decimals == widget.decimals &&
      (widget.expectedName == null || token.name == widget.expectedName);

  Future<void> _add(String account, String contract) async {
    final revision = _revision;
    if (!_current(revision, account, contract) ||
        ref.read(_importBusyProvider)) {
      return;
    }
    final container = ProviderScope.containerOf(context, listen: false);
    final busy = ref.read(_importBusyProvider.notifier);
    busy.state = true;
    setState(() {
      _working = true;
      _note = null;
      _inspection = null;
    });
    try {
      final registry = ref.read(tokenRegistryRepositoryProvider);
      final existing = await registry.getTokens();
      if (!_current(revision, account, contract)) return;
      if (existing.any((t) => t.contractAddress.toLowerCase() == contract)) {
        ref.invalidate(tokenRegistryControllerProvider);
        return;
      }
      final fresh = await ref
          .read(scaviumRpcServiceProvider)
          .inspectErc20Contract(contract);
      if (!_current(revision, account, contract)) return;
      if (fresh.chainId != AppConfig.current.chainId ||
          !fresh.isFreshAt(DateTime.now().toUtc()) ||
          !fresh.isForContract(contract) ||
          !_matches(fresh.toTokenInfo()) ||
          (widget.expectedCodeSha256 != null &&
              fresh.codeSha256 != widget.expectedCodeSha256)) {
        setState(
          () =>
              _note =
                  'On-chain metadata differs. Import blocked; inspect the contract separately.',
        );
        return;
      }
      await registry.addToken(fresh.toTokenInfo());
      final persisted = await registry.getTokens();
      if (!persisted.any(
        (t) =>
            t.contractAddress.toLowerCase() == contract &&
            t.name == fresh.name &&
            t.symbol == fresh.symbol &&
            t.decimals == fresh.decimals,
      )) {
        throw StateError('Local asset registration not verified.');
      }
      // Registry is local and installation-wide; once a storage write has
      // started it may finish even if the screen closes. Never show stale
      // success or start a write after losing the reviewed account context.
      if (!_current(revision, account, contract)) return;
      setState(() {
        _inspection = fresh;
        _note =
            'Verified ERC-20 imported locally. No Faucet registration or transaction was sent.';
      });
    } catch (_) {
      if (_current(revision, account, contract)) {
        setState(
          () =>
              _note =
                  'Import not confirmed. Check RPC and local storage, then retry.',
        );
      }
    } finally {
      // Refresh all entry points even when the initiating row was removed.
      // A disposed application container has no surviving registry consumers.
      try {
        container.invalidate(tokenRegistryControllerProvider);
        busy.state = false;
      } catch (_) {
        // Container disposed while the asynchronous storage operation finished.
      }
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final contract = _contract;
    if (contract == null) return const SizedBox.shrink();
    final account = widget.account?.toLowerCase();
    final profile = ref.watch(walletControllerProvider);
    final locked = ref.watch(appLockStateControllerProvider);
    ref.listen(appLockStateControllerProvider, (previous, next) {
      if (previous != next) {
        _revision++;
        _inspection = null;
        _note = null;
      }
    });
    ref.listen(walletControllerProvider, (previous, next) {
      if (next.isLoading ||
          next.hasError ||
          previous?.asData?.value?.activeAccount.address !=
              next.asData?.value?.activeAccount.address) {
        _revision++;
        _inspection = null;
        _note = null;
      }
    });
    final canAct =
        widget.enabled &&
        !locked &&
        account != null &&
        !profile.isLoading &&
        !profile.hasError &&
        profile.asData?.value?.activeAccount.address.toLowerCase() == account;
    final registry = ref.watch(tokenRegistryControllerProvider);
    final busy = ref.watch(_importBusyProvider);
    TokenInfo? existing;
    for (final token in registry.asData?.value ?? const <TokenInfo>[]) {
      if (token.contractAddress.toLowerCase() == contract) {
        existing = token;
        break;
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SelectableText(contract),
        Wrap(
          spacing: 8,
          children: [
            TextButton(
              onPressed:
                  !canAct
                      ? null
                      : () async {
                        try {
                          await Clipboard.setData(
                            ClipboardData(text: contract),
                          );
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Contract address copied.'),
                              ),
                            );
                          }
                        } catch (_) {
                          // Selectable address remains available if clipboard is unavailable.
                        }
                      },
              child: const Text('Copy contract address'),
            ),
            if (registry.isLoading)
              const Text('Checking Wallet assets…')
            else if (registry.hasError)
              TextButton(
                onPressed:
                    canAct
                        ? () => ref.invalidate(tokenRegistryControllerProvider)
                        : null,
                child: const Text('Retry Wallet asset lookup'),
              )
            else if (existing != null)
              Text(
                _matches(existing)
                    ? 'Already in Wallet'
                    : 'Already in Wallet — metadata differs; inspect separately.',
              )
            else
              OutlinedButton(
                onPressed:
                    !canAct || busy ? null : () => _add(account, contract),
                child: Text(
                  _working ? 'Inspecting contract…' : 'Add to Wallet assets',
                ),
              ),
          ],
        ),
        if (_note != null) Text(_note!),
        if (_inspection != null && account != null) ...[
          Text(
            '${_inspection!.name} (${_inspection!.symbol}) · ${_inspection!.decimals} decimals',
          ),
          Text(faucetOwnerHint(_inspection!.declaredOwner, account)),
        ],
      ],
    );
  }
}
