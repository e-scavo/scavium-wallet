import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_campaign_funding.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_intent_6572.dart';

/// A read-only amount picker. No signing, network request or ledger mutation.
/// Keep controller and focus node owned by the route, not its caller.
class FundingAmountDialog extends StatefulWidget {
  final String asset;
  final BigInt? fullBudgetShortfall;
  final BigInt? nextClaimShortfall;
  final int decimals;
  final String symbol;

  const FundingAmountDialog({
    super.key,
    required this.asset,
    required this.fullBudgetShortfall,
    required this.nextClaimShortfall,
    required this.decimals,
    required this.symbol,
  });

  @override
  State<FundingAmountDialog> createState() => _FundingAmountDialogState();
}

class _FundingAmountDialogState extends State<FundingAmountDialog> {
  late final TextEditingController _amount;
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    // Full-budget suggestion is shown explicitly; never send automatically.
    final target = widget.fullBudgetShortfall;
    final text =
        target != null && target > BigInt.zero ? target.toString() : '';
    _amount = TextEditingController.fromValue(
      TextEditingValue(
        text: text,
        selection: TextSelection(baseOffset: 0, extentOffset: text.length),
      ),
    );
  }

  @override
  void dispose() {
    _amount.dispose();
    _focus.dispose();
    super.dispose();
  }

  BigInt? _parse(String text) {
    try {
      return uint6572(text, positive: true);
    } catch (_) {
      return null;
    }
  }

  void _use(BigInt value) {
    final text = value.toString();
    _amount.value = TextEditingValue(
      text: text,
      selection: TextSelection(baseOffset: 0, extentOffset: text.length),
    );
    _focus.requestFocus();
  }

  String _human(BigInt amount) =>
      '${FaucetCampaignFunding.formatUnits(amount, widget.decimals)} ${widget.symbol}';

  Widget _suggestion(String label, BigInt? value) => Row(
    children: [
      Expanded(
        child: Text(
          '$label: ${value == null ? 'Not available' : _human(value)}',
        ),
      ),
      TextButton(
        onPressed:
            value != null && value > BigInt.zero ? () => _use(value) : null,
        child: const Text('Use amount'),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text('Exact ${widget.asset.toUpperCase()} funding amount'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Choose a planning target or enter a custom amount. Partial funding is permitted.',
        ),
        _suggestion('Full-budget shortfall', widget.fullBudgetShortfall),
        _suggestion('Next-claim shortfall', widget.nextClaimShortfall),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: _amount,
          builder:
              (context, value, _) => TextField(
                key: const ValueKey('funding-exact-amount'),
                controller: _amount,
                focusNode: _focus,
                autofocus: true,
                // Standard keyboard on desktop; numeric input hint on mobile.
                keyboardType:
                    const {
                          TargetPlatform.android,
                          TargetPlatform.iOS,
                        }.contains(defaultTargetPlatform)
                        ? TextInputType.number
                        : TextInputType.text,
                autocorrect: false,
                enableSuggestions: false,
                smartDashesType: SmartDashesType.disabled,
                smartQuotesType: SmartQuotesType.disabled,
                maxLength: 78,
                // Do not truncate or filter a paste into a different valid amount.
                maxLengthEnforcement: MaxLengthEnforcement.none,
                decoration: InputDecoration(
                  labelText: 'Exact base units (wei)',
                  errorText:
                      value.text.isNotEmpty && _parse(value.text) == null
                          ? 'Enter a positive whole number within uint256.'
                          : null,
                ),
              ),
        ),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: _amount,
          builder: (_, value, _) {
            final amount = _parse(value.text);
            return Text(
              amount == null
                  ? 'No valid amount selected.'
                  : 'Selected: ${_human(amount)}',
            );
          },
        ),
        const Text(
          'Funds enter shared custody; no owner withdrawal is currently available. Preparing a quote does not authorize or send funds.',
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      ValueListenableBuilder<TextEditingValue>(
        valueListenable: _amount,
        builder: (_, value, _) {
          final amount = _parse(value.text);
          return FilledButton(
            onPressed:
                amount == null ? null : () => Navigator.pop(context, amount),
            child: const Text('Prepare quote'),
          );
        },
      ),
    ],
  );
}
