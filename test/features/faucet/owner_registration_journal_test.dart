import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:scavium_wallet/core/config/app_config.dart';
import 'package:scavium_wallet/core/constants/storage_keys.dart';
import 'package:scavium_wallet/core/services/local_storage_service.dart';
import 'package:scavium_wallet/features/blockchain/domain/erc20_contract_inspection.dart';
import 'package:scavium_wallet/features/faucet/application/owner_registration_recorder.dart';
import 'package:scavium_wallet/features/faucet/data/owner_registration_journal.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_models.dart';
import 'package:scavium_wallet/features/faucet/domain/owner_registration_record.dart';

const _account = '0x1111111111111111111111111111111111111111';
const _other = '0x2222222222222222222222222222222222222222';
const _contract = '0x3333333333333333333333333333333333333333';

FaucetOwnerTokenRegistrationRequest _request({String owner = _account}) =>
    FaucetOwnerTokenRegistrationRequest(
      ownerAddress: owner,
      tokenId: 'sctest1',
      symbol: 'SCTEST1',
      name: 'SCAVIUM Test Token 1',
      contractAddress: _contract,
      decimals: 18,
      claimAmountWei: '1000000000000000000',
      dailyBudgetWei: '10000000000000000000',
    );

Erc20ContractInspection _inspection() => Erc20ContractInspection(
  chainId: AppConfig.current.chainId,
  blockNumber: 9107177,
  inspectedAtUtc: DateTime.now().toUtc(),
  contractAddress: _contract,
  name: 'SCAVIUM Test Token 1',
  symbol: 'SCTEST1',
  decimals: 18,
  declaredOwner: _account,
  codeSha256: '0x${List.filled(64, 'a').join()}',
);

const _receipt = FaucetOwnerTokenRegistration(
  id: 'tokreg_test123',
  tokenId: 'sctest1',
  status: 'pending',
  reason: '',
);

class _FailingStorage extends LocalStorageService {
  String? value;
  bool failWrites = false;
  int writeCount = 0;
  int? failAfter;

  @override
  Future<String?> getString(String key) async => value;

  @override
  Future<void> setString(String key, String data) async {
    writeCount++;
    if (failWrites || (failAfter != null && writeCount > failAfter!)) {
      throw StateError('Storage unavailable');
    }
    value = data;
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'local pending receipt survives repo recreation and scopes account/chain',
    () async {
      final repo = OwnerRegistrationJournal(LocalStorageService());
      final attempt = OwnerRegistrationRecord.start(
        _request(),
        chainId: AppConfig.current.chainId,
      );
      await repo.start(attempt);
      expect((await repo.listFor(account: _account)).single.hasResponse, false);
      await repo.acknowledge(attemptId: attempt.attemptId, response: _receipt);
      final reloaded = OwnerRegistrationJournal(LocalStorageService());
      final record = (await reloaded.listFor(account: _account)).single;
      expect(record.requestId, 'tokreg_test123');
      expect(record.serverStatus, 'pending');
      expect(record.hasResponse, true);
      expect(await reloaded.listFor(account: _other), isEmpty);
      expect(await reloaded.listFor(account: _account, chainId: 1), isEmpty);
    },
  );

  test(
    'corrupt journal fails closed and never overwrites existing data',
    () async {
      final storage = LocalStorageService();
      const corrupt = '{invalid';
      await storage.setString(
        StorageKeys.ownerRegistrationJournalJson,
        corrupt,
      );
      final repo = OwnerRegistrationJournal(storage);
      await expectLater(repo.listFor(account: _account), throwsFormatException);
      await expectLater(
        repo.start(
          OwnerRegistrationRecord.start(
            _request(),
            chainId: AppConfig.current.chainId,
          ),
        ),
        throwsFormatException,
      );
      expect(
        await storage.getString(StorageKeys.ownerRegistrationJournalJson),
        corrupt,
      );
    },
  );

  test(
    'acknowledgement never changes token ID or replaces a receipt',
    () async {
      final repo = OwnerRegistrationJournal(LocalStorageService());
      final attempt = OwnerRegistrationRecord.start(
        _request(),
        chainId: AppConfig.current.chainId,
      );
      await repo.start(attempt);
      await expectLater(
        repo.acknowledge(
          attemptId: attempt.attemptId,
          response: const FaucetOwnerTokenRegistration(
            id: 'tokreg_wrong',
            tokenId: 'another',
            status: 'approved',
            reason: '',
          ),
        ),
        throwsFormatException,
      );
      expect((await repo.listFor(account: _account)).single.hasResponse, false);
      await repo.acknowledge(attemptId: attempt.attemptId, response: _receipt);
      await expectLater(
        repo.acknowledge(attemptId: attempt.attemptId, response: _receipt),
        throwsFormatException,
      );
      expect(
        (await repo.listFor(account: _account)).single.serverStatus,
        'pending',
      );
    },
  );

