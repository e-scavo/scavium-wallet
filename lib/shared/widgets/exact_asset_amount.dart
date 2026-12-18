import 'package:flutter/material.dart';

/// Exact fixed-point representation. Whole amounts have no fractional tail;
/// only redundant fractional zeroes of non-integers are muted.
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
    if (active.isEmpty) {
      return (significant: (units ~/ divisor).toString(), zeroes: '');
    }
    return (
      significant: '${units ~/ divisor}.$active',
      zeroes: fraction.substring(active.length),
    );
  }

  @override
  Widget build(BuildContext context) {
    final parts = ExactAssetAmount.parts(units, decimals);
    // Blend only the redundant suffix toward the surrounding surface. The
    // inherited/explicit foreground of every significant digit stays intact.
    final theme = Theme.of(context).colorScheme;
    final span = TextSpan(
      style: style,
      children: [
        TextSpan(text: '$prefix${parts.significant}'),
        TextSpan(
          text: parts.zeroes,
          style: TextStyle(
            color: Color.lerp(theme.onSurface, theme.surface, 0.40),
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
