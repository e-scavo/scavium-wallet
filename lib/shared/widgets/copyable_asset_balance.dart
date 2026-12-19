import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:scavium_wallet/core/utils/evm_format.dart';
import 'package:scavium_wallet/shared/widgets/exact_asset_amount.dart';

class CopyableAssetBalance extends StatelessWidget {
  final BigInt units;
  final int decimals;
  final String symbol, prefix, suffix;
  final bool enabled;
  final TextStyle? style;
  const CopyableAssetBalance({
    super.key,
    required this.units,
    required this.decimals,
    required this.symbol,
    this.prefix = '',
    this.suffix = '',
    this.enabled = true,
    this.style,
  });

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: ExactAssetAmount(
          units: units,
          decimals: decimals,
          symbol: symbol,
          prefix: prefix,
          suffix: suffix,
          style: style,
        ),
      ),
      IconButton(
        tooltip: 'Copy $symbol balance',
        onPressed:
            !enabled
                ? null
                : () async {
                  try {
                    await Clipboard.setData(
                      ClipboardData(
                        text: EvmFormat.formatUnits(units, decimals),
                      ),
                    );
                    if (context.mounted) {
                      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                        const SnackBar(content: Text('Exact balance copied')),
                      );
                    }
                  } catch (_) {
                    if (context.mounted) {
                      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                        const SnackBar(content: Text('Unable to copy balance')),
                      );
                    }
                  }
                },
        icon: const Icon(Icons.copy_outlined),
      ),
    ],
  );
}
