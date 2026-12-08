import 'package:scavium_wallet/features/assets/domain/token_info.dart';
import 'package:scavium_wallet/features/blockchain/domain/erc20_contract_inspection.dart';
import 'package:scavium_wallet/features/contracts/domain/contract_create_address.dart';
import 'package:scavium_wallet/features/contracts/domain/contract_deployment_record.dart';

/// Strict read-only post-CREATE checks for the fixed-supply template.
/// Neither this nor owner() proves compiler provenance or Faucet authority.
class ContractDeploymentAcceptance {
  const ContractDeploymentAcceptance._();

  static bool matches({
    required ContractDeploymentRecord record,
    required String receiptContractAddress,
    required Erc20ContractInspection inspection,
    required BigInt observedTotalSupply,
  }) {
    final expectedAddress = ContractCreateAddress.fromSenderAndNonce(
      record.account,
      record.nonce,
    );
    final expectedSupply =
        BigInt.parse(record.wholeSupply) * BigInt.from(10).pow(record.decimals);
    final observedOwner = inspection.declaredOwner;
    final codeHash = inspection.codeSha256;
    return record.chainId == inspection.chainId &&
        TokenInfo.normalizeContractAddress(receiptContractAddress) ==
            TokenInfo.normalizeContractAddress(expectedAddress) &&
        inspection.isForContract(receiptContractAddress) &&
        inspection.name == record.name &&
        inspection.symbol == record.symbol &&
        inspection.decimals == record.decimals &&
        observedOwner != null &&
        TokenInfo.normalizeContractAddress(observedOwner) == record.account &&
        observedTotalSupply == expectedSupply &&
        codeHash != null &&
        RegExp(r'^0x[a-fA-F0-9]{64}$').hasMatch(codeHash);
  }
}
