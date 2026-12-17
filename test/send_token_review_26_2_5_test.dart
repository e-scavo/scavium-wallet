import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scavium_wallet/features/assets/application/assets_controller.dart';
import 'package:scavium_wallet/features/assets/domain/asset_account_context.dart';
import 'package:scavium_wallet/features/assets/domain/asset_item.dart';
import 'package:scavium_wallet/features/assets/domain/asset_kind.dart';
import 'package:scavium_wallet/features/assets/domain/token_info.dart';
import 'package:scavium_wallet/features/assets/presentation/send_token_screen.dart';
import 'package:scavium_wallet/features/blockchain/application/send_token_controller.dart';
import 'package:scavium_wallet/features/blockchain/data/scavium_rpc_service.dart';
import 'package:scavium_wallet/features/blockchain/domain/transaction_send_result.dart';
import 'package:scavium_wallet/features/lock/application/app_lock_state_controller.dart';
import 'package:scavium_wallet/features/wallet/application/wallet_controller.dart';
import 'package:scavium_wallet/shared/widgets/exact_asset_amount.dart';
import 'features/faucet/faucet_policy_6564_integration_test.dart'
    show TestWalletController;
import 'features/faucet/faucet_campaign_funding_test.dart' show owner;

const token = TokenInfo(
  contractAddress: '0x1111111111111111111111111111111111111111',
  name: 'Test',
  symbol: 'FIX',
  decimals: 6,
);

class FakeAssets extends AssetsController {
  @override
  Future<List<AssetItem>> build() async {
    final account =
        (await ref.watch(walletControllerProvider.future))!.activeAccount;
    final context = AssetAccountContext.fromWalletAccount(account);
    return [
      AssetItem(
        kind: AssetKind.native,
        title: 'SCV',
        symbol: 'SCV',
        contractAddress: null,
        decimals: 18,
        rawBalance: BigInt.from(1000000000),
        displayBalance: '0.000000001',
        accountContext: context,
      ),
      AssetItem(
        kind: AssetKind.erc20,
        title: token.name,
        symbol: token.symbol,
        contractAddress: token.contractAddress,
        decimals: token.decimals,
        rawBalance: BigInt.parse('9007199254740993'),
        displayBalance: '9007199254.740993',
        accountContext: context,
      ),
    ];
  }
}

class FakeRPC implements ScaviumRpcService {
  int quotes = 0;
  @override
  Future<BigInt> estimateGasForErc20Transfer({
    required String contractAddress,
    required String toAddress,
    required BigInt amountRaw,
  }) async {
    quotes++;
    return BigInt.from(46727);
  }

  @override
  Future<BigInt> getCurrentGasPriceWei() async => BigInt.from(1000);
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class FakeSender extends SendTokenController {
  int sends = 0;
  @override
  Future<void> sendToken({
    required TokenInfo token,
    required String toAddress,
    required String amountText,
  }) async {
    sends++;
    // No real transaction.
    state = const AsyncData<TransactionSendResult?>(null);
  }
}

void main() {
  testWidgets(
    'exact balance boundary, review, cancel and lock invalidate before send',
    (tester) async {
      final rpc = FakeRPC();
      final sender = FakeSender();
      final container = ProviderContainer(
        overrides: [
          walletControllerProvider.overrideWith(TestWalletController.new),
          assetsControllerProvider.overrideWith(FakeAssets.new),
          scaviumRpcServiceProvider.overrideWithValue(rpc),
          sendTokenControllerProvider.overrideWith(() => sender),
        ],
      );
      addTearDown(container.dispose);
      await container.read(walletControllerProvider.future);
      await container.read(assetsControllerProvider.future);
      container.read(appLockStateControllerProvider.notifier).unlock();
      expect(
        container.read(walletControllerProvider).value!.activeAccount.address,
        owner,
      );
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: SendTokenScreen(token: token)),
        ),
      );
      await tester.pumpAndSettle();
      final fields = find.byType(TextField);
      await tester.enterText(
        fields.at(0),
        '0x2222222222222222222222222222222222222222',
      );
      await tester.enterText(fields.at(1), '9007199254.740994');
      await tester.tap(find.text('Review token transfer'));
      await tester.pumpAndSettle();
      expect(find.text('Saldo insuficiente'), findsOneWidget);
      expect(rpc.quotes, 0);
      await tester.enterText(fields.at(1), '0.1234');
      await tester.tap(find.text('Review token transfer'));
      await tester.pumpAndSettle();
      expect(find.text('Confirm token transfer'), findsOneWidget);
      final amounts = tester.widgetList<ExactAssetAmount>(
        find.byType(ExactAssetAmount),
      );
      expect(
        amounts.any((a) => a.units == BigInt.from(123400) && a.decimals == 6),
        isTrue,
      );
      expect(
        amounts.any(
          (a) => a.units == BigInt.from(46727000) && a.decimals == 18,
        ),
        isTrue,
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(sender.sends, 0);
      await tester.tap(find.text('Review token transfer'));
      await tester.pumpAndSettle();
      container.read(appLockStateControllerProvider.notifier).lock();
      container.read(appLockStateControllerProvider.notifier).unlock();
      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();
      expect(sender.sends, 0);
      await tester.tap(find.text('Review token transfer'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();
      expect(sender.sends, 1);
      expect(tester.takeException(), isNull);
    },
  );
}