  test('parallel attempts never overwrite one another', () async {
    final repo = OwnerRegistrationJournal(LocalStorageService());
    await Future.wait([
      repo.start(
        OwnerRegistrationRecord.start(
          _request(),
          chainId: AppConfig.current.chainId,
        ),
      ),
      repo.start(
        OwnerRegistrationRecord.start(
          _request(owner: _other),
          chainId: AppConfig.current.chainId,
        ),
      ),
    ]);
    expect((await repo.listFor(account: _account)).length, 1);
    expect((await repo.listFor(account: _other)).length, 1);
  });

  test('read-only record contains no challenge, signature or private key', () {
    final encoded = jsonEncode(
      OwnerRegistrationRecord.start(
        _request(),
        chainId: AppConfig.current.chainId,
      ).toJson(),
    );
    expect(encoded, isNot(contains('wallet_signature')));
    expect(encoded, isNot(contains('private_key')));
    expect(encoded, isNot(contains('challenge_id')));
  });

  test('unwritable journal blocks proof and HTTP submission', () async {
    final storage = _FailingStorage()..failWrites = true;
    var sends = 0;
    final recorder = OwnerRegistrationRecorder(
      journal: OwnerRegistrationJournal(storage),
      send: (_, _) async {
        sends++;
        return _receipt;
      },
    );
    await expectLater(
      recorder.registerInspectedToken(_request(), _inspection()),
      throwsStateError,
    );
    expect(sends, 0);
  });

  test(
    'ambiguous HTTP failure preserves unresolved attempt without retry',
    () async {
      final storage = _FailingStorage();
      var sends = 0;
      final recorder = OwnerRegistrationRecorder(
        journal: OwnerRegistrationJournal(storage),
        send: (_, _) async {
          sends++;
          throw StateError('Timeout after commit possible');
        },
      );
      await expectLater(
        recorder.registerInspectedToken(_request(), _inspection()),
        throwsStateError,
      );
      final records = await recorder.journal.listFor(account: _account);
      expect(records.single.hasResponse, false);
      expect(sends, 1);
    },
  );

  test(
    'successful HTTP response is recorded as snapshot, not publication',
    () async {
      final journal = OwnerRegistrationJournal(LocalStorageService());
      var sends = 0;
      final recorder = OwnerRegistrationRecorder(
        journal: journal,
        send: (_, _) async {
          sends++;
          return _receipt;
        },
      );
      final result = await recorder.registerInspectedToken(
        _request(),
        _inspection(),
      );
      expect(result.status, 'pending');
      expect(
        (await journal.listFor(account: _account)).single.serverStatus,
        'pending',
      );
      expect(sends, 1);
    },
  );

  test(
    'backend replied but journal acknowledgement failed: no replay',
    () async {
      final storage = _FailingStorage()..failAfter = 1;
      var sends = 0;
      final recorder = OwnerRegistrationRecorder(
        journal: OwnerRegistrationJournal(storage),
        send: (_, _) async {
          sends++;
          return _receipt;
        },
      );
      try {
        await recorder.registerInspectedToken(_request(), _inspection());
        fail('Expected local receipt persistence failure');
      } on OwnerRegistrationReceiptWriteFailure catch (error) {
        expect(error.response.id, 'tokreg_test123');
      }
      expect(sends, 1);
      expect(
        (await recorder.journal.listFor(account: _account)).single.hasResponse,
        false,
      );
    },
  );

  test(
    'stale or different-chain inspection never signs or stores an intent',
    () async {
      final storage = _FailingStorage();
      var sends = 0;
      final recorder = OwnerRegistrationRecorder(
        journal: OwnerRegistrationJournal(storage),
        send: (_, _) async {
          sends++;
          return _receipt;
        },
      );
      final stale = Erc20ContractInspection(
        chainId: 1,
        blockNumber: 1,
        inspectedAtUtc: DateTime.now().toUtc(),
        contractAddress: _contract,
        name: 'SCAVIUM Test Token 1',
        symbol: 'SCTEST1',
        decimals: 18,
        declaredOwner: _account,
      );
      await expectLater(
        recorder.registerInspectedToken(_request(), stale),
        throwsFormatException,
      );
      expect(sends, 0);
      expect(storage.value, isNull);
    },
  );

  test(
    'unsupported version and wrong field types reject without rewriting',
    () async {
      final storage = LocalStorageService();
      for (final body in [
        '{"version":2,"items":[]}',
        '{"version":1,"items":[{"attempt_id":4}]}',
        '{"version":1,"items":"not-an-array"}',
      ]) {
        await storage.setString(StorageKeys.ownerRegistrationJournalJson, body);
        await expectLater(
          OwnerRegistrationJournal(storage).listFor(account: _account),
          throwsFormatException,
        );
        expect(
          await storage.getString(StorageKeys.ownerRegistrationJournalJson),
          body,
        );
      }
    },
  );
}
