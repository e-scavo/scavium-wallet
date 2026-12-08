import 'dart:typed_data';

import 'package:scavium_wallet/features/assets/domain/token_info.dart';
import 'package:web3dart/crypto.dart';
import 'package:web3dart/web3dart.dart';

/// Standard EVM CREATE address: last 20 bytes of Keccak256(RLP([sender, nonce])).
/// This is NOT CREATE2 and does not ask any RPC for a guessed address.
class ContractCreateAddress {
  const ContractCreateAddress._();

  static String fromSenderAndNonce(String sender, int nonce) {
    if (nonce < 0) {
      throw const FormatException('CREATE nonce must be non-negative');
    }
    final address = hexToBytes(TokenInfo.normalizeContractAddress(sender));
    if (address.length != 20) {
      throw const FormatException('CREATE sender must be 20 bytes');
    }
    // RLP string: 20-byte sender => 0x94 + sender bytes.
    final encodedNonce = _encodeNonce(nonce);
    final content = <int>[0x94, ...address, ...encodedNonce];
    // A Dart int nonce is <= 64-bit on native platforms, so the RLP list
    // is always short (well below 56 bytes).
    if (content.length > 55) {
      throw const FormatException('CREATE nonce exceeds supported RLP size');
    }
    final hash = keccak256(
      Uint8List.fromList([0xc0 + content.length, ...content]),
    );
    return EthereumAddress.fromHex(
      '0x${bytesToHex(hash.sublist(hash.length - 20))}',
    ).hexEip55;
  }

  static List<int> _encodeNonce(int nonce) {
    // Ethereum RLP encodes nonce 0 as the empty byte string (0x80).
    if (nonce == 0) return const [0x80];
    final bytes = <int>[];
    var current = nonce;
    while (current > 0) {
      bytes.insert(0, current & 0xff);
      current = current >> 8;
    }
    // Canonical single-byte values 1..127 have no RLP string prefix.
    if (bytes.length == 1 && bytes.single < 0x80) return bytes;
    return [0x80 + bytes.length, ...bytes];
  }
}
