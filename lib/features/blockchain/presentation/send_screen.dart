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
import 'package:scavium_wallet/features/lock/application/app_lock_state_controller.dart';
import 'package:scavium_wallet/features/assets/application/assets_controller.dart';
import 'package:scavium_wallet/features/blockchain/application/native_send_preview_controller.dart';
import 'package:scavium_wallet/features/blockchain/application/send_transaction_controller.dart';
import 'package:scavium_wallet/features/blockchain/presentation/widgets/native_send_confirm_dialog.dart';
import 'package:scavium_wallet/features/wallet/application/wallet_controller.dart';
import 'package:scavium_wallet/shared/widgets/scavium_primary_button.dart';
import 'package:scavium_wallet/shared/widgets/scavium_scaffold.dart';
import 'package:scavium_wallet/shared/widgets/section_title.dart';

class SendScreen extends ConsumerStatefulWidget {
  const SendScreen({super.key});

  @override
  ConsumerState<SendScreen> createState() => _SendScreenState();
}

class _SendScreenState extends ConsumerState<SendScreen> {
  final _toCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  String? _error;
  int _contextRevision = 0;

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

  Future<void> _prepareSend() async {
    if (!mounted) return;
    setState(() => _error = null);

    final to = _toCtrl.text.trim();
    final amountText = _amountCtrl.text.trim();

    if (!EvmAddressUtils.isValidAddress(to)) {
      if (!mounted) return;
      setState(() => _error = 'Dirección inválida');
      return;
    }

    if (!EvmAmounts.isPositiveDecimal(amountText)) {
      if (!mounted) return;
      setState(() => _error = 'Monto inválido');
      return;
    }

    if (EvmAmounts.hasTooManyDecimals(amountText, 18)) {
      if (!mounted) return;
      setState(() => _error = 'Demasiados decimales');
      return;
    }

    final currentAddress =
        ref.read(walletControllerProvider).valueOrNull?.activeAccount.address;
    if (currentAddress != null &&
        currentAddress.toLowerCase() == to.toLowerCase()) {
      if (!mounted) return;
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
    final assets = ref.read(assetsControllerProvider).valueOrNull ?? [];
    final nativeAssets = assets.where(
      (asset) =>
          asset.kind == AssetKind.native &&
          !asset.stale &&
          asset.accountContext?.address.toLowerCase() ==
              currentAddress.toLowerCase(),
    );
    if (nativeAssets.isEmpty) {
      setState(() => _error = 'Saldo no disponible. Actualizá Assets.');
      return;
    }
    final balance = nativeAssets.first.rawBalance;
    late final BigInt amount;
    try {
      amount = EvmFormat.parseUnits(
        amountText,
        AppConfig.current.nativeDecimals,
      );
    } on FormatException {
      setState(() => _error = 'Monto inválido');
      return;
    }
    if (amount > balance) {
      setState(() => _error = 'Saldo insuficiente');
      return;
    }

    final previewNotifier = ref.read(
      nativeSendPreviewControllerProvider.notifier,
    );

    await previewNotifier.buildPreview(
      toAddress: to,
      amountText: amountText,
      availableBalanceWei: balance,
    );
    if (!sameContext()) return;

    final previewState = ref.read(nativeSendPreviewControllerProvider);

    if (previewState.hasError) {
      setState(() => _error = nativePreviewErrorMessage(previewState.error));
      return;
    }

    final preview = previewState.valueOrNull;
    if (preview == null) return;

    if (!sameContext()) return;
    if (preview.toAddress.toLowerCase() != to.toLowerCase() ||
        preview.amountWei != amount ||
        preview.gasLimit <= BigInt.zero ||
        preview.gasPriceWei.isNegative ||
        preview.estimatedFeeWei != preview.gasLimit * preview.gasPriceWei ||
        preview.totalCostWei != amount + preview.estimatedFeeWei) {
      setState(() => _error = 'Preview inválido. Revisá nuevamente.');
      return;
    }
    if (preview.totalCostWei > balance) {
      setState(() => _error = 'Saldo insuficiente para monto + comisión');
      return;
    }

    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) {
        return NativeSendConfirmDialog(
          preview: preview,
          onConfirm: () {
            if (sameContext()) _sendConfirmed(to, amountText);
          },
        );
      },
    );

    if (!mounted) return;
  }

  Future<void> _sendConfirmed(String to, String amountText) async {
    final sendNotifier = ref.read(sendTransactionControllerProvider.notifier);

    await sendNotifier.sendNative(toAddress: to, amountText: amountText);

    if (!mounted) return;

    final state = ref.read(sendTransactionControllerProvider);

    if (state.hasError) {
      setState(
        () => _error = safeRpcTransferMessage(state.error, preview: false),
      );
      return;
    }

    final txHash = state.valueOrNull?.txHash;
    if (txHash == null) return;

    await showDialog<void>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Transaction sent'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Your transaction was submitted.'),
              const SizedBox(height: 12),
              SelectableText(txHash),
            ],
          ),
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

    if (!mounted) return;
  }

  @override
  Widget build(BuildContext context) {
    final previewState = ref.watch(nativeSendPreviewControllerProvider);
    final sendState = ref.watch(sendTransactionControllerProvider);

    final isBusy = previewState.isLoading || sendState.isLoading;

    return ScaviumScaffold(
      appBar: AppBar(title: const Text('Send')),
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          SectionTitle(
            title: 'Send ${AppConfig.current.nativeSymbol}',
            subtitle: 'Send native SCAVIUM funds to another EVM address.',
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
              labelText: 'Amount (${AppConfig.current.nativeSymbol})',
            ),
          ),
          const SizedBox(height: 24),
          ScaviumPrimaryButton(
            text: isBusy ? 'Processing...' : 'Continue',
            isLoading: isBusy,
            onPressed: isBusy ? null : _prepareSend,
          ),
        ],
      ),
    );
  }
}
