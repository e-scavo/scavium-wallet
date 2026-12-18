import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scavium_wallet/core/errors/app_exception.dart';
import 'package:scavium_wallet/features/blockchain/application/native_send_preview_controller.dart';
import 'package:scavium_wallet/features/blockchain/data/scavium_rpc_service.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_errors.dart';
import 'package:web3dart/web3dart.dart';

class RpcFixture implements ScaviumRpcService {
  int quotes = 0;
  BigInt gas = BigInt.from(21000);
  bool fail = false;
  @override
  Future<BigInt> getCurrentGasPriceWei() async => BigInt.from(1000);
  @override
  Future<BigInt> estimateGasForNativeTransfer({
    required EthereumAddress to,
    required EtherAmount value,
  }) async {
    quotes++;
    if (fail) {
      throw StateError(
        'Cannot remove X wei from account, balance is only Y\n at org.hyperledger.besu secret',
      );
    }
    return gas;
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  test(
    'balance including intrinsic and actual fee checked, RPC errors sanitized',
    () async {
      final rpc = RpcFixture();
      final container = ProviderContainer(
        overrides: [scaviumRpcServiceProvider.overrideWithValue(rpc)],
      );
      addTearDown(container.dispose);
      final provider = nativeSendPreviewControllerProvider;
      await container.read(provider.future);
      final ctrl = container.read(provider.notifier);
      Future<void> preview(int balance) => ctrl.buildPreview(
        toAddress: '0x2222222222222222222222222222222222222222',
        amountText: '0.000000001',
        availableBalanceWei: BigInt.from(balance),
      );
      await preview(1000000000);
      expect(rpc.quotes, 0);
      expect(
        nativePreviewErrorMessage(container.read(provider).error),
        'Saldo insuficiente para monto + comisión',
      );
      await preview(1021000000);
      expect(rpc.quotes, 1);
      expect(
        container.read(provider).value!.totalCostWei,
        BigInt.from(1021000000),
      );
      rpc.gas = BigInt.from(22000);
      await preview(1021000000);
      expect(container.read(provider).hasError, isTrue);
      rpc.fail = true;
      await preview(1050000000);
      expect(
        nativePreviewErrorMessage(container.read(provider).error),
        'Saldo insuficiente para monto + comisión',
      );
      expect(
        nativePreviewErrorMessage(Exception('RPC confidential stack')),
        isNot(contains('confidential')),
      );
    },
  );
  test('registration diagnostics do not reveal signed URL or body', () {
    const secret = 'https://example.test?wallet_signature=secret';
    expect(
      ownerRegistrationReadDiagnostic(
        const FaucetServerError(secret, statusCode: 503),
      ),
      contains('HTTP 503'),
    );
    expect(
      ownerRegistrationReadDiagnostic(
        const FaucetServerError(secret, statusCode: 503),
      ),
      isNot(contains('secret')),
    );
    expect(
      ownerRegistrationReadDiagnostic(const FaucetInvalidResponseError(secret)),
      contains('invalid registration response'),
    );
  });
}
