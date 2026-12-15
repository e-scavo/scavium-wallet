import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scavium_wallet/core/config/app_config.dart';
import 'package:scavium_wallet/features/blockchain/data/scavium_rpc_service.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_owner_repository.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_repository.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_client.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_funding_recovery_journal.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_funding_transfer_journal.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_campaign_funding.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_funding_recovery.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_funding_transfer.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_policy_6564.dart';

final faucetFundingTransferServiceProvider =
    Provider<FaucetFundingTransferService>(
      (ref) => FaucetFundingTransferService(
        ref.read(faucetOwnerRepositoryProvider),
        ref.read(faucetClientProvider),
        ref.read(scaviumRpcServiceProvider),
        ref.read(faucetFundingTransferJournalProvider),
        ref.read(faucetFundingRecoveryJournalProvider),
      ),
    );

class FaucetFundingTransferUncertain implements Exception {
  final String hash;
  const FaucetFundingTransferUncertain(this.hash);
}

/// Coordinates explicit consent, authenticated current policy and exact quote
/// with one RPC write. It never registers a deposit or activates a campaign.
class FaucetFundingTransferService {
  final FaucetOwnerRepository repository;
  final FaucetClient client;
  final ScaviumRpcService rpc;
  final FaucetFundingTransferJournal journal;
  final FaucetFundingRecoveryJournal recovery;

  FaucetFundingTransferService(
    this.repository,
    this.client,
    this.rpc,
    this.journal,
    this.recovery,
  );

  bool _inFlight = false;

  Future<FaucetFundingTransferRecord> sendReviewed(
    FaucetFundingTransferIntent intent, {
    required void Function() assertCurrent,
  }) async {
    if (_inFlight) throw StateError('Funding transfer already in progress');
    _inFlight = true;
    FaucetFundingTransferRecord? signed;
    try {
      intent.validate(DateTime.now().toUtc());
      if (intent.chainId != AppConfig.current.chainId) {
        throw StateError('Funding chain changed');
      }
      assertCurrent();
      final owner = intent.quote.owner;
      await journal.assertNoUnresolved(intent.chainId, owner);
      final previous = await recovery.listFor(
        owner: owner,
        chainId: intent.chainId,
        campaignId: intent.campaignId,
        tokenId: intent.tokenId,
      );
      if (previous.any(
        (r) =>
            r.state != FaucetFundingRecoveryState.credited &&
            r.state != FaucetFundingRecoveryState.creditedSnapshotPending,
      )) {
        throw StateError('An existing deposit requires reconciliation first');
      }
      assertCurrent();

      Future<FaucetDepositPolicy> renewPolicy() async {
        assertCurrent();
        final latest = await repository.campaignFunding(
          owner,
          intent.campaignId,
        );
        assertCurrent();
        final policy = latest.depositPolicy;
        if (policy == null ||
            latest.campaignId != intent.campaignId ||
            latest.tokenId != intent.tokenId ||
            latest.budgetWei != intent.budgetWei ||
            latest.perClaimWei != intent.perClaimWei ||
            latest.enabled != intent.enabled) {
          throw StateError(
            'Campaign or funding policy changed; prepare another quote',
          );
        }
        final lifecycle = latest.ownerLifecycle;
        if (intent.ownerLifecycle != null) {
          if (!await client.ownerContract6572() ||
              lifecycle == null ||
              !lifecycle.sameIdentity(intent.ownerLifecycle!) ||
              !lifecycle.can('can_fund') ||
              lifecycle.version != intent.ownerLifecycle!.version ||
              !policy.durable) {
            throw StateError('Managed funding identity or permission changed');
          }
          final verified = await repository.resolveFundingToken(
            owner,
            intent.tokenId,
            lifecycle: lifecycle,
          );
          if (verified.address?.toLowerCase() !=
              intent.contractAddress.toLowerCase()) {
            throw StateError('Funding contract changed');
          }
          intent.requireRenewedPolicy(policy, DateTime.now().toUtc());
          assertCurrent();
          return policy;
        }
        if (lifecycle != null && !lifecycle.legacy || policy.durable) {
          throw StateError('Managed policy requires a managed review');
        }
        final tokens = await client.listTokens();
        final matches =
            tokens
                .where(
                  (token) =>
                      token.id == intent.tokenId && token.type == 'erc20',
                )
                .toList();
        if (matches.length != 1 ||
            matches.single.address?.toLowerCase() !=
                intent.contractAddress.toLowerCase() ||
            await client.claimChainId() != intent.chainId) {
          throw StateError('Funding catalog or chain changed');
        }
        intent.requireRenewedPolicy(policy, DateTime.now().toUtc());
        final plan = FaucetCampaignFundingPlan.fromSnapshot(latest);
        final shortfall =
            intent.quote.asset == 'erc20'
                ? plan?.tokenCreditShortfallWei
                : plan?.gasCreditShortfallWei;
        if (shortfall != intent.quote.amountWei) {
          throw StateError('Funding shortfall changed; prepare another quote');
        }
        assertCurrent();
        return policy;
      }

      final hash = await rpc.broadcastFaucetFunding(
        intent: intent,
        renewPolicy: renewPolicy,
        onSignedReady: (record) async {
          assertCurrent();
          signed = record;
          await journal.recordSigned(record);
          assertCurrent();
        },
        assertCurrent: assertCurrent,
      );
      final row = signed;
      if (row == null || hash.toLowerCase() != row.txHash.toLowerCase()) {
        throw StateError('Broadcast did not acknowledge the journaled hash');
      }
      await journal.markSubmitted(row);
      return row.withState(FaucetFundingTransferState.submitted);
    } catch (_) {
      final row = signed;
      if (row != null) throw FaucetFundingTransferUncertain(row.txHash);
      rethrow;
    } finally {
      _inFlight = false;
    }
  }
}
