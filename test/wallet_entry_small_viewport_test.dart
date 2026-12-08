import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scavium_wallet/features/onboarding/presentation/wallet_entry_screen.dart';

void main() {
  testWidgets('wallet entry actions remain accessible in a short window', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 420);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(const MaterialApp(home: WalletEntryScreen()));
    expect(tester.takeException(), isNull);
    expect(find.text('Create wallet'), findsOneWidget);
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -450),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Restore backup'), findsOneWidget);
  });
}
