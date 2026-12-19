import 'package:scavium_wallet/features/blockchain/domain/wallet_transfer_quote.dart';
import 'package:scavium_wallet/core/config/app_config.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:scavium_wallet/features/blockchain/presentation/send_screen.dart';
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
  Future<WalletTransferQuote> quoteWalletTransfer({
    required String owner,
    required String recipient,
    required String? contract,
    required BigInt? amount,
  }) async {
    quotes++;
    final tokenBalance = BigInt.parse('9007199254740993');
    final nativeBalance = BigInt.from(1000000000);
    final price = BigInt.from(1000);
    final calculated = await calculateTransferAmount(
      nativeBalance: nativeBalance,
      assetBalance: contract == null ? nativeBalance : tokenBalance,
      price: price,
      native: contract == null,
      requested: amount,
      estimate: (_) async => BigInt.from(contract == null ? 21000 : 46727),
    );
    return WalletTransferQuote(
      owner: owner,
      recipient: recipient,
      contract: contract,
      chainId: AppConfig.current.chainId,
      amount: calculated.amount,
      gas: calculated.gas,
      price: price,
      nativeBalance: nativeBalance,
      assetBalance: contract == null ? nativeBalance : tokenBalance,
    );
  }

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
    required WalletTransferQuote quote,
    required void Function() assertCurrent,
  }) async {
    assertCurrent();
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
      await tester.enterText(fields.at(1), '0.1234');
      await tester.tap(find.text('Review token transfer'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();
      expect(sender.sends, 1);
      expect(tester.takeException(), isNull);
    },
  );
  for (final native in [true, false]) {
    testWidgets(
      'MAX and copy balance are exact; no broadcast before explicit review ($native)',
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
        String? clipboard;
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'Clipboard.setData') {
              clipboard = (call.arguments as Map)['text'] as String;
            }
            return null;
          },
        );
        addTearDown(
          () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            null,
          ),
        );
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              home:
                  native
                      ? const SendScreen()
                      : const SendTokenScreen(token: token),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find
              .byTooltip(native ? 'Copy SCV balance' : 'Copy FIX balance')
              .first,
        );
        await tester.pumpAndSettle();
        expect(clipboard, native ? '0.000000001' : '9007199254.740993');
        final fields = find.byType(TextField);
        await tester.enterText(
          fields.at(0),
          '0x2222222222222222222222222222222222222222',
        );
        await tester.tap(find.text('MAX'));
        await tester.pumpAndSettle();
        expect(
          tester.widget<TextField>(fields.at(1)).controller!.text,
          native ? '0.000000000979' : '9007199254.740993',
        );
        expect(sender.sends, 0);
        expect(
          find.text(native ? 'Confirm transaction' : 'Confirm token transfer'),
          findsNothing,
        );
        final review = find.text(native ? 'Continue' : 'Review token transfer');
        await tester.ensureVisible(review);
        await tester.tap(review);
        await tester.pumpAndSettle();
        expect(
          find.text(native ? 'Confirm transaction' : 'Confirm token transfer'),
          findsOneWidget,
        );
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(sender.sends, 0);
        if (native) {
          await tester.enterText(fields.at(1), '0.000000001');
          await tester.tap(review);
          await tester.pumpAndSettle();
          expect(
            find.text('Saldo insuficiente para monto + comisión'),
            findsOneWidget,
          );
        }
      },
    );
  }
}
