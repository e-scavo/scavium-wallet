import 'package:flutter_test/flutter_test.dart';
import 'package:scavium_wallet/core/services/local_storage_service.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_funding_recovery_journal.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_campaign_funding.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_errors.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_funding_recovery.dart';
import 'package:web3dart/crypto.dart';
import 'package:web3dart/web3dart.dart';

const owner = '0x1111111111111111111111111111111111111111';
const receiver = '0x2222222222222222222222222222222222222222';
const contract = '0x3333333333333333333333333333333333333333';
const chain = 1987374788;
const token = 'sctest1';
const campaign = 'sctest1-pilot-1';
final hash = '0x${'a' * 64}';
final blockHash = '0x${'b' * 64}';
final amount = BigInt.parse('2000000000000000000');
String word(String value) => value.replaceFirst('0x', '').padLeft(64, '0');

FaucetFundingDepositRequest request({
  String asset = 'erc20',
  String campaignId = campaign,
  String ownerAddress = owner,
  String? txHash,
}) => FaucetFundingDepositRequest(
  ownerAddress: ownerAddress,
  campaignId: campaignId,
  asset: asset,
  txHash: txHash ?? hash,
);
TransactionInformation transaction({
  String asset = 'erc20',
  String from = owner,
  String? to,
  String? input,
}) => TransactionInformation.fromMap({
  'blockHash': blockHash,
  'blockNumber': '0x10',
  'from': from,
  'gas': '0x186a0',
  'gasPrice': '0x3e8',
  'hash': hash,
  'nonce': '0x1',
  'input':
      input ??
      (asset == 'erc20'
          ? '0xa9059cbb${word(receiver)}${word(amount.toRadixString(16))}'
          : '0x'),
  'to': to ?? (asset == 'erc20' ? contract : receiver),
  'transactionIndex': '0x0',
  'value': asset == 'erc20' ? '0x0' : '0x${amount.toRadixString(16)}',
  'v': '0x1b',
  'r': '0x1',
  's': '0x1',
});
FilterEvent event({String? data, bool removed = false}) => FilterEvent(
  removed: removed,
  address: EthereumAddress.fromHex(contract),
  transactionHash: hash,
  blockHash: blockHash,
  blockNum: 16,
  topics: [
    '0xddf252ad1be2c89b69c2b068fc378daa952ba7f163c4a11628f55a4df523b3ef',
    '0x${word(owner)}',
    '0x${word(receiver)}',
  ],
  data: data ?? '0x${word(amount.toRadixString(16))}',
);
TransactionReceipt receipt({
  String asset = 'erc20',
  bool status = true,
  List<FilterEvent>? logs,
}) => TransactionReceipt(
  transactionHash: hexToBytes(hash),
  transactionIndex: 0,
  blockHash: hexToBytes(blockHash),
  blockNumber: const BlockNum.exact(16),
  cumulativeGasUsed: BigInt.from(21000),
  status: status,
  from: EthereumAddress.fromHex(owner),
  to: EthereumAddress.fromHex(asset == 'erc20' ? contract : receiver),
  logs: logs ?? (asset == 'erc20' ? [event()] : []),
);
FaucetFundingObservation observe({
  String asset = 'erc20',
  TransactionInformation? tx,
  TransactionReceipt? rec,
  bool pending = false,
  String? canonicalHash,
}) => FaucetFundingObservation.inspect(
  chainId: chain,
  tokenId: token,
  contractAddress: contract,
  request: request(asset: asset),
  transaction: tx ?? transaction(asset: asset),
  receipt: pending ? null : rec ?? receipt(asset: asset),
  canonicalBlock: {
    'hash': canonicalHash ?? blockHash,
    'transactions': [hash],
  },
  head: 17,
);

