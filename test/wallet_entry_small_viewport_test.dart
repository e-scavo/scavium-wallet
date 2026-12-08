import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scavium_wallet/features/onboarding/presentation/onboarding_screen.dart';
import 'package:scavium_wallet/features/onboarding/presentation/wallet_entry_screen.dart';

void main() {
  testWidgets('onboarding and wallet entry remain separate screens', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: OnboardingScreen()));
    expect(tester.takeException(), isNull);
    expect(find.text('Your gateway to the SCAVIUM network'), findsOneWidget);
    expect(find.text('Get started'), findsOneWidget);
    expect(find.text('Create wallet'), findsNothing);

    await tester.pumpWidget(const MaterialApp(home: WalletEntryScreen()));
    expect(tester.takeException(), isNull);
    expect(find.text('Set up your wallet'), findsOneWidget);
    expect(find.text('Get started'), findsNothing);
  });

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
    expect(find.byType(SingleChildScrollView), findsOneWidget);
    expect(find.text('Create wallet'), findsOneWidget);
    expect(find.text('Import wallet'), findsOneWidget);
    expect(find.text('Restore backup'), findsOneWidget);

    await tester.ensureVisible(find.text('Restore backup'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Restore backup').hitTestable(), findsOneWidget);
  });
}
