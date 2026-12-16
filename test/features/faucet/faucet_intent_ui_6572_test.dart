import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_intent_6572.dart';
import 'package:scavium_wallet/features/faucet/presentation/faucet_intent_ui_6572.dart';

void main() {
  final fixtures = object6572(
    jsonDecode(
      File(
        'docs/faucet6572_contract/SCAVIUM_Faucet_Impl26_FIXTURES_OWNER_ECONOMICO_Corte6572.json',
      ).readAsStringSync(),
    ),
  );
  final vectors = object6572(fixtures['intent_vectors']);
  for (final entry in vectors.entries.where(
    (e) => e.key.startsWith('deposit_') || e.key == 'campaign_enable_verified',
  )) {
    testWidgets('exact intent review retains every signed field ${entry.key}', (
      tester,
    ) async {
      final raw = object6572(object6572(entry.value)['challenge']);
      final intent = OwnerIntent6572.fromJson(raw['intent']);
      final before = await intent.digest();
      bool? authorized;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder:
                  (context) => TextButton(
                    onPressed: () async {
                      authorized = await confirmIntent6572(
                        context,
                        intent,
                        observedDepositWei:
                            intent.deposit ? BigInt.from(600000000) : null,
                      );
                    },
                    child: const Text('Review'),
                  ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Review'));
      await tester.pumpAndSettle();
      final text =
          tester.widget<SelectableText>(find.byType(SelectableText)).data!;
      for (final field in intent.fields.entries) {
        expect(text, contains('${field.key}: ${field.value}'));
      }
      if (intent.deposit) {
        expect(text, contains('Observed deposit: 600000000 base units'));
        expect(text, contains('not the deposit credit'));
        expect(text, contains('No new blockchain transfer or claim is sent.'));
      }
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(authorized, isFalse);
      expect(await intent.digest(), before);
      expect(tester.takeException(), isNull);
    });
  }
}
