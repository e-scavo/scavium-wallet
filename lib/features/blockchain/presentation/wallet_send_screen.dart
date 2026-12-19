import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:scavium_wallet/core/config/app_config.dart';
import 'package:scavium_wallet/core/errors/app_exception.dart';
import 'package:scavium_wallet/core/security/screenshot_guard.dart';
import 'package:scavium_wallet/core/utils/evm_address.dart';
import 'package:scavium_wallet/core/utils/evm_format.dart';
import 'package:scavium_wallet/features/assets/application/assets_controller.dart';
import 'package:scavium_wallet/features/assets/domain/asset_item.dart';
import 'package:scavium_wallet/features/assets/domain/asset_kind.dart';
import 'package:scavium_wallet/features/assets/domain/token_info.dart';
import 'package:scavium_wallet/features/blockchain/application/send_token_controller.dart';
import 'package:scavium_wallet/features/blockchain/application/send_transaction_controller.dart';
import 'package:scavium_wallet/features/blockchain/data/scavium_rpc_service.dart';
import 'package:scavium_wallet/features/blockchain/domain/wallet_transfer_quote.dart';
import 'package:scavium_wallet/features/lock/application/app_lock_state_controller.dart';
import 'package:scavium_wallet/features/wallet/application/wallet_controller.dart';
import 'package:scavium_wallet/shared/widgets/copyable_asset_balance.dart';
import 'package:scavium_wallet/shared/widgets/exact_asset_amount.dart';
import 'package:scavium_wallet/shared/widgets/scavium_primary_button.dart';
import 'package:scavium_wallet/shared/widgets/scavium_scaffold.dart';
import 'package:scavium_wallet/shared/widgets/section_title.dart';

/// Both entry routes share one exact, explicit review flow.
class WalletSendScreen extends ConsumerStatefulWidget {
  final TokenInfo? token;
  const WalletSendScreen({super.key, this.token});
  @override
  ConsumerState<WalletSendScreen> createState() => _WalletSendScreenState();
}

class _WalletSendScreenState extends ConsumerState<WalletSendScreen> {
  final _to = TextEditingController();
  final _amount = TextEditingController();
  bool _busy = false;
  String? _error, _note;
  int _revision = 0;
  bool get _native => widget.token == null;
  String get _symbol => widget.token?.symbol ?? AppConfig.current.nativeSymbol;
  int get _decimals =>
      widget.token?.decimals ?? AppConfig.current.nativeDecimals;
  String? get _contract => widget.token?.contractAddress;

  @override
  void initState() {
    super.initState();
    ScreenshotGuard.enableProtection();
    ref.listenManual(appLockStateControllerProvider, (previous, next) {
      if (previous != next) {
        _revision++;
        _amount.clear();
        _note = null;
      }
    });
    ref.listenManual(walletControllerProvider, (previous, next) {
      if (previous?.valueOrNull?.activeAccount.address !=
              next.valueOrNull?.activeAccount.address ||
          next.isLoading ||
          next.hasError) {
        _revision++;
        _amount.clear();
        _note = null;
      }
    });
  }

  @override
  void dispose() {
    _to.dispose();
    _amount.dispose();
    ScreenshotGuard.disableProtection();
    super.dispose();
  }

  AssetItem? _asset(
    List<AssetItem> assets,
    String? owner, {
    required bool native,
  }) {
    if (owner == null) return null;
    final matches = assets.where(
      (a) =>
          !a.stale &&
          a.accountContext?.address.toLowerCase() == owner.toLowerCase() &&
          (native
              ? a.kind == AssetKind.native
              : a.kind == AssetKind.erc20 &&
                  a.contractAddress?.toLowerCase() ==
                      _contract?.toLowerCase() &&
                  a.decimals == _decimals),
    );
    return matches.length == 1 ? matches.single : null;
  }

