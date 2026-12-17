import 'package:flutter/material.dart';
import 'package:scavium_wallet/core/config/app_config.dart';
import 'package:scavium_wallet/shared/widgets/exact_asset_amount.dart';
import 'package:scavium_wallet/features/blockchain/domain/native_send_preview.dart';

class NativeSendConfirmDialog extends StatelessWidget {
  final NativeSendPreview preview;
  final VoidCallback onConfirm;

  const NativeSendConfirmDialog({
    super.key,
    required this.preview,
    required this.onConfirm,
  });

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Confirm transaction'),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SelectableText('To: ${preview.toAddress}'),
          const SizedBox(height: 12),
          ExactAssetAmount(
            prefix: 'Amount: ',
            units: preview.amountWei,
            decimals: AppConfig.current.nativeDecimals,
            symbol: AppConfig.current.nativeSymbol,
          ),
          const SizedBox(height: 8),
          Text('Gas limit: ${preview.gasLimit}'),
          const SizedBox(height: 8),
          Text('Gas price: ${preview.gasPriceWei} wei'),
          const SizedBox(height: 8),
          ExactAssetAmount(
            prefix: 'Estimated fee: ',
            units: preview.estimatedFeeWei,
            decimals: AppConfig.current.nativeDecimals,
            symbol: AppConfig.current.nativeSymbol,
          ),
          const SizedBox(height: 8),
          ExactAssetAmount(
            prefix: 'Estimated total: ',
            units: preview.totalCostWei,
            decimals: AppConfig.current.nativeDecimals,
            symbol: AppConfig.current.nativeSymbol,
          ),
          const Text('Network fee may change before submission.'),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () {
            Navigator.of(context).pop();
            onConfirm();
          },
          child: const Text('Confirm'),
        ),
      ],
    );
  }
}
