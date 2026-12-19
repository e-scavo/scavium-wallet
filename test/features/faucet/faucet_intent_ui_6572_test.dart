import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_intent_service_6572.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_intent_journal_6572.dart';
import 'package:scavium_wallet/features/wallet/application/wallet_controller.dart';
import 'package:scavium_wallet/features/lock/application/app_lock_state_controller.dart';
import 'faucet_policy_6564_integration_test.dart' show TestWalletController;
import 'faucet_campaign_funding_test.dart' show owner;
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_intent_6572.dart';
import 'package:scavium_wallet/features/faucet/presentation/faucet_intent_ui_6572.dart';

class EmptyJournalService implements FaucetIntentService6572 {
  int reads = 0;
  Completer<List<OwnerIntentRecord6572>>? delayed;
  @override
  Future<List<OwnerIntentRecord6572>> saved(String address) async {
    expect(address, owner);
    reads++;
    return delayed == null ? [] : delayed!.future;
  }

  @override
  dynamic noSuchMethod(Invocation i) =>
      throw StateError('Unexpected recovery operation');
}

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
  testWidgets(
    'empty local journal is visible and a lock invalidates pending reads',
    (tester) async {
      final service = EmptyJournalService();
      final container = ProviderContainer(
        overrides: [
          walletControllerProvider.overrideWith(TestWalletController.new),
          faucetIntentService6572Provider.overrideWithValue(service),
        ],
      );
      addTearDown(container.dispose);
      await container.read(walletControllerProvider.future);
      container.read(appLockStateControllerProvider.notifier).unlock();
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: Scaffold(body: FaucetIntentRecoveryPanel6572(owner: owner)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(service.reads, 0);
      final button = find.text('Load managed operation journal');
      final empty = find.text(
        'No managed operations saved on this device for this account and network.',
      );
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(empty, findsOneWidget);
      service.delayed = Completer();
      await tester.tap(button);
      await tester.pump();
      container.read(appLockStateControllerProvider.notifier).lock();
      await tester.pump();
      expect(button, findsNothing);
      container.read(appLockStateControllerProvider.notifier).unlock();
      service.delayed!.complete([]);
      await tester.pumpAndSettle();
      expect(empty, findsNothing);
      expect(service.reads, 2);
    },
  );
}
