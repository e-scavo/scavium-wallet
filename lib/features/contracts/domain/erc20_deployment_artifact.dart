import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:web3dart/crypto.dart';

/// The Wallet recognizes the included fixed-supply template only. The JSON is
/// supplied by the user; its self-reported hashes cannot prove compiler origin.
class Erc20DeploymentArtifact {
  static const template = 'ScaviumFixedSupplyERC20';
  static const pinnedSourceSha256 =
      '42be80ad3ac25ac4dfc8666dcb2b942ebae7ed0fb9514e5fb58ee4da44e4449d';
  static const maxBytes = 150000;

  final Uint8List creationBytecode;
  final String bytecodeSha256;

  const Erc20DeploymentArtifact({
    required this.creationBytecode,
    required this.bytecodeSha256,
  });

  static Future<Erc20DeploymentArtifact> parse(Uint8List contents) async {
    if (contents.isEmpty || contents.length > maxBytes) {
      throw const FormatException('Artifact is empty or too large');
    }
    final decoded = jsonDecode(utf8.decode(contents));
    if (decoded is! Map<String, dynamic> ||
        decoded['format'] != 'scavium_erc20_creation_v1' ||
        decoded['template'] != template ||
        decoded['compiler'] != '0.8.30' ||
        decoded['evm_version'] != 'paris' ||
        decoded['source_sha256'] != pinnedSourceSha256) {
      throw const FormatException('Unsupported ERC-20 template artifact');
    }
    final bytecode = decoded['creation_bytecode'];
    final expectedSha = decoded['bytecode_sha256'];
    if (bytecode is! String ||
        !RegExp(r'^0x(?:[a-fA-F0-9]{2}){50,50000}$').hasMatch(bytecode) ||
        expectedSha is! String ||
        !RegExp(r'^[a-f0-9]{64}$').hasMatch(expectedSha)) {
      throw const FormatException('Malformed creation bytecode or checksum');
    }
    final bytes = Uint8List.fromList(hexToBytes(bytecode));
    final actualHash = await Sha256().hash(bytes);
    if (bytesToHex(actualHash.bytes) != expectedSha) {
      throw const FormatException(
        'Artifact creation bytecode checksum differs',
      );
    }
    // Recognize the constructor and essential public API. This is a format
    // check, NOT a proof that the supplied bytecode came from this ABI/source.
    final abi = decoded['abi'];
    if (abi is! List) {
      throw const FormatException('Missing contract ABI');
    }
    bool matches(String kind, String? name, List<String> inputs) {
      return abi.any((entry) {
        if (entry is! Map ||
            entry['type'] != kind ||
            (name != null && entry['name'] != name)) {
          return false;
        }
        final args = entry['inputs'];
        if (args is! List || args.length != inputs.length) return false;
        for (var i = 0; i < inputs.length; i++) {
          if (args[i] is! Map || args[i]['type'] != inputs[i]) return false;
        }
        return true;
      });
    }

    if (!matches('constructor', null, [
          'string',
          'string',
          'uint8',
          'uint256',
        ]) ||
        !matches('function', 'owner', []) ||
        !matches('function', 'transfer', ['address', 'uint256']) ||
        !matches('function', 'transferFrom', [
          'address',
          'address',
          'uint256',
        ]) ||
        !matches('function', 'approve', ['address', 'uint256']) ||
        !matches('function', 'balanceOf', ['address']) ||
        !matches('function', 'totalSupply', []) ||
        !matches('function', 'decimals', []) ||
        !matches('function', 'name', []) ||
        !matches('function', 'symbol', [])) {
      throw const FormatException(
        'ABI does not match the fixed-supply template',
      );
    }
    return Erc20DeploymentArtifact(
      creationBytecode: bytes,
      bytecodeSha256: expectedSha,
    );
  }
}

/// Encodes the four constructor arguments using Ethereum ABI (head + tails).
/// Explicit ABI encoding avoids including untrusted third-party code at runtime.
class FixedSupplyTokenDraft {
  final String name;
  final String symbol;
  final int decimals;
  final BigInt wholeSupply;

  FixedSupplyTokenDraft({
    required String name,
    required String symbol,
    required this.decimals,
    required this.wholeSupply,
  }) : name = name.trim(),
       symbol = symbol.trim() {
    validate();
  }

  void validate() {
    final n = utf8.encode(name);
    final s = utf8.encode(symbol);
    if (n.isEmpty ||
        n.length > 64 ||
        s.isEmpty ||
        s.length > 16 ||
        decimals < 0 ||
        decimals > 18 ||
        wholeSupply <= BigInt.zero) {
      throw const FormatException(
        'Invalid token name, symbol, decimals or supply',
      );
    }
    if (wholeSupply * BigInt.from(10).pow(decimals) >= (BigInt.one << 256)) {
      throw const FormatException('Supply exceeds uint256');
    }
  }

  Uint8List constructorPayload(Erc20DeploymentArtifact artifact) {
    validate();
    final nameTail = _encodeText(name);
    final symbolTail = _encodeText(symbol);
    const headSize = 32 * 4;
    final args = <int>[
      ..._word(BigInt.from(headSize)),
      ..._word(BigInt.from(headSize + nameTail.length)),
      ..._word(BigInt.from(decimals)),
      ..._word(wholeSupply),
      ...nameTail,
      ...symbolTail,
    ];
    return Uint8List.fromList([...artifact.creationBytecode, ...args]);
  }

  static List<int> _word(BigInt number) {
    if (number < BigInt.zero || number >= (BigInt.one << 256)) {
      throw const FormatException('ABI value exceeds uint256');
    }
    final result = List<int>.filled(32, 0);
    var current = number;
    for (var i = 31; i >= 0; i--) {
      result[i] = (current & BigInt.from(255)).toInt();
      current = current >> 8;
    }
    return result;
  }

  static List<int> _encodeText(String value) {
    final bytes = utf8.encode(value);
    final padded = ((bytes.length + 31) ~/ 32) * 32;
    return <int>[
      ..._word(BigInt.from(bytes.length)),
      ...bytes,
      ...List<int>.filled(padded - bytes.length, 0),
    ];
  }
}
