import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:web3dart/crypto.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scavium_wallet/core/config/app_config.dart';
import 'package:scavium_wallet/features/assets/domain/token_info.dart';
import 'package:scavium_wallet/features/blockchain/data/scavium_rpc_service.dart';
import 'package:scavium_wallet/features/contracts/data/contract_deployment_repository.dart';
import 'package:scavium_wallet/features/contracts/domain/contract_deployment_quote.dart';
import 'package:scavium_wallet/features/contracts/domain/contract_deployment_record.dart';
import 'package:scavium_wallet/features/contracts/domain/erc20_deployment_artifact.dart';

final contractDeploymentCoordinatorProvider =
    Provider<ContractDeploymentCoordinator>(
      (ref) => ContractDeploymentCoordinator(
        rpc: ref.read(scaviumRpcServiceProvider),
        journal: ref.read(contractDeploymentRepositoryProvider),
      ),
    );

/// The network may have accepted the transaction even when the local journal
/// write failed. The only safe recovery is to inspect the returned tx hash.
class DeploymentAfterBroadcastError implements Exception {
  final String txHash;
  const DeploymentAfterBroadcastError(this.txHash);
}

class ContractDeploymentCoordinator {
  final ScaviumRpcService rpc;
  final ContractDeploymentRepository journal;

  ContractDeploymentCoordinator({required this.rpc, required this.journal});

  Future<ContractDeploymentQuote> quote(Uint8List creationPayload) =>
      rpc.quoteContractDeployment(creationPayload);

  Future<ContractDeploymentRecord> deploy({
    required Erc20DeploymentArtifact artifact,
    required FixedSupplyTokenDraft token,
    required ContractDeploymentQuote quote,
    required String expectedAccount,
  }) async {
    final payload = token.constructorPayload(artifact);
    if (!quote.isFreshAt(DateTime.now().toUtc()) ||
        quote.sender.toLowerCase() != expectedAccount.toLowerCase() ||
        quote.chainId != AppConfig.current.chainId) {
      throw StateError('Account, network or deployment preview changed');
    }
    final payloadHash = await Sha256().hash(payload);
    if (bytesToHex(payloadHash.bytes) != quote.payloadSha256) {
      throw StateError('Deployment inputs changed since preview');
    }
    final existing = await journal.listFor(expectedAccount);
    if (existing.any((item) => item.unresolved)) {
      throw StateError(
        'Review unresolved contract deployment before sending another',
      );
    }
    final now = DateTime.now().toUtc();
    final record = ContractDeploymentRecord(
      id:
          'deploy_${now.microsecondsSinceEpoch}_${artifact.bytecodeSha256.substring(0, 8)}',
      chainId: AppConfig.current.chainId,
      account: TokenInfo.normalizeContractAddress(expectedAccount),
      name: token.name,
      symbol: token.symbol,
      decimals: token.decimals,
      wholeSupply: token.wholeSupply.toString(),
      payloadSha256: quote.payloadSha256,
      artifactSha256: artifact.bytecodeSha256,
      nonce: quote.nonce,
      state: 'prepared',
      txHash: null,
      contractAddress: null,
      createdAtUtc: now,
    );
    // Fail closed on local-storage write errors, *before* touching any funds.
    await journal.prepare(record);
    String hash;
    try {
      hash = await rpc.broadcastContractDeployment(
        quote: quote,
        creationPayload: payload,
      );
    } on ContractDeploymentNotSent {
      await journal.transition(id: record.id, state: 'not_sent');
      rethrow;
    } catch (_) {
      // Even if no hash was returned, a timeout can follow successful submit.
      // The record is NOT discarded, and no retry is attempted.
      try {
        await journal.transition(id: record.id, state: 'unknown');
      } catch (_) {
        // Persistence failure still must not authorize an automatic retry.
      }
      rethrow;
    }
    try {
      await journal.transition(id: record.id, state: 'submitted', txHash: hash);
    } catch (_) {
      throw DeploymentAfterBroadcastError(hash);
    }
    return record.copyWith(state: 'submitted', txHash: hash);
  }

  /// Read-only reconciliation; never re-signs or re-broadcasts transactions.
  Future<ContractDeploymentRecord> reconcile(
    ContractDeploymentRecord record,
  ) async {
    if (record.txHash == null || record.chainId != AppConfig.current.chainId) {
      return record;
    }
    if (record.state == 'confirmed' || record.state == 'reverted') {
      return record;
    }
    final receipt = await rpc.getDeploymentReceipt(record.txHash!);
    if (receipt == null || receipt.status == null) {
      return record;
    }
    if (receipt.status == false) {
      await journal.transition(id: record.id, state: 'reverted');
      return record.copyWith(state: 'reverted');
    }
    final contract = receipt.contractAddress;
    if (contract == null) {
      await journal.transition(id: record.id, state: 'review');
      return record.copyWith(state: 'review');
    }
    final contractAddress = contract.hexEip55;
    // Successful receipt alone is not sufficient to consider deployment
    // usable or eligible for Faucet. Re-check actual deployed ERC-20 metadata.
    final observation = await rpc.inspectErc20Contract(contractAddress);
    final expectedOwner = TokenInfo.normalizeContractAddress(record.account);
    if (observation.chainId != record.chainId ||
        observation.name != record.name ||
        observation.symbol != record.symbol ||
        observation.decimals != record.decimals ||
        observation.declaredOwner == null ||
        TokenInfo.normalizeContractAddress(observation.declaredOwner!) !=
            expectedOwner) {
      await journal.transition(
        id: record.id,
        state: 'review',
        contractAddress: contractAddress,
      );
      return record.copyWith(state: 'review', contractAddress: contractAddress);
    }
    await journal.transition(
      id: record.id,
      state: 'confirmed',
      contractAddress: contractAddress,
    );
    return record.copyWith(
      state: 'confirmed',
      contractAddress: contractAddress,
    );
  }
}
