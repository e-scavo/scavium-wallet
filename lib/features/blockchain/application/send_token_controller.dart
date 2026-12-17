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
  }) async {
    state = const AsyncLoading();

    state = await AsyncValue.guard(() async {
      final rpc = ref.read(scaviumRpcServiceProvider);

      try {
        final amountRaw = EvmFormat.parseUnits(amountText, token.decimals);
        if (amountRaw <= BigInt.zero) {
          throw Exception('Monto inválido');
        }

        final result = await rpc.sendErc20Transaction(
          contractAddress: token.contractAddress,
          toAddress: toAddress,
          amountRaw: amountRaw,
        );

        await ref
            .read(txHistoryControllerProvider.notifier)
            .addEntry(
              TxHistoryEntry(
                id: '${DateTime.now().microsecondsSinceEpoch}',
                kind: TxKind.erc20Send,
                status:
                    result.confirmed ? TxStatus.confirmed : TxStatus.pending,
                symbol: token.symbol,
                tokenAddress: token.contractAddress,
                toAddress: toAddress,
                amountDisplay: amountText,
                txHash: result.txHash,
                createdAt: DateTime.now(),
              ),
            );

        ref.invalidate(assetsControllerProvider);
        await ref.read(assetsControllerProvider.notifier).refreshAssets();
        await ref.read(txHistoryControllerProvider.notifier).refreshStatuses();

        return result;
      } catch (e) {
        final normalized = await rpc.normalizeRpcError(e);
        throw AppException(
          safeUserFacingError(
            AppException(normalized),
            fallback:
                'Token transfer could not be sent. Check the recipient and amount, then try again.',
          ),
        );
      }
    });
  }
}
