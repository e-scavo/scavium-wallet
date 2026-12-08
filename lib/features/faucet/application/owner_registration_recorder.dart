import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scavium_wallet/core/config/app_config.dart';
import 'package:scavium_wallet/features/blockchain/domain/erc20_contract_inspection.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_owner_repository.dart';
import 'package:scavium_wallet/features/faucet/data/owner_registration_journal.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_models.dart';
import 'package:scavium_wallet/features/faucet/domain/owner_registration_record.dart';

final ownerRegistrationRecorderProvider = Provider<OwnerRegistrationRecorder>(
  (ref) => OwnerRegistrationRecorder(
    journal: ref.read(ownerRegistrationJournalProvider),
    send: ref.read(faucetOwnerRepositoryProvider).registerInspectedToken,
  ),
);

typedef SubmitOwnerRegistration =
    Future<FaucetOwnerTokenRegistration> Function(
      FaucetOwnerTokenRegistrationRequest request,
      Erc20ContractInspection inspection,
    );

class OwnerRegistrationReceiptWriteFailure implements Exception {
  final FaucetOwnerTokenRegistration response;
  const OwnerRegistrationReceiptWriteFailure(this.response);
}

/// Stores an unresolved local attempt BEFORE any wallet-proof / HTTP mutation.
/// No automatic replay, even after a timeout, crash or application restart.
class OwnerRegistrationRecorder {
  final OwnerRegistrationJournal journal;
  final SubmitOwnerRegistration send;

  const OwnerRegistrationRecorder({required this.journal, required this.send});

  Future<FaucetOwnerTokenRegistration> registerInspectedToken(
    FaucetOwnerTokenRegistrationRequest request,
    Erc20ContractInspection inspection,
  ) async {
    request.validate();
    if (inspection.chainId != AppConfig.current.chainId ||
        !inspection.isFreshAt(DateTime.now().toUtc()) ||
        !inspection.matchesMetadata(
          contract: request.contractAddress,
          tokenName: request.name,
          tokenSymbol: request.symbol,
          tokenDecimals: request.decimals,
        )) {
      throw const FormatException('Stale or mismatched on-chain inspection');
    }
    final attempt = OwnerRegistrationRecord.start(
      request,
      chainId: AppConfig.current.chainId,
    );
    await journal.start(attempt); // Failure here means no proof or HTTP call.
    final response = await send(request, inspection);
    try {
      await journal.acknowledge(
        attemptId: attempt.attemptId,
        response: response,
      );
    } catch (_) {
      // Backend may already have committed; keep the server reply available.
      throw OwnerRegistrationReceiptWriteFailure(response);
    }
    return response;
  }
}