void main() {
  test(
    'ERC20 and native canonical observations never authorize destination',
    () {
      for (final asset in ['erc20', 'scv']) {
        final result = observe(asset: asset);
        expect(result.confirmed, isTrue);
        expect(result.confirmations, 2);
        expect(result.amountWei, amount);
        expect(result.observedRecipient, receiver);
        expect(result.readyForRegistration, isFalse);
        expect(result.contractAddress, contract);
      }
      expect(observe(pending: true).confirmed, isFalse);
    },
  );
  test(
    'wrong sender/contract/calldata, failed receipt, non-canonical block and wrong event rejected',
    () {
      for (final run in <FaucetFundingObservation Function()>[
        () => observe(tx: transaction(from: receiver)),
        () => observe(tx: transaction(to: receiver)),
        () => observe(tx: transaction(input: '0x')),
        () => observe(rec: receipt(status: false)),
        () => observe(canonicalHash: '0x${'c' * 64}'),
        () => observe(rec: receipt(logs: [event(data: '0x${word('1')}')])),
        () => observe(rec: receipt(logs: [event(), event()])),
        () => observe(rec: receipt(logs: [event(removed: true)])),
        () =>
            observe(asset: 'scv', tx: transaction(asset: 'scv', input: '0x01')),
      ]) {
        expect(run, throwsA(isA<FaucetException>()));
      }
    },
  );
  test(
    'journal persists recovery by owner, chain, campaign, token, contract, asset and hash',
    () async {
      final storage = MemoryFundingStorage();
      final journal = FaucetFundingRecoveryJournal(storage);
      await journal.recordInspection(observe(pending: true));
      await journal.recordInspection(observe());
      final restored = FaucetFundingRecoveryJournal(storage);
      final rows = await restored.listFor(
        owner: owner,
        chainId: chain,
        campaignId: campaign,
        tokenId: token,
      );
      expect(
        rows.single.state,
        FaucetFundingRecoveryState.confirmedUnverifiedDestination,
      );
      expect(rows.single.contractAddress, contract);
      expect(rows.single.amountWei, amount.toString());
      expect(
        await restored.listFor(
          owner: receiver,
          chainId: chain,
          campaignId: campaign,
          tokenId: token,
        ),
        isEmpty,
      );
      expect(
        await restored.listFor(
          owner: owner,
          chainId: chain + 1,
          campaignId: campaign,
          tokenId: token,
        ),
        isEmpty,
      );
      await expectLater(restored.beginSubmission(observe()), throwsStateError);
    },
  );
  test(
    'durable uncertain/committed acknowledgement blocks replay and reallocation',
    () async {
      final storage = MemoryFundingStorage();
      final journal = FaucetFundingRecoveryJournal(storage);
      final verified = FaucetFundingObservation(
        chainId: chain,
        tokenId: token,
        contractAddress: contract,
        request: request(),
        observedRecipient: receiver,
        amountWei: amount,
        confirmations: 2,
        verifiedDestination: true, // isolated future-policy mock only
      );
      await journal.recordInspection(verified);
      await journal.beginSubmission(verified);
      final restored = FaucetFundingRecoveryJournal(storage);
      await expectLater(restored.beginSubmission(verified), throwsStateError);
      expect(
        (await restored.recordInspection(observe())).state,
        FaucetFundingRecoveryState.submittedUnknown,
      );
      await restored.acknowledge(
        verified,
        FaucetFundingRecoveryState.creditedSnapshotPending,
      );
      expect(
        (await restored.recordInspection(verified)).state,
        FaucetFundingRecoveryState.creditedSnapshotPending,
      );
      await expectLater(restored.beginSubmission(verified), throwsStateError);
      final other = FaucetFundingObservation(
        chainId: chain,
        tokenId: token,
        contractAddress: contract,
        request: request(campaignId: 'other'),
      );
      await expectLater(restored.recordInspection(other), throwsStateError);
    },
  );
  test(
    'definite 409 no-credit transition permits fresh manual inspection only',
    () async {
      final journal = FaucetFundingRecoveryJournal(MemoryFundingStorage());
      final verified = FaucetFundingObservation(
        chainId: chain,
        tokenId: token,
        contractAddress: contract,
        request: request(),
        observedRecipient: receiver,
        amountWei: amount,
        confirmations: 2,
        verifiedDestination: true,
      );
      await journal.recordInspection(verified);
      await journal.beginSubmission(verified);
      await journal.rejectWithoutCredit(verified);
      final records = await journal.listFor(
        owner: owner,
        chainId: chain,
        campaignId: campaign,
        tokenId: token,
      );
      expect(records.single.state, FaucetFundingRecoveryState.rejectedNoCredit);
      expect(records.single.submissionBlocked, false);
      await expectLater(journal.beginSubmission(verified), throwsStateError);
      await journal.recordInspection(verified);
      await journal.beginSubmission(verified);
      await journal.acknowledge(verified, FaucetFundingRecoveryState.credited);
      await expectLater(
        journal.rejectWithoutCredit(verified),
        throwsStateError,
      );
    },
  );

  test('corruption and failed journal write fail closed', () async {
    final storage = MemoryFundingStorage();
    storage.value = '{"version":99}';
    await expectLater(
      FaucetFundingRecoveryJournal(storage).recordInspection(observe()),
      throwsFormatException,
    );
    storage.value = null;
    storage.discardWrites = true;
    await expectLater(
      FaucetFundingRecoveryJournal(storage).recordInspection(observe()),
      throwsStateError,
    );
  });
}

/// No platform plugin, real RPC, proof or network is accessed in tests.
class MemoryFundingStorage extends LocalStorageService {
  String? value;
  bool discardWrites = false;
  @override
  Future<String?> getString(String key) async => value;
  @override
  Future<void> setString(String key, String value) async {
    if (!discardWrites) this.value = value;
  }
}
