import 'package:flutter/material.dart';

/// Full fixed-point representation; only redundant fractional zeroes are muted.
/// No rounding, abbreviation, locale parsing or floating-point arithmetic.
class ExactAssetAmount extends StatelessWidget {
  final BigInt units;
  final int decimals;
  final String symbol;
  final String prefix;
  final String suffix;
  final TextStyle? style;
  final TextAlign? textAlign;
  final bool selectable;

  const ExactAssetAmount({
    super.key,
    required this.units,
    required this.decimals,
    this.symbol = '',
    this.prefix = '',
    this.suffix = '',
    this.style,
    this.textAlign,
    this.selectable = false,
  });

  static ({String significant, String zeroes}) parts(
    BigInt units,
    int decimals,
  ) {
    if (units.isNegative || decimals < 0 || decimals > 255) {
      throw ArgumentError('Invalid asset amount or precision');
    }
    if (decimals == 0) return (significant: units.toString(), zeroes: '');
    final divisor = BigInt.from(10).pow(decimals);
    final fraction = (units % divisor).toString().padLeft(decimals, '0');
    final active = fraction.replaceFirst(RegExp(r'0+$'), '');
    return (
      significant: '${units ~/ divisor}${active.isEmpty ? '' : '.$active'}',
      zeroes:
          '${active.isEmpty ? '.' : ''}${fraction.substring(active.length)}',
    );
  }

  @override
  Widget build(BuildContext context) {
    final parts = ExactAssetAmount.parts(units, decimals);
    final span = TextSpan(
      style: style,
      children: [
        TextSpan(text: '$prefix${parts.significant}'),
        TextSpan(
          text: parts.zeroes,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        TextSpan(text: '${symbol.isEmpty ? '' : ' $symbol'}$suffix'),
      ],
    );
    return selectable
        ? SelectableText.rich(span, textAlign: textAlign)
        : Text.rich(span, textAlign: textAlign);
  }
}
