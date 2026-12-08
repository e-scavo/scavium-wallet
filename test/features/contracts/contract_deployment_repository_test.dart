import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:scavium_wallet/core/config/app_config.dart';
import 'package:scavium_wallet/core/constants/storage_keys.dart';
import 'package:scavium_wallet/core/services/local_storage_service.dart';
import 'package:scavium_wallet/features/contracts/data/contract_deployment_repository.dart';
import 'package:scavium_wallet/features/contracts/domain/contract_deployment_record.dart';

const _account = '0x1111111111111111111111111111111111111111';
const _other = '0x2222222222222222222222222222222222222222';
const _tx =
    '0xaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
const _contract = '0x3333333333333333333333333333333333333333';

ContractDeploymentRecord _prepared({String account = _account, int id = 1}) =>
    ContractDeploymentRecord(
      id: 'deploy_${1700000000000000 + id}_abcdef12',
      chainId: AppConfig.current.chainId,
      account: account,
      name: 'Token',
      symbol: 'TKN',
      decimals: 18,
      wholeSupply: '1000',
      payloadSha256: List.filled(64, 'a').join(),
      artifactSha256: List.filled(64, 'b').join(),
      nonce: id,
      state: 'prepared',
      txHash: null,
      contractAddress: null,
      createdAtUtc: DateTime.utc(2026, 12, 8),
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'reserves journal before network and blocks unresolved duplicate account',
    () async {
      final repo = ContractDeploymentRepository(LocalStorageService());
      await repo.prepare(_prepared());
      await expectLater(repo.prepare(_prepared(id: 2)), throwsStateError);
      await repo.prepare(_prepared(account: _other, id: 2));
      expect((await repo.listFor(_account)).single.state, 'prepared');
      expect((await repo.listFor(_other)).single.state, 'prepared');
    },
  );

  test(
    'state transitions enforce receipt confirmation and preserve scope',
    () async {
      final repo = ContractDeploymentRepository(LocalStorageService());
      final record = _prepared();
      await repo.prepare(record);
      await repo.transition(id: record.id, state: 'submitted', txHash: _tx);
      await expectLater(
        repo.transition(id: record.id, state: 'prepared'),
        throwsStateError,
      );
      await repo.transition(
        id: record.id,
        state: 'confirmed',
        contractAddress: _contract,
      );
      final confirmed = (await repo.listFor(_account)).single;
      expect(confirmed.isConfirmed, isTrue);
      expect(confirmed.txHash, _tx);
      await repo.prepare(_prepared(id: 2));
      expect((await repo.listFor(_account)).length, 2);
    },
  );

  test('definitely not sent state does not strand next deployment', () async {
    final repo = ContractDeploymentRepository(LocalStorageService());
    final record = _prepared();
    await repo.prepare(record);
    await repo.transition(id: record.id, state: 'not_sent');
    expect((await repo.listFor(_account)).single.unresolved, isFalse);
    await repo.prepare(_prepared(id: 5));
    expect((await repo.listFor(_account)).length, 2);
  });

  test('corrupt journal fails closed and never overwrites', () async {
    final storage = LocalStorageService();
    final repo = ContractDeploymentRepository(storage);
    final unsupported = jsonEncode({'version': 42, 'items': []});
    await storage.setString(
      StorageKeys.contractDeploymentJournalJson,
      unsupported,
    );
    await expectLater(repo.listFor(_account), throwsFormatException);
    await expectLater(repo.prepare(_prepared()), throwsFormatException);
    expect(
      await storage.getString(StorageKeys.contractDeploymentJournalJson),
      unsupported,
    );
  });

  test(
    'concurrent operations serialize; unknown state is not silently cleared',
    () async {
      final repo = ContractDeploymentRepository(LocalStorageService());
      await Future.wait(
        [
          repo.prepare(_prepared()),
          repo.prepare(_prepared(id: 2)),
        ].map((f) => f.then((_) => true, onError: (Object _) => false)),
      ).then((r) {
        expect(r.where((success) => success).length, 1);
      });
      final record = (await repo.listFor(_account)).single;
      await repo.transition(id: record.id, state: 'unknown');
      await expectLater(repo.prepare(_prepared(id: 3)), throwsStateError);
      expect((await repo.listFor(_account)).single.state, 'unknown');
    },
  );
  test(
    'reads historical v1 and upgrades only when safely writing v2',
    () async {
      final storage = LocalStorageService();
      final legacy = jsonEncode({
        'version': 1,
        'items': [_prepared().toJson()],
      });
      await storage.setString(
        StorageKeys.contractDeploymentJournalJson,
        legacy,
      );
      final repo = ContractDeploymentRepository(storage);
      expect((await repo.listFor(_account)).single.state, 'prepared');
      expect(
        await storage.getString(StorageKeys.contractDeploymentJournalJson),
        legacy,
      );
      await repo.transition(id: _prepared().id, state: 'not_sent');
      final newData =
          jsonDecode(
                (await storage.getString(
                  StorageKeys.contractDeploymentJournalJson,
                ))!,
              )
              as Map<String, dynamic>;
      expect(newData['version'], 2);
      expect((await repo.listFor(_account)).single.state, 'not_sent');
    },
  );

  test(
    'signed hash survives timeout and cannot be replaced or cleared',
    () async {
      final repo = ContractDeploymentRepository(LocalStorageService());
      final record = _prepared();
      await repo.prepare(record);
      await repo.transition(id: record.id, state: 'signed', txHash: _tx);
      expect((await repo.listFor(_account)).single.txHash, _tx);
      await expectLater(repo.prepare(_prepared(id: 3)), throwsStateError);
      await repo.transition(id: record.id, state: 'unknown');
      expect((await repo.listFor(_account)).single.txHash, _tx);
      await expectLater(
        repo.transition(
          id: record.id,
          state: 'submitted',
          txHash: '0x${List.filled(64, 'b').join()}',
        ),
        throwsStateError,
      );
      await repo.transition(id: record.id, state: 'submitted', txHash: _tx);
      expect((await repo.listFor(_account)).single.state, 'submitted');
    },
  );

  test('review remains unresolved; signed needs hash', () async {
    final repo = ContractDeploymentRepository(LocalStorageService());
    final record = _prepared();
    await repo.prepare(record);
    await expectLater(
      repo.transition(id: record.id, state: 'signed'),
      throwsStateError,
    );
    await repo.transition(id: record.id, state: 'signed', txHash: _tx);
    await repo.transition(id: record.id, state: 'review');
    await expectLater(repo.prepare(_prepared(id: 3)), throwsStateError);
    expect((await repo.listFor(_account)).single.unresolved, isTrue);
  });
}
