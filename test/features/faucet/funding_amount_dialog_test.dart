import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scavium_wallet/features/faucet/presentation/funding_amount_dialog.dart';

void main() {
  final field = find.byKey(const ValueKey('funding-exact-amount'));
  final prepare = find.widgetWithText(FilledButton, 'Prepare quote');

  Future<void> open(
    WidgetTester tester, {
    BigInt? full,
    BigInt? next,
    ValueChanged<BigInt?>? result,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder:
                (context) => TextButton(
                  onPressed: () async {
                    final chosen = await showDialog<BigInt>(
                      context: context,
                      builder:
                          (_) => FundingAmountDialog(
                            asset: 'scv',
                            fullBudgetShortfall: full,
                            nextClaimShortfall: next,
                            decimals: 18,
                            symbol: 'SCV',
                          ),
                    );
                    result?.call(chosen);
                  },
                  child: const Text('Open'),
                ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'full budget 600M default; next claim 300M and custom edit remain exact',
    (tester) async {
      BigInt? result;
      await open(
        tester,
        full: BigInt.from(600000000),
        next: BigInt.from(300000000),
        result: (value) => result = value,
      );
      expect(tester.widget<TextField>(field).controller!.text, '600000000');
      expect(tester.widget<TextField>(field).keyboardType, TextInputType.text);
      expect(tester.widget<TextField>(field).focusNode!.hasFocus, isTrue);
      expect(find.text('Selected: 0.0000000006 SCV'), findsOneWidget);
      await tester.tap(find.text('Use amount').last);
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(field).controller!.text, '300000000');
      await tester.tap(find.text('Use amount').first);
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(field).controller!.text, '600000000');
      await tester.enterText(field, '46727000');
      await tester.pumpAndSettle();
      expect(find.text('Selected: 0.000000000046727 SCV'), findsOneWidget);
      // Hardware navigation and deletion must edit the same live controller.
      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(field).controller!.text, '4672700');
      await tester.tap(prepare);
      await tester.pumpAndSettle();
      expect(result, BigInt.from(4672700));
      expect(tester.takeException(), isNull);
    },
    variant: const TargetPlatformVariant({TargetPlatform.windows}),
  );

  testWidgets(
    'unknown/covered targets are not prefilled; invalid pasted input cannot be quoted',
    (tester) async {
      await open(tester, full: BigInt.zero);
      expect(tester.widget<TextField>(field).controller!.text, isEmpty);
      expect(tester.widget<FilledButton>(prepare).onPressed, isNull);
      for (final invalid in [
        '0',
        '01',
        '-1',
        '1.5',
        '1e18',
        '1 2',
        '9' * 79,
        (BigInt.one << 256).toString(),
      ]) {
        await tester.enterText(field, invalid);
        await tester.pumpAndSettle();
        expect(tester.widget<TextField>(field).controller!.text, invalid);
        expect(tester.widget<FilledButton>(prepare).onPressed, isNull);
      }
      await tester.enterText(
        field,
        ((BigInt.one << 256) - BigInt.one).toString(),
      );
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(prepare).onPressed, isNotNull);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'amount picker scrolls in compact viewport and cancels without amount',
    (tester) async {
      tester.view.physicalSize = const Size(360, 480);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      bool closed = false;
      await open(
        tester,
        full: BigInt.from(600000000),
        next: BigInt.from(300000000),
        result: (value) {
          expect(value, isNull);
          closed = true;
        },
      );
      await tester.ensureVisible(find.text('Cancel'));
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(closed, isTrue);
      expect(tester.takeException(), isNull);
    },
  );
}
