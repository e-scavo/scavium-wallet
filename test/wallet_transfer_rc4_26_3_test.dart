import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:scavium_wallet/core/config/app_config.dart';
import 'package:scavium_wallet/core/services/local_storage_service.dart';
import 'package:scavium_wallet/core/utils/evm_format.dart';
import 'package:scavium_wallet/features/blockchain/data/scavium_rpc_service.dart';
import 'package:scavium_wallet/features/blockchain/domain/wallet_transfer_quote.dart';
import 'package:web3dart/crypto.dart';
import 'package:web3dart/web3dart.dart';
import 'features/faucet/faucet_funding_transfer_test.dart' show MockWallet;

const recipient = '0x2222222222222222222222222222222222222222';
const token = '0x1111111111111111111111111111111111111111';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final balance = BigInt.parse('12345678901234567');
  final price = BigInt.from(1000);
  test(
    'native exact maximum, variable gas, full balance rejected before estimate',
    () async {
      var calls = 0;
      Future<BigInt> estimate(BigInt amount) async {
        calls++;
        return BigInt.from(22000);
      }

      final max = await calculateTransferAmount(
        nativeBalance: balance,
        assetBalance: balance,
        price: price,
        native: true,
        requested: null,
        estimate: estimate,
      );
      expect(max.amount + max.gas * price, balance);
      expect(calls, 2);
      expect(
        EvmFormat.parseUnits(EvmFormat.formatUnits(max.amount, 18), 18),
        max.amount,
      );
      calls = 0;
      await expectLater(
        calculateTransferAmount(
          nativeBalance: balance,
          assetBalance: balance,
          price: price,
          native: true,
          requested: balance,
          estimate: estimate,
        ),
        throwsStateError,
      );
      expect(calls, 0);
    },
  );
  test(
    'ERC-20 maximum preserves uint256 exact amount and reserves separate SCV',
    () async {
      final raw = (BigInt.one << 255) + BigInt.one;
      Future<BigInt> estimate(BigInt value) async {
        expect(value, raw);
        return BigInt.from(46500);
      }

      final fee = BigInt.from(46500) * price;
      final max = await calculateTransferAmount(
        nativeBalance: fee,
        assetBalance: raw,
        price: price,
        native: false,
        requested: null,
        estimate: estimate,
      );
      expect(max.amount, raw);
      expect(EvmFormat.parseUnits(EvmFormat.formatUnits(raw, 18), 18), raw);
      await expectLater(
        calculateTransferAmount(
          nativeBalance: fee - BigInt.one,
          assetBalance: raw,
          price: price,
          native: false,
          requested: null,
          estimate: estimate,
        ),
        throwsStateError,
      );
    },
  );

  for (final scenario in [
    'native',
    'token',
    'price',
    'balance',
    'gas',
    'lock',
    'signer',
    'nonce',
    'chain',
    'uncertain',
  ]) {
    test('real RPC reviewed send via mock transport: $scenario', () async {
      SharedPreferences.setMockInitialValues({});
      final wallet = MockWallet();
      var gas = BigInt.from(21000);
      var livePrice = price;
      var liveBalance = balance;
      var chain = AppConfig.current.chainId;
      var locked = false;
      var writes = 0;
      var nonceReads = 0;
      var rechecking = false;
      String? signedRaw;
      final rpc = ScaviumRpcService(
        walletRepository: wallet,
        localStorage: LocalStorageService(),
        client: MockClient((req) async {
          final body = jsonDecode(req.body) as Map;
          final params = body['params'] as List;
          dynamic result;
          switch (body['method']) {
            case 'eth_chainId':
              result = '0x${chain.toRadixString(16)}';
              break;
            case 'eth_getBalance':
              result = '0x${liveBalance.toRadixString(16)}';
              break;
            case 'eth_gasPrice':
              result = '0x${livePrice.toRadixString(16)}';
              break;
            case 'eth_estimateGas':
              if (rechecking && scenario == 'lock') locked = true;
              result = '0x${gas.toRadixString(16)}';
              break;
            case 'eth_call':
              result = '0x${balance.toRadixString(16).padLeft(64, '0')}';
              break;
            case 'eth_getTransactionCount':
              nonceReads++;
              result = scenario == 'nonce' && nonceReads > 1 ? '0x8' : '0x7';
              break;
            case 'eth_sendRawTransaction':
              writes++;
              signedRaw = params.single as String;
              if (scenario == 'uncertain') throw StateError('Mock timeout');
              result =
                  '0x${bytesToHex(keccak256(hexToBytes(params.single as String)))}';
              break;
            default:
              throw StateError(
                'Unexpected mocked RPC method: ${body['method']}',
              );
          }
          return http.Response(
            jsonEncode({'jsonrpc': '2.0', 'id': body['id'], 'result': result}),
            200,
          );
        }),
      );
      final quote = await rpc.quoteWalletTransfer(
        owner: wallet.key.address.hex,
        recipient: recipient,
        contract: scenario == 'token' ? token : null,
        amount: null,
      );
      expect(writes, 0);
      expect(quote.valid, isTrue);
      rechecking = true;
      if (scenario == 'price') livePrice += BigInt.one;
      if (scenario == 'balance') liveBalance -= BigInt.one;
      if (scenario == 'gas') gas += BigInt.one;
      if (scenario == 'chain') chain += 1;
      if (scenario == 'signer') wallet.switchedOwner = recipient;
      final send = rpc.sendReviewedWalletTransfer(
        quote,
        assertCurrent: () {
          if (locked) throw StateError('Locked');
        },
      );
      if (scenario == 'native' || scenario == 'token') {
        final result = await send;
        expect(result.txHash, startsWith('0x'));
        expect(writes, 1);
        final client = Web3Client(
          'https://invalid.example',
          MockClient((_) async {
            throw StateError('Signing must not query RPC');
          }),
        );
        final isToken = scenario == 'token';
        final expected = await client.signTransaction(
          wallet.key,
          Transaction(
            from: wallet.key.address,
            to: EthereumAddress.fromHex(isToken ? token : recipient),
            nonce: 7,
            value: EtherAmount.inWei(isToken ? BigInt.zero : quote.amount),
            data:
                isToken
                    ? hexToBytes(
                      'a9059cbb${recipient.substring(2).padLeft(64, '0')}${quote.amount.toRadixString(16).padLeft(64, '0')}',
                    )
                    : null,
            maxGas: quote.gas.toInt(),
            gasPrice: EtherAmount.inWei(quote.price),
          ),
          chainId: quote.chainId,
          fetchChainIdFromNetworkId: false,
        );
        expect(signedRaw, '0x${bytesToHex(expected)}');
        await client.dispose();
      } else if (scenario == 'uncertain') {
        await expectLater(send, throwsA(isA<WalletTransferUncertain>()));
        expect(writes, 1);
      } else {
        await expectLater(send, throwsA(anything));
        expect(writes, 0);
      }
    });
  }
}
