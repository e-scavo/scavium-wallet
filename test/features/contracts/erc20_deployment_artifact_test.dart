import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scavium_wallet/features/contracts/domain/erc20_deployment_artifact.dart';
import 'package:web3dart/crypto.dart';

final _abi = [
  {
    'type': 'constructor',
    'inputs': [
      {'type': 'string'},
      {'type': 'string'},
      {'type': 'uint8'},
      {'type': 'uint256'},
    ],
  },
  for (final entry
      in <String, List<String>>{
        'owner': [],
        'transfer': ['address', 'uint256'],
        'transferFrom': ['address', 'address', 'uint256'],
        'approve': ['address', 'uint256'],
        'balanceOf': ['address'],
        'totalSupply': [],
        'decimals': [],
        'name': [],
        'symbol': [],
      }.entries)
    {
      'type': 'function',
      'name': entry.key,
      'inputs': entry.value.map((t) => {'type': t}).toList(),
    },
];

Future<Uint8List> _artifact({
  bool corruptHash = false,
  String? sourceSha,
}) async {
  final bytecode = Uint8List.fromList(List<int>.filled(100, 0x60));
  final digest = await Sha256().hash(bytecode);
  return Uint8List.fromList(
    utf8.encode(
      jsonEncode({
        'format': 'scavium_erc20_creation_v1',
        'template': Erc20DeploymentArtifact.template,
        'compiler': '0.8.30',
        'evm_version': 'paris',
        'source_sha256':
            sourceSha ?? Erc20DeploymentArtifact.pinnedSourceSha256,
        'bytecode_sha256':
            corruptHash
                ? List.filled(64, '0').join()
                : bytesToHex(digest.bytes),
        'creation_bytecode': bytesToHex(bytecode, include0x: true),
        'abi': _abi,
      }),
    ),
  );
}

int _wordAsInt(List<int> data, int index) {
  var result = 0;
  for (var i = 0; i < 32; i++) {
    result = (result << 8) | data[index + i];
  }
  return result;
}

void main() {
  test(
    'artifact checks format, source, ABI and creation bytecode checksum',
    () async {
      final parsed = await Erc20DeploymentArtifact.parse(await _artifact());
      expect(parsed.creationBytecode.length, 100);
      expect(parsed.bytecodeSha256.length, 64);
      await expectLater(
        Erc20DeploymentArtifact.parse(await _artifact(corruptHash: true)),
        throwsFormatException,
      );
      await expectLater(
        Erc20DeploymentArtifact.parse(
          await _artifact(sourceSha: List.filled(64, 'f').join()),
        ),
        throwsFormatException,
      );
    },
  );

  test(
    'constructor encodes dynamic strings with correct absolute offsets',
    () async {
      final template = await Erc20DeploymentArtifact.parse(await _artifact());
      final draft = FixedSupplyTokenDraft(
        name: 'SCAVIUM Sample',
        symbol: 'SCT',
        decimals: 18,
        wholeSupply: BigInt.from(1000000),
      );
      final payload = draft.constructorPayload(template);
      final offset = template.creationBytecode.length;
      final firstOffset = _wordAsInt(payload, offset);
      final secondOffset = _wordAsInt(payload, offset + 32);
      expect(firstOffset, 128);
      expect(secondOffset, 128 + 64);
      expect(_wordAsInt(payload, offset + 64), 18);
      expect(_wordAsInt(payload, offset + 96), 1000000);
      expect(_wordAsInt(payload, offset + firstOffset), 14);
      expect(
        utf8.decode(
          payload.sublist(
            offset + firstOffset + 32,
            offset + firstOffset + 32 + 14,
          ),
        ),
        'SCAVIUM Sample',
      );
      expect(_wordAsInt(payload, offset + secondOffset), 3);
    },
  );

  test(
    'bad supply, zero, long UTF8 names and overflows rejected before RPC',
    () {
      expect(
        () => FixedSupplyTokenDraft(
          name: 'N',
          symbol: 'S',
          decimals: 18,
          wholeSupply: BigInt.zero,
        ),
        throwsFormatException,
      );
      expect(
        () => FixedSupplyTokenDraft(
          name: 'N',
          symbol: 'S',
          decimals: 19,
          wholeSupply: BigInt.one,
        ),
        throwsFormatException,
      );
      expect(
        () => FixedSupplyTokenDraft(
          name: List.filled(18, '😃').join(),
          symbol: 'S',
          decimals: 18,
          wholeSupply: BigInt.one,
        ),
        throwsFormatException,
      );
      expect(
        () => FixedSupplyTokenDraft(
          name: 'N',
          symbol: 'S',
          decimals: 18,
          wholeSupply: BigInt.one << 250,
        ),
        throwsFormatException,
      );
    },
  );
}