  Future<void> _act({required bool max}) async {
    if (_busy || !mounted || ref.read(appLockStateControllerProvider)) return;
    if ((_native
            ? ref.read(sendTransactionControllerProvider)
            : ref.read(sendTokenControllerProvider))
        .isLoading) {
      return;
    }
    final owner =
        ref.read(walletControllerProvider).valueOrNull?.activeAccount.address;
    if (owner == null) return;
    final to = _to.text.trim();
    final amountText = _amount.text.trim();
    setState(() {
      _error = null;
      _note = null;
    });
    if (!EvmAddressUtils.isValidAddress(to) ||
        to.toLowerCase() == owner.toLowerCase()) {
      setState(
        () =>
            _error =
                'Ingresá una dirección de destinatario válida y diferente a tu cuenta.',
      );
      return;
    }
    BigInt? requested;
    if (!max) {
      try {
        requested = EvmFormat.parseUnits(amountText, _decimals);
        if (requested <= BigInt.zero) throw const FormatException();
      } catch (_) {
        setState(() => _error = 'Monto inválido o demasiados decimales');
        return;
      }
    }
    final assets = ref.read(assetsControllerProvider).valueOrNull ?? [];
    final balance = _asset(assets, owner, native: _native);
    final nativeBalance = _asset(assets, owner, native: true);
    if (balance == null || nativeBalance == null) {
      setState(() => _error = 'Saldo no disponible. Actualizá Assets.');
      return;
    }
    if (requested != null && requested > balance.rawBalance) {
      setState(() => _error = 'Saldo insuficiente');
      return;
    }
    final revision = _revision;
    final chain = AppConfig.current.chainId;
    bool sameContext() =>
        mounted &&
        revision == _revision &&
        chain == AppConfig.current.chainId &&
        !ref.read(appLockStateControllerProvider) &&
        ref.read(walletControllerProvider).valueOrNull?.activeAccount.address ==
            owner &&
        _to.text.trim() == to &&
        _amount.text.trim() == amountText;
    void assertCurrent() {
      if (!sameContext()) throw StateError('Transfer context changed');
    }

    setState(() => _busy = true);
    try {
      final rpc = ref.read(scaviumRpcServiceProvider);
      final quote = await rpc.quoteWalletTransfer(
        owner: owner,
        recipient: to,
        contract: _contract,
        amount: requested,
      );
      if (!sameContext()) return;
      if (!quote.valid ||
          quote.owner.toLowerCase() != owner.toLowerCase() ||
          quote.recipient.toLowerCase() != to.toLowerCase() ||
          quote.contract?.toLowerCase() != _contract?.toLowerCase() ||
          quote.chainId != chain ||
          (requested != null && quote.amount != requested)) {
        throw StateError('Invalid transfer quote');
      }
      if (max) {
        setState(() {
          _amount.text = EvmFormat.formatUnits(quote.amount, _decimals);
          _note =
              _native
                  ? 'MAX: estimated fee reserved. Review before sending.'
                  : 'MAX: full token balance. Network fee is paid in SCV.';
        });
        return;
      }
      final approved = await _confirm(quote);
      if (approved != true || !sameContext()) return;
      // The service repeats the quote on the write endpoint and signs only
      // the approved fixed amount/fee cap; never auto-adjust or auto-confirm.
      if (_native) {
        await ref
            .read(sendTransactionControllerProvider.notifier)
            .sendNative(
              toAddress: to,
              amountText: amountText,
              quote: quote,
              assertCurrent: assertCurrent,
            );
      } else {
        await ref
            .read(sendTokenControllerProvider.notifier)
            .sendToken(
              token: widget.token!,
              toAddress: to,
              amountText: amountText,
              quote: quote,
              assertCurrent: assertCurrent,
            );
      }
      if (!sameContext()) return;
      final state =
          _native
              ? ref.read(sendTransactionControllerProvider)
              : ref.read(sendTokenControllerProvider);
      if (state.hasError) {
        final error = state.error;
        setState(
          () =>
              _error =
                  error is WalletTransferUncertain
                      ? 'Submission uncertain. Check transaction ${error.hash}; do not resend.'
                      : 'Transfer not completed. Review the current balance, gas and transaction history before any new attempt.',
        );
        return;
      }
      final hash = state.valueOrNull?.txHash;
      if (hash == null) return;
      _amount.clear();
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder:
            (context) => AlertDialog(
              title: Text(_native ? 'Transaction sent' : 'Token transfer sent'),
              content: SelectableText(hash),
              actions: [
                TextButton(
                  onPressed: () async {
                    await launchUrl(
                      Uri.parse('${AppConfig.current.txExplorerPath}/$hash'),
                      mode: LaunchMode.externalApplication,
                    );
                  },
                  child: const Text('Open explorer'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Close'),
                ),
              ],
            ),
      );
    } catch (e) {
      if (sameContext()) {
        setState(() => _error = safeRpcTransferMessage(e, preview: true));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool?> _confirm(WalletTransferQuote q) => showDialog<bool>(
    context: context,
    builder:
        (context) => AlertDialog(
          scrollable: true,
          title: Text(
            _native ? 'Confirm transaction' : 'Confirm token transfer',
          ),
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              SelectableText(
                'To: ${q.recipient}${_contract == null ? '' : '\nContract: $_contract'}',
              ),
              ExactAssetAmount(
                prefix: 'Amount: ',
                units: q.amount,
                decimals: _decimals,
                symbol: _symbol,
              ),
              Text('Gas limit: ${q.gas}\nGas price: ${q.price} wei'),
              ExactAssetAmount(
                prefix: 'Maximum network fee: ',
                units: q.fee,
                decimals: AppConfig.current.nativeDecimals,
                symbol: AppConfig.current.nativeSymbol,
              ),
              if (_native)
                ExactAssetAmount(
                  prefix: 'Maximum total: ',
                  units: q.nativeCost,
                  decimals: _decimals,
                  symbol: _symbol,
                ),
              const Text(
                'If the gas price changes or the reviewed balance/gas limit is no longer sufficient, review again.',
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Confirm'),
            ),
          ],
        ),
  );

  @override
  Widget build(BuildContext context) {
    final owner =
        ref.watch(walletControllerProvider).valueOrNull?.activeAccount.address;
    final locked = ref.watch(appLockStateControllerProvider);
    final assets = ref.watch(assetsControllerProvider).valueOrNull ?? [];
    final balance = locked ? null : _asset(assets, owner, native: _native);
    final nativeBalance = locked ? null : _asset(assets, owner, native: true);
    final sending =
        (_native
                ? ref.watch(sendTransactionControllerProvider)
                : ref.watch(sendTokenControllerProvider))
            .isLoading;
    final enabled =
        !_busy && !sending && balance != null && nativeBalance != null;
    return ScaviumScaffold(
      appBar: AppBar(title: Text(_native ? 'Send' : 'Send $_symbol')),
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          SectionTitle(
            title: 'Send $_symbol',
            subtitle:
                _native
                    ? 'Send native SCAVIUM funds to another EVM address.'
                    : 'ERC-20 transfer for ${widget.token!.name}.',
          ),
          const SizedBox(height: 12),
          if (balance != null)
            CopyableAssetBalance(
              prefix: 'Available: ',
              units: balance.rawBalance,
              decimals: _decimals,
              symbol: _symbol,
            )
          else
            const Text('Balance unavailable. Refresh Assets.'),
          if (!_native && nativeBalance != null)
            CopyableAssetBalance(
              prefix: 'Available for gas: ',
              units: nativeBalance.rawBalance,
              decimals: AppConfig.current.nativeDecimals,
              symbol: AppConfig.current.nativeSymbol,
            ),
          TextField(
            controller: _to,
            enabled: !_busy && !locked,
            onChanged:
                (_) => setState(() {
                  _note = null;
                  _error = null;
                }),
            decoration: const InputDecoration(labelText: 'Recipient address'),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _amount,
            enabled: !_busy && !locked,
            onChanged:
                (_) => setState(() {
                  _note = null;
                  _error = null;
                }),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Amount ($_symbol)',
              suffixIcon: TextButton(
                onPressed: enabled ? () => _act(max: true) : null,
                child: const Text('MAX'),
              ),
            ),
          ),
          if (_note != null) Text(_note!),
          if (_error != null)
            SelectableText(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          const SizedBox(height: 24),
          ScaviumPrimaryButton(
            text:
                _busy
                    ? 'Processing...'
                    : _native
                    ? 'Continue'
                    : 'Review token transfer',
            isLoading: false,
            onPressed: enabled ? () => _act(max: false) : null,
          ),
        ],
      ),
    );
  }
}
