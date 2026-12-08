import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scavium_wallet/core/config/app_config.dart';
import 'package:scavium_wallet/features/contracts/domain/contract_deployment_intent.dart';
import 'package:scavium_wallet/features/contracts/domain/contract_deployment_record.dart';
import 'package:web3dart/crypto.dart';

const account = '0x1111111111111111111111111111111111111111';
const txHash =
    '0xaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';

void main() {
  test(
    'matches only the actual CREATE hash, sender, nonce and payload',
    () async {
      final payload = Uint8List.fromList(List.generate(120, (i) => i % 256));
      final digest = await Sha256().hash(payload);
      final record = ContractDeploymentRecord(
        id: 'deploy_1700000000000001_abcdef12',
        chainId: AppConfig.current.chainId,
        account: account,
        name: 'Token',
        symbol: 'TKN',
        decimals: 18,
        wholeSupply: '1000',
        payloadSha256: bytesToHex(digest.bytes),
        artifactSha256: List.filled(64, 'b').join(),
        nonce: 12,
        state: 'submitted',
        txHash: txHash,
        contractAddress: null,
        createdAtUtc: DateTime.utc(2026, 12, 8),
      );
      Future<bool> matches({
        String hash = txHash,
        String sender = account,
        bool create = true,
        int nonce = 12,
        BigInt? value,
        Uint8List? bytes,
      }) => ContractDeploymentIntent.matches(
        record: record,
        txHash: hash,
        from: sender,
        createsContract: create,
        nonce: nonce,
        valueWei: value ?? BigInt.zero,
        creationPayload: bytes ?? payload,
      );

      expect(await matches(), isTrue);
      expect(await matches(hash: '0x${List.filled(64, 'c').join()}'), isFalse);
      expect(
        await matches(sender: '0x2222222222222222222222222222222222222222'),
        isFalse,
      );
      expect(await matches(create: false), isFalse);
      expect(await matches(nonce: 13), isFalse);
      expect(await matches(value: BigInt.one), isFalse);
      expect(
        await matches(bytes: Uint8List.fromList(List.filled(120, 0))),
        isFalse,
      );
    },
  );
}
