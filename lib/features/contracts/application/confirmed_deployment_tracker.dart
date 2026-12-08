import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scavium_wallet/features/blockchain/data/scavium_rpc_service.dart';
import 'package:scavium_wallet/features/blockchain/domain/erc20_contract_inspection.dart';
import 'package:scavium_wallet/features/contracts/domain/contract_deployment_acceptance.dart';
import 'package:scavium_wallet/features/contracts/domain/contract_deployment_record.dart';
import 'package:scavium_wallet/features/faucet/data/tracked_contract_repository.dart';

final confirmedDeploymentTrackerProvider = Provider<ConfirmedDeploymentTracker>(
  (ref) {
    final rpc = ref.read(scaviumRpcServiceProvider);
    return ConfirmedDeploymentTracker(
      watchlist: ref.read(trackedContractRepositoryProvider),
      inspect: rpc.inspectErc20Contract,
      totalSupply: rpc.getErc20TotalSupply,
    );
  },
);

/// Bridges a confirmed deployment journal into the *local* ERC-20 watchlist.
/// This does not register with Faucet or confer any owner permissions.
/// Always revalidates the live chain before inserting, including old entries
/// written before this integration existed. Never broadcasts a transaction.
class ConfirmedDeploymentTracker {
  const ConfirmedDeploymentTracker({
    required this.watchlist,
    required this.inspect,
    required this.totalSupply,
  });

  final TrackedContractRepository watchlist;
  final Future<Erc20ContractInspection> Function(String contract) inspect;
  final Future<BigInt> Function(String contract) totalSupply;

  /// Returns true if this call inserted a new local watch entry.
  Future<bool> sync(ContractDeploymentRecord record) async {
    if (!record.isConfirmed ||
        !record.isForAccount(record.account) ||
        record.contractAddress == null) {
      throw StateError(
        'Only a confirmed deployment on this chain can be tracked',
      );
    }
    final current = await watchlist.listFor(
      account: record.account,
      chainId: record.chainId,
    );
    if (current.any(
      (entry) =>
          entry.contractAddress.toLowerCase() ==
          record.contractAddress!.toLowerCase(),
    )) {
      // Do not silently overwrite an owner's manually saved observation.
      return false;
    }
    final contract = record.contractAddress!;
    final observation = await inspect(contract);
    final supply = await totalSupply(contract);
    if (!observation.isFreshAt(DateTime.now().toUtc()) ||
        !ContractDeploymentAcceptance.matches(
          record: record,
          receiptContractAddress: contract,
          inspection: observation,
          observedTotalSupply: supply,
        )) {
      throw StateError('On-chain deployed contract does not match the journal');
    }
    return watchlist.saveIfAbsent(
      inspection: observation,
      account: record.account,
      chainId: record.chainId,
    );
  }
}
