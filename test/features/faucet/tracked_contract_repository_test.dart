import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:scavium_wallet/core/config/app_config.dart';
import 'package:scavium_wallet/core/constants/storage_keys.dart';
import 'package:scavium_wallet/core/services/local_storage_service.dart';
import 'package:scavium_wallet/features/blockchain/domain/erc20_contract_inspection.dart';
import 'package:scavium_wallet/features/faucet/data/tracked_contract_repository.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_models.dart';
import 'package:scavium_wallet/features/faucet/domain/tracked_erc20_contract.dart';

const _account = '0x52908400098527886E0F7030069857D2E4169EE7';
const _otherAccount = '0x2222222222222222222222222222222222222222';
const _contract = '0x1111111111111111111111111111111111111111';
const _codeHash =
    '0xaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';

Erc20ContractInspection _observed({
  int? chainId,
  String address = _contract,
  String name = 'Owner Token',
  String? hash = _codeHash,
  DateTime? inspectedAt,
}) => Erc20ContractInspection(
  chainId: chainId ?? AppConfig.current.chainId,
  blockNumber: 12345,
  inspectedAtUtc: inspectedAt ?? DateTime.now().toUtc(),
  contractAddress: address,
  name: name,
  symbol: 'OWT',
  decimals: 18,
  declaredOwner: null,
  codeSha256: hash,
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'saved inspection is scoped to the selected account and chain',
    () async {
      final storage = LocalStorageService();
      final repository = TrackedContractRepository(storage);
      final first = await repository.saveInspection(
        inspection: _observed(),
        account: _account,
      );
      expect(first.trackedBy, _account.toLowerCase());
      expect(first.codeSha256, _codeHash);
      expect(
        (await repository.listFor(account: _account)).single.symbol,
        'OWT',
      );
      expect(await repository.listFor(account: _otherAccount), isEmpty);
      expect(await repository.listFor(account: _account, chainId: 1), isEmpty);

      // Passing a different chain must not remove the default-chain record.
      await repository.remove(
        account: _account,
        contractAddress: _contract,
        chainId: 1,
      );
      expect((await repository.listFor(account: _account)).length, 1);

      await repository.saveInspection(
        inspection: _observed(),
        account: _otherAccount,
      );
      await repository.remove(account: _account, contractAddress: _contract);
      expect(await repository.listFor(account: _account), isEmpty);
      expect((await repository.listFor(account: _otherAccount)).length, 1);
    },
  );

  test(
    'reinspection replaces only matching scoped record, not another account',
    () async {
      final repository = TrackedContractRepository(LocalStorageService());
      await repository.saveInspection(
        inspection: _observed(),
        account: _account,
      );
      await repository.saveInspection(
        inspection: _observed(),
        account: _otherAccount,
      );
      await repository.saveInspection(
        inspection: _observed(name: 'Renamed'),
        account: _account,
      );
      expect(
        (await repository.listFor(account: _account)).single.name,
        'Renamed',
      );
      expect(
        (await repository.listFor(account: _otherAccount)).single.name,
        'Owner Token',
      );
    },
  );

  test(
    'concurrent saves cannot silently overwrite a different contract',
    () async {
      final repo = TrackedContractRepository(LocalStorageService());
      await Future.wait([
        repo.saveInspection(inspection: _observed(), account: _account),
        repo.saveInspection(
          inspection: _observed(address: _otherAccount),
          account: _account,
        ),
      ]);
      final records = await repo.listFor(account: _account);
      expect(records.length, 2);
      expect(records.map((record) => record.contractAddress).toSet().length, 2);
    },
  );

  test(
    'wrong network, future time, stale time never changes saved watchlist',
    () async {
      final storage = LocalStorageService();
      final repository = TrackedContractRepository(storage);
      final now = DateTime.utc(2026, 12, 8, 15);
      await expectLater(
        repository.saveInspection(
          inspection: _observed(inspectedAt: now),
          account: _account,
          chainId: 1,
          nowUtc: now,
        ),
        throwsFormatException,
      );
      for (final inspection in [
        _observed(chainId: 1, inspectedAt: now),
        _observed(inspectedAt: now.add(const Duration(seconds: 1))),
        _observed(inspectedAt: now.subtract(const Duration(minutes: 6))),
      ]) {
        await expectLater(
          repository.saveInspection(
            inspection: inspection,
            account: _account,
            nowUtc: now,
          ),
          throwsFormatException,
        );
      }
      expect(
        await storage.getString(StorageKeys.trackedErc20ContractsJson),
        isNull,
      );
    },
  );

  test(
    'corrupt or unsupported storage version is not silently overwritten',
    () async {
      final storage = LocalStorageService();
      final repo = TrackedContractRepository(storage);
      final unsupported = jsonEncode({'version': 2, 'items': []});
      await storage.setString(
        StorageKeys.trackedErc20ContractsJson,
        unsupported,
      );
      await expectLater(repo.listFor(account: _account), throwsFormatException);
      await expectLater(
        repo.saveInspection(inspection: _observed(), account: _account),
        throwsFormatException,
      );
      expect(
        await storage.getString(StorageKeys.trackedErc20ContractsJson),
        unsupported,
      );
    },
  );

  test(
    'public catalog matching requires real ERC-20 address, decimals and symbol',
    () {
      final tracked = TrackedErc20Contract.fromInspection(
        inspection: _observed(),
        account: _account,
        expectedChainId: AppConfig.current.chainId,
        nowUtc: DateTime.now().toUtc(),
      );
      const matching = FaucetToken(
        id: 'my_token',
        symbol: 'OWT',
        name: 'Owner Token',
        type: 'erc20',
        address: _contract,
        decimals: 18,
        amountWei: '100',
      );
      const wrongDecimals = FaucetToken(
        id: 'other',
        symbol: 'OWT',
        name: 'Owner Token',
        type: 'erc20',
        address: _contract,
        decimals: 9,
        amountWei: '100',
      );
      expect(tracked.matchingActiveCatalogToken([wrongDecimals]), isNull);
      expect(tracked.matchingActiveCatalogToken([matching])?.id, 'my_token');
      expect(tracked.metadataMatches(_observed(name: 'Spoofed')), isFalse);
      expect(
        tracked.metadataMatches(
          _observed(
            hash:
                '0xbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb',
          ),
        ),
        isFalse,
      );
    },
  );
}
