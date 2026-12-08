import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:web3dart/crypto.dart';

import 'package:scavium_wallet/features/contracts/domain/contract_deployment_record.dart';

/// Validates the actual on-chain CREATE transaction against the persisted
/// pre-broadcast intent. A matching receipt alone is not sufficient proof.
/// No private material or signed transaction is persisted by this check.
class ContractDeploymentIntent {
  static Future<bool> matches({
    required ContractDeploymentRecord record,
    required String txHash,
    required String from,
    required bool createsContract,
    required int nonce,
    required BigInt valueWei,
    required Uint8List creationPayload,
  }) async {
    if (record.txHash == null ||
        txHash.toLowerCase() != record.txHash!.toLowerCase() ||
        from.toLowerCase() != record.account.toLowerCase() ||
        !createsContract ||
        nonce != record.nonce ||
        valueWei != BigInt.zero) {
      return false;
    }
    final payloadHash = await Sha256().hash(creationPayload);
    return bytesToHex(payloadHash.bytes) == record.payloadSha256;
  }
}
