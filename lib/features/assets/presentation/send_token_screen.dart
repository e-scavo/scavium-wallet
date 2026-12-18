import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:scavium_wallet/core/config/app_config.dart';
import 'package:scavium_wallet/core/errors/app_exception.dart';
import 'package:scavium_wallet/core/security/screenshot_guard.dart';
import 'package:scavium_wallet/core/utils/evm_address.dart';
import 'package:scavium_wallet/core/utils/evm_amounts.dart';
import 'package:scavium_wallet/core/utils/evm_format.dart';
import 'package:scavium_wallet/features/assets/domain/asset_kind.dart';
import 'package:scavium_wallet/features/blockchain/data/scavium_rpc_service.dart';
import 'package:scavium_wallet/features/lock/application/app_lock_state_controller.dart';
import 'package:scavium_wallet/shared/widgets/exact_asset_amount.dart';
import 'package:scavium_wallet/features/assets/application/assets_controller.dart';
import 'package:scavium_wallet/features/assets/domain/token_info.dart';
import 'package:scavium_wallet/features/blockchain/application/send_token_controller.dart';
import 'package:scavium_wallet/features/wallet/application/wallet_controller.dart';
import 'package:scavium_wallet/shared/widgets/scavium_primary_button.dart';
import 'package:scavium_wallet/shared/widgets/scavium_scaffold.dart';
import 'package:scavium_wallet/shared/widgets/section_title.dart';

class SendTokenScreen extends ConsumerStatefulWidget {
  final TokenInfo token;

  const SendTokenScreen({super.key, required this.token});

  @override
  ConsumerState<SendTokenScreen> createState() => _SendTokenScreenState();
}

class _SendTokenScreenState extends ConsumerState<SendTokenScreen> {
  final _toCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  String? _error;
  int _contextRevision = 0;
  bool _reviewing = false;

  @override
  void initState() {
    super.initState();
    ScreenshotGuard.enableProtection();
    ref.listenManual(appLockStateControllerProvider, (previous, next) {
      if (next != previous) _contextRevision++;
    });
    ref.listenManual(walletControllerProvider, (previous, next) {
      if (previous?.valueOrNull?.activeAccount.address !=
          next.valueOrNull?.activeAccount.address) {
        _contextRevision++;
      }
    });
  }

  @override
  void dispose() {
    _toCtrl.dispose();
    _amountCtrl.dispose();
    ScreenshotGuard.disableProtection();
    super.dispose();
  }

