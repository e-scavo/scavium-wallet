import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scavium_wallet/core/errors/app_exception.dart';
import 'package:scavium_wallet/core/utils/evm_format.dart';
import 'package:scavium_wallet/features/assets/application/assets_controller.dart';
import 'package:scavium_wallet/features/assets/application/tx_history_controller.dart';
import 'package:scavium_wallet/features/assets/domain/token_info.dart';
import 'package:scavium_wallet/features/assets/domain/tx_history_entry.dart';
import 'package:scavium_wallet/features/assets/domain/tx_kind.dart';
import 'package:scavium_wallet/features/assets/domain/tx_status.dart';
import 'package:scavium_wallet/features/blockchain/data/scavium_rpc_service.dart';
import 'package:scavium_wallet/features/blockchain/domain/transaction_send_result.dart';
import 'package:scavium_wallet/features/blockchain/domain/wallet_transfer_quote.dart';

final sendTokenControllerProvider =
    AsyncNotifierProvider<SendTokenController, TransactionSendResult?>(
      SendTokenController.new,
    );

class SendTokenController extends AsyncNotifier<TransactionSendResult?> {
  @override
  Future<TransactionSendResult?> build() async {
    return null;
  }

  Future<void> sendToken({
    required TokenInfo token,
    required String toAddress,
    required String amountText,
    required WalletTransferQuote quote,
    required void Function() assertCurrent,
  }) async {
    state = const AsyncLoading();

    state = await AsyncValue.guard(() async {
      final rpc = ref.read(scaviumRpcServiceProvider);

      Future<void> record(String hash, {required bool confirmed}) async {
        try {
          await ref
              .read(txHistoryControllerProvider.notifier)
              .addEntry(
                TxHistoryEntry(
                  id: '${DateTime.now().microsecondsSinceEpoch}',
                  kind: TxKind.erc20Send,
                  status: confirmed ? TxStatus.confirmed : TxStatus.pending,
                  symbol: token.symbol,
                  tokenAddress: token.contractAddress,
                  toAddress: toAddress,
                  amountDisplay: amountText,
                  txHash: hash,
                  createdAt: DateTime.now(),
                ),
              );
        } catch (_) {
          // A storage failure cannot turn a known hash into a safe retry.
        }
      }

      try {
        if (quote.contract?.toLowerCase() !=
                token.contractAddress.toLowerCase() ||
            quote.recipient.toLowerCase() != toAddress.toLowerCase() ||
            quote.amount != EvmFormat.parseUnits(amountText, token.decimals)) {
          throw const AppException('Reviewed transfer changed');
        }
        final result = await rpc.sendReviewedWalletTransfer(
          quote,
          assertCurrent: assertCurrent,
        );
        await record(result.txHash, confirmed: result.confirmed);
        try {
          ref.invalidate(assetsControllerProvider);
          await ref.read(assetsControllerProvider.notifier).refreshAssets();
          await ref
              .read(txHistoryControllerProvider.notifier)
              .refreshStatuses();
        } catch (_) {
          // Preserve acknowledged result even when refresh fails.
        }
        return result;
      } on WalletTransferUncertain catch (error) {
        await record(error.hash, confirmed: false);
        rethrow;
      } catch (_) {
        throw const AppException(
          'Transfer not completed. Review the current balance, gas and transaction history before any new attempt.',
        );
      }
    });
  }
}
