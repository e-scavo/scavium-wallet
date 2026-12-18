import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scavium_wallet/core/utils/evm_amounts.dart';
import 'package:scavium_wallet/app/theme/app_theme.dart';
import 'package:scavium_wallet/core/utils/evm_format.dart';
import 'package:scavium_wallet/features/blockchain/domain/native_send_preview.dart';
import 'package:scavium_wallet/features/blockchain/presentation/widgets/native_send_confirm_dialog.dart';
import 'package:scavium_wallet/shared/widgets/exact_asset_amount.dart';

void main() {
  test('full decimals, only trailing zeroes muted', () {
    final units = BigInt.parse('12345678900000000');
    expect(ExactAssetAmount.parts(units, 18), (
      significant: '0.0123456789',
      zeroes: '00000000',
    ));
    expect(ExactAssetAmount.parts(BigInt.one, 18), (
      significant: '0.000000000000000001',
      zeroes: '',
    ));
    expect(ExactAssetAmount.parts(BigInt.zero, 18), (
      significant: '0',
      zeroes: '',
    ));
    expect(ExactAssetAmount.parts(BigInt.from(100200), 6), (
      significant: '0.1002',
      zeroes: '00',
    ));
    expect(ExactAssetAmount.parts(BigInt.from(42), 0), (
      significant: '42',
      zeroes: '',
    ));
    expect(
      ExactAssetAmount.parts(
        BigInt.parse('9007199254740993000000000000000000'),
        18,
      ),
      (significant: '9007199254740993', zeroes: ''),
    );
    expect(ExactAssetAmount.parts(BigInt.parse('123456078900000000'), 18), (
      significant: '0.1234560789',
      zeroes: '00000000',
    ));
    expect(ExactAssetAmount.parts(BigInt.one, 255).significant.length, 257);
  });

  test(
    'decimal parsing exact and strict, no scientific notation or truncation',
    () {
      expect(
        EvmFormat.parseUnits('0.0123456789', 18),
        BigInt.parse('12345678900000000'),
      );
      expect(EvmFormat.parseUnits('0,000001', 6), BigInt.one);
      expect(
        EvmFormat.parseUnits('9007199254740993', 0),
        BigInt.parse('9007199254740993'),
      );
      for (final invalid in [
        '1e-3',
        'Infinity',
        '-1',
        '+1',
        '1.2.3',
        '0.0000001',
        '1,2.3',
      ]) {
        expect(() => EvmFormat.parseUnits(invalid, 6), throwsFormatException);
      }
      for (final invalid in ['1e-3', 'Infinity', '-1', '0', '0.0000']) {
        expect(EvmAmounts.isPositiveDecimal(invalid), isFalse);
      }
      expect(
        () => EvmFormat.parseUnits((BigInt.one << 256).toString(), 0),
        throwsFormatException,
      );
      expect(EvmFormat.formatUnits(BigInt.one, 18), '0.000000000000000001');
    },
  );

  for (final brightness in Brightness.values) {
    testWidgets(
      'exact native confirmation on narrow ${brightness.name} viewport',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(340, 620));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final value = BigInt.parse('12345678900000000');
        final fee = BigInt.from(21000000);
        var confirmed = false;
        await tester.pumpWidget(
          MaterialApp(
            theme:
                brightness == Brightness.dark
                    ? AppTheme.darkTheme
                    : AppTheme.lightTheme,
            home: Scaffold(
              body: NativeSendConfirmDialog(
                preview: NativeSendPreview(
                  toAddress: '0xd627627cB1105abF016C25A798a0Ff04bF08b8f7',
                  amountText: '0.0123456789',
                  amountWei: value,
                  gasLimit: BigInt.from(21000),
                  gasPriceWei: BigInt.from(1000),
                  estimatedFeeWei: fee,
                  totalCostWei: value + fee,
                ),
                onConfirm: () => confirmed = true,
              ),
            ),
          ),
        );
        final widgets =
            tester
                .widgetList<Text>(
                  find.descendant(
                    of: find.byType(ExactAssetAmount),
                    matching: find.byType(Text),
                  ),
                )
                .toList();
        final strings = widgets.map((w) => w.textSpan!.toPlainText()).toList();
        expect(
          strings,
          containsAll([
            'Amount: 0.012345678900000000 SCV',
            'Estimated fee: 0.000000000021000000 SCV',
            'Estimated total: 0.012345678921000000 SCV',
          ]),
        );
        final span = widgets.first.textSpan as TextSpan;
        final muted = span.children![1] as TextSpan;
        expect(muted.text, '00000000');
        final scheme =
            Theme.of(
              tester.element(find.byType(ExactAssetAmount).first),
            ).colorScheme;
        expect(
          muted.style!.color,
          Color.lerp(scheme.onSurface, scheme.surface, 0.40),
        );
        expect(muted.style!.color, isNot(scheme.onSurface));
        expect(muted.style!.color, isNot(scheme.surface));
        expect((span.children![0] as TextSpan).style?.color, isNull);
        expect(tester.takeException(), isNull);
        expect(confirmed, isFalse);
      },
    );
  }
  testWidgets('native confirmation Cancel closes review without sending', (
    tester,
  ) async {
    var confirmed = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: Builder(
            builder:
                (context) => TextButton(
                  child: const Text('Review transfer'),
                  onPressed:
                      () => showDialog<void>(
                        context: context,
                        builder:
                            (_) => NativeSendConfirmDialog(
                              preview: NativeSendPreview(
                                toAddress:
                                    '0x1111111111111111111111111111111111111111',
                                amountText: '1',
                                amountWei: BigInt.from(10).pow(18),
                                gasLimit: BigInt.from(21000),
                                gasPriceWei: BigInt.from(1000),
                                estimatedFeeWei: BigInt.from(21000000),
                                totalCostWei:
                                    BigInt.from(10).pow(18) +
                                    BigInt.from(21000000),
                              ),
                              onConfirm: () => confirmed = true,
                            ),
                      ),
                ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Review transfer'));
    await tester.pumpAndSettle();
    expect(find.text('Amount: 1 SCV', findRichText: true), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Confirm transaction'), findsNothing);
    expect(confirmed, isFalse);
  });
}
