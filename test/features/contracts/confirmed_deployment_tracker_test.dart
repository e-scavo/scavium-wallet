import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:scavium_wallet/core/config/app_config.dart';
import 'package:scavium_wallet/core/constants/storage_keys.dart';
import 'package:scavium_wallet/core/services/local_storage_service.dart';
import 'package:scavium_wallet/features/blockchain/domain/erc20_contract_inspection.dart';
import 'package:scavium_wallet/features/contracts/application/confirmed_deployment_tracker.dart';
import 'package:scavium_wallet/features/contracts/domain/contract_deployment_record.dart';
import 'package:scavium_wallet/features/faucet/data/tracked_contract_repository.dart';

const _account = '0x1111111111111111111111111111111111111111';
const _contract = '0x15452ec016c4dc8c549e7fe6ff4b26324ea8b7a4';
const _other = '0x2222222222222222222222222222222222222222';

ContractDeploymentRecord _confirmed({String address = _contract}) =>
    ContractDeploymentRecord(
      id: 'deploy_1700000000000001_abcdef12',
      chainId: AppConfig.current.chainId,
      account: _account,
      name: 'Owner Sample',
      symbol: 'OWS',
      decimals: 18,
      wholeSupply: '1000',
      payloadSha256: List.filled(64, 'a').join(),
      artifactSha256: List.filled(64, 'b').join(),
      nonce: 1,
      state: 'confirmed',
      txHash: '0x${List.filled(64, 'c').join()}',
      contractAddress: address,
      createdAtUtc: DateTime.utc(2026, 12, 8),
    );

Erc20ContractInspection _observed({
  String address = _contract,
  String name = 'Owner Sample',
}) => Erc20ContractInspection(
  chainId: AppConfig.current.chainId,
  blockNumber: 9107057,
  inspectedAtUtc: DateTime.now().toUtc(),
  contractAddress: address,
  name: name,
  symbol: 'OWS',
  decimals: 18,
  declaredOwner: _account,
  codeSha256: '0x${List.filled(64, 'd').join()}',
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'confirmed CREATE is inspected, supply checked and inserted once',
    () async {
      final repo = TrackedContractRepository(LocalStorageService());
      var inspections = 0;
      var supplies = 0;
      final sync = ConfirmedDeploymentTracker(
        watchlist: repo,
        inspect: (address) async {
          inspections++;
          expect(address.toLowerCase(), _contract);
          return _observed();
        },
        totalSupply: (address) async {
          supplies++;
          return BigInt.parse('1000000000000000000000');
        },
      );
      expect(await sync.sync(_confirmed()), true);
      expect(await sync.sync(_confirmed()), false);
      expect(inspections, 1);
      expect(supplies, 1);
      final records = await repo.listFor(account: _account);
      expect(records.single.contractAddress, _contract);
      expect(records.single.trackedBy, _account);
      expect(await repo.listFor(account: _other), isEmpty);
      expect(await repo.listFor(account: _account, chainId: 1), isEmpty);
    },
  );

  test('wrong CREATE or supply cannot enter My contracts', () async {
    final repo = TrackedContractRepository(LocalStorageService());
    final tracker = ConfirmedDeploymentTracker(
      watchlist: repo,
      inspect: (address) async => _observed(),
      totalSupply: (address) async => BigInt.one,
    );
    await expectLater(tracker.sync(_confirmed()), throwsStateError);
    await expectLater(
      tracker.sync(_confirmed(address: _other)),
      throwsStateError,
    );
    expect(await repo.listFor(account: _account), isEmpty);
  });

  test('previous manual record remains unchanged', () async {
    final repo = TrackedContractRepository(LocalStorageService());
    await repo.saveInspection(
      inspection: _observed(name: 'Manual Name'),
      account: _account,
    );
    final tracker = ConfirmedDeploymentTracker(
      watchlist: repo,
      inspect: (address) async => throw StateError('RPC should not run'),
      totalSupply: (address) async => throw StateError('RPC should not run'),
    );
    expect(await tracker.sync(_confirmed()), false);
    expect((await repo.listFor(account: _account)).single.name, 'Manual Name');
  });

  test('corrupt local tracking never gets overwritten', () async {
    final storage = LocalStorageService();
    await storage.setString(StorageKeys.trackedErc20ContractsJson, 'corrupt{');
    final repo = TrackedContractRepository(storage);
    final tracker = ConfirmedDeploymentTracker(
      watchlist: repo,
      inspect: (address) async => _observed(),
      totalSupply: (address) async => BigInt.parse('1000000000000000000000'),
    );
    await expectLater(tracker.sync(_confirmed()), throwsFormatException);
    expect(
      await storage.getString(StorageKeys.trackedErc20ContractsJson),
      'corrupt{',
    );
  });
}