  Future<void> _send() async {
    if (_reviewing || !mounted) return;
    setState(() => _error = null);

    final to = _toCtrl.text.trim();
    final amountText = _amountCtrl.text.trim();

    if (!EvmAddressUtils.isValidAddress(to)) {
      setState(() => _error = 'Dirección inválida');
      return;
    }

    if (!EvmAmounts.isPositiveDecimal(amountText)) {
      setState(() => _error = 'Monto inválido');
      return;
    }

    if (EvmAmounts.hasTooManyDecimals(amountText, widget.token.decimals)) {
      setState(() => _error = 'Demasiados decimales');
      return;
    }

    final currentAddress =
        ref.read(walletControllerProvider).valueOrNull?.activeAccount.address;
    if (currentAddress != null &&
        currentAddress.toLowerCase() == to.toLowerCase()) {
      setState(() => _error = 'No podés enviarte fondos a vos mismo');
      return;
    }

    if (currentAddress == null || ref.read(appLockStateControllerProvider)) {
      return;
    }
    final revision = _contextRevision;
    bool sameContext() =>
        mounted &&
        revision == _contextRevision &&
        !ref.read(appLockStateControllerProvider) &&
        ref.read(walletControllerProvider).valueOrNull?.activeAccount.address ==
            currentAddress;
    final assets = (ref.read(assetsControllerProvider).valueOrNull ?? []).where(
      (asset) =>
          !asset.stale &&
          asset.accountContext?.address.toLowerCase() ==
              currentAddress.toLowerCase(),
    );
    final tokenAssets = assets.where(
      (asset) =>
          asset.kind == AssetKind.erc20 &&
          asset.contractAddress?.toLowerCase() ==
              widget.token.contractAddress.toLowerCase() &&
          asset.decimals == widget.token.decimals,
    );
    final nativeAssets = assets.where(
      (asset) => asset.kind == AssetKind.native,
    );
    if (tokenAssets.isEmpty || nativeAssets.isEmpty) {
      setState(() => _error = 'Saldo no disponible. Actualizá Assets.');
      return;
    }
    final balance = tokenAssets.first.rawBalance;
    final nativeBalance = nativeAssets.first.rawBalance;
    late final BigInt amount;
    try {
      amount = EvmFormat.parseUnits(amountText, widget.token.decimals);
    } on FormatException {
      setState(() => _error = 'Monto inválido');
      return;
    }
    if (amount > balance) {
      setState(() => _error = 'Saldo insuficiente');
      return;
    }
    setState(() => _reviewing = true);
    try {
      final rpc = ref.read(scaviumRpcServiceProvider);
      final gas = await rpc.estimateGasForErc20Transfer(
        contractAddress: widget.token.contractAddress,
        toAddress: to,
        amountRaw: amount,
      );
      if (!sameContext()) return;
      final price = await rpc.getCurrentGasPriceWei();
      if (!sameContext()) return;
      if (gas <= BigInt.zero || price < BigInt.zero) {
        throw StateError('Invalid gas estimate');
      }
      final fee = gas * price;
      if (fee > nativeBalance) {
        setState(() => _error = 'Saldo SCV insuficiente para comisión');
        return;
      }
      if (!mounted) return;
      final approved = await showDialog<bool>(
        context: context,
        builder:
            (context) => AlertDialog(
              scrollable: true,
              title: const Text('Confirm token transfer'),
              content: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  SelectableText(
                    'To: $to\nContract: ${widget.token.contractAddress}',
                  ),
                  ExactAssetAmount(
                    prefix: 'Amount: ',
                    units: amount,
                    decimals: widget.token.decimals,
                    symbol: widget.token.symbol,
                  ),
                  Text(
                    'Gas limit estimate: $gas\nGas price estimate: $price wei',
                  ),
                  ExactAssetAmount(
                    prefix: 'Estimated network fee: ',
                    units: fee,
                    decimals: AppConfig.current.nativeDecimals,
                    symbol: AppConfig.current.nativeSymbol,
                  ),
                  const Text(
                    'Network fee is separate from the token amount and may change.',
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
      if (approved != true || !sameContext()) return;
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              _error =
                  'Unable to estimate transfer. Refresh balances and try again.',
        );
      }
      return;
    } finally {
      if (mounted) setState(() => _reviewing = false);
    }

    await ref
        .read(sendTokenControllerProvider.notifier)
        .sendToken(token: widget.token, toAddress: to, amountText: amountText);

    if (!mounted) return;
    final state = ref.read(sendTokenControllerProvider);
    if (state.hasError) {
      setState(
        () => _error = safeRpcTransferMessage(state.error, preview: false),
      );
      return;
    }

    final txHash = state.valueOrNull?.txHash;
    if (txHash == null || !mounted) return;

    showDialog<void>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Token transfer sent'),
          content: SelectableText(txHash),
          actions: [
            TextButton(
              onPressed: () async {
                final uri = Uri.parse(
                  '${AppConfig.current.txExplorerPath}/$txHash',
                );
                await launchUrl(uri, mode: LaunchMode.externalApplication);
              },
              child: const Text('Open explorer'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(sendTokenControllerProvider);

    return ScaviumScaffold(
      appBar: AppBar(title: Text('Send ${widget.token.symbol}')),
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          SectionTitle(
            title: 'Send ${widget.token.symbol}',
            subtitle: 'ERC-20 transfer for ${widget.token.name}.',
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _toCtrl,
            decoration: InputDecoration(
              labelText: 'Recipient address',
              errorText: _error,
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _amountCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Amount (${widget.token.symbol})',
            ),
          ),
          const SizedBox(height: 24),
          ScaviumPrimaryButton(
            text:
                state.isLoading
                    ? 'Sending...'
                    : _reviewing
                    ? 'Preparing...'
                    : 'Review token transfer',
            isLoading: state.isLoading,
            onPressed: state.isLoading || _reviewing ? null : _send,
          ),
        ],
      ),
    );
  }
}
