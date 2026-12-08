import 'package:flutter_test/flutter_test.dart';
import 'package:scavium_wallet/core/config/app_config.dart';
import 'package:scavium_wallet/features/blockchain/domain/erc20_contract_inspection.dart';
import 'package:scavium_wallet/features/contracts/domain/contract_create_address.dart';
import 'package:scavium_wallet/features/contracts/domain/contract_deployment_acceptance.dart';
import 'package:scavium_wallet/features/contracts/domain/contract_deployment_record.dart';

const _sender = '0x1111111111111111111111111111111111111111';
const _expectedCreate = '0x15452ec016c4dc8c549e7fe6ff4b26324ea8b7a4';
const _wrongContract = '0x3333333333333333333333333333333333333333';

ContractDeploymentRecord _record({
  int nonce = 1,
  int decimals = 18,
  String wholeSupply = '1000',
}) => ContractDeploymentRecord(
  id: 'deploy_1700000000000001_abcdef12',
  chainId: AppConfig.current.chainId,
  account: _sender,
  name: 'SCAVIUM Sample',
  symbol: 'SAMPLE',
  decimals: decimals,
  wholeSupply: wholeSupply,
  payloadSha256: List.filled(64, 'a').join(),
  artifactSha256: List.filled(64, 'b').join(),
  nonce: nonce,
  state: 'submitted',
  txHash: '0x${List.filled(64, 'c').join()}',
  contractAddress: null,
  createdAtUtc: DateTime.utc(2026, 12, 8),
);

Erc20ContractInspection _observation({
  String address = _expectedCreate,
  String name = 'SCAVIUM Sample',
  String symbol = 'SAMPLE',
  int decimals = 18,
  String? owner = _sender,
  String? codeHash,
  int? chainId,
}) => Erc20ContractInspection(
  chainId: chainId ?? AppConfig.current.chainId,
  blockNumber: 12345,
  inspectedAtUtc: DateTime.utc(2026, 12, 8),
  contractAddress: address,
  name: name,
  symbol: symbol,
  decimals: decimals,
  declaredOwner: owner,
  codeSha256: codeHash ?? '0x${List.filled(64, 'd').join()}',
);

void main() {
  test(
    'CREATE address matches independently calculated Keccak/RLP vectors',
    () {
      const zero = '0x0000000000000000000000000000000000000000';
      final known = <int, String>{
        0: '0xbd770416a3345f91e4b34576cb804a576fa48eb1',
        1: '0x5a443704dd4b594b382c22a083e2bd3090a6fef3',
        127: '0x5a1bfc20f2037f3e54d367a70957a5327130cea5',
        128: '0xc1784bd8a0ffebd60d0bc7099dcd811b57f30bc4',
        255: '0x2e021f429ff10bfc9373f73720a14bee2cfd5fdd',
        256: '0x1183a5a83c1fa113618603abc4509077ec672699',
      };
      for (final entry in known.entries) {
        expect(
          ContractCreateAddress.fromSenderAndNonce(
            zero,
            entry.key,
          ).toLowerCase(),
          entry.value,
        );
      }
      expect(
        ContractCreateAddress.fromSenderAndNonce(_sender, 1).toLowerCase(),
        _expectedCreate,
      );
      expect(
        () => ContractCreateAddress.fromSenderAndNonce(_sender, -1),
        throwsFormatException,
      );
      expect(
        () => ContractCreateAddress.fromSenderAndNonce('invalid', 1),
        throwsFormatException,
      );
    },
  );

  test('accepts a CREATE receipt only with matching metadata and supply', () {
    final accepted = ContractDeploymentAcceptance.matches(
      record: _record(),
      receiptContractAddress: _expectedCreate,
      inspection: _observation(),
      observedTotalSupply: BigInt.parse('1000000000000000000000'),
    );
    expect(accepted, isTrue);
  });

  test('rejects forged receipt address, wrong nonce and wrong chain', () {
    bool matches({
      ContractDeploymentRecord? record,
      String address = _expectedCreate,
      Erc20ContractInspection? inspection,
    }) => ContractDeploymentAcceptance.matches(
      record: record ?? _record(),
      receiptContractAddress: address,
      inspection: inspection ?? _observation(),
      observedTotalSupply: BigInt.parse('1000000000000000000000'),
    );
    expect(matches(address: _wrongContract), isFalse);
    expect(matches(record: _record(nonce: 2)), isFalse);
    expect(matches(inspection: _observation(chainId: 1)), isFalse);
    expect(matches(inspection: _observation(address: _wrongContract)), isFalse);
  });

  test('rejects supply, metadata, owner and bytecode changes', () {
    bool matches({Erc20ContractInspection? inspection, BigInt? supply}) =>
        ContractDeploymentAcceptance.matches(
          record: _record(),
          receiptContractAddress: _expectedCreate,
          inspection: inspection ?? _observation(),
          observedTotalSupply: supply ?? BigInt.parse('1000000000000000000000'),
        );
    expect(matches(supply: BigInt.from(1000)), isFalse);
    expect(matches(inspection: _observation(name: 'Different')), isFalse);
    expect(matches(inspection: _observation(symbol: 'OTHER')), isFalse);
    expect(matches(inspection: _observation(decimals: 6)), isFalse);
    expect(matches(inspection: _observation(owner: null)), isFalse);
    expect(matches(inspection: _observation(owner: _wrongContract)), isFalse);
    expect(matches(inspection: _observation(codeHash: 'invalid')), isFalse);
  });
}
