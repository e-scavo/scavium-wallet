import 'package:scavium_wallet/core/config/app_config.dart';
import 'package:scavium_wallet/features/assets/domain/token_info.dart';

/// Local journal, NOT the authority for on-chain status or Faucet permissions.
class ContractDeploymentRecord {
  final String id;
  final int chainId;
  final String account;
  final String name;
  final String symbol;
  final int decimals;
  final String wholeSupply;
  final String payloadSha256;
  final String artifactSha256;
  final int nonce;
  final String state;
  final String? txHash;
  final String? contractAddress;
  final DateTime createdAtUtc;

  const ContractDeploymentRecord({
    required this.id,
    required this.chainId,
    required this.account,
    required this.name,
    required this.symbol,
    required this.decimals,
    required this.wholeSupply,
    required this.payloadSha256,
    required this.artifactSha256,
    required this.nonce,
    required this.state,
    required this.txHash,
    required this.contractAddress,
    required this.createdAtUtc,
  });

  bool get unresolved =>
      state == 'prepared' ||
      state == 'signed' ||
      state == 'unknown' ||
      state == 'submitted' ||
      state == 'review';
  bool get isConfirmed => state == 'confirmed' && contractAddress != null;

  ContractDeploymentRecord copyWith({
    required String state,
    String? txHash,
    String? contractAddress,
  }) => ContractDeploymentRecord(
    id: id,
    chainId: chainId,
    account: account,
    name: name,
    symbol: symbol,
    decimals: decimals,
    wholeSupply: wholeSupply,
    payloadSha256: payloadSha256,
    artifactSha256: artifactSha256,
    nonce: nonce,
    state: state,
    txHash: txHash ?? this.txHash,
    contractAddress: contractAddress ?? this.contractAddress,
    createdAtUtc: createdAtUtc,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'chain_id': chainId,
    'account': account,
    'name': name,
    'symbol': symbol,
    'decimals': decimals,
    'whole_supply': wholeSupply,
    'payload_sha256': payloadSha256,
    'artifact_sha256': artifactSha256,
    'nonce': nonce,
    'state': state,
    'tx_hash': txHash,
    'contract_address': contractAddress,
    'created_at_utc': createdAtUtc.toIso8601String(),
  };

  factory ContractDeploymentRecord.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final chainId = json['chain_id'];
    final account = json['account'];
    final name = json['name'];
    final symbol = json['symbol'];
    final decimals = json['decimals'];
    final wholeSupply = json['whole_supply'];
    final payloadSha = json['payload_sha256'];
    final artifactSha = json['artifact_sha256'];
    final nonce = json['nonce'];
    final state = json['state'];
    final txHash = json['tx_hash'];
    final contractAddress = json['contract_address'];
    final createdAt = DateTime.tryParse('${json['created_at_utc']}');
    if (id is! String ||
        !RegExp(r'^deploy_[0-9]{10,24}_[a-f0-9]{8}$').hasMatch(id) ||
        chainId is! int ||
        chainId <= 0 ||
        account is! String ||
        !TokenInfo.isValidContractAddress(account) ||
        name is! String ||
        name.isEmpty ||
        name.length > 64 ||
        symbol is! String ||
        symbol.isEmpty ||
        symbol.length > 16 ||
        decimals is! int ||
        decimals < 0 ||
        decimals > 18 ||
        wholeSupply is! String ||
        !RegExp(r'^[1-9][0-9]{0,76}$').hasMatch(wholeSupply) ||
        payloadSha is! String ||
        !RegExp(r'^[a-f0-9]{64}$').hasMatch(payloadSha) ||
        artifactSha is! String ||
        !RegExp(r'^[a-f0-9]{64}$').hasMatch(artifactSha) ||
        nonce is! int ||
        nonce < 0 ||
        state is! String ||
        !{
          'prepared',
          'signed',
          'not_sent',
          'unknown',
          'submitted',
          'confirmed',
          'reverted',
          'review',
        }.contains(state) ||
        (txHash != null &&
            (txHash is! String ||
                !RegExp(r'^0x[a-fA-F0-9]{64}$').hasMatch(txHash))) ||
        (contractAddress != null &&
            (contractAddress is! String ||
                !TokenInfo.isValidContractAddress(contractAddress))) ||
        ((state == 'signed' ||
                state == 'submitted' ||
                state == 'confirmed' ||
                state == 'reverted') &&
            txHash == null) ||
        (state == 'confirmed' && contractAddress == null) ||
        createdAt == null) {
      throw const FormatException('Invalid local deployment journal record');
    }
    return ContractDeploymentRecord(
      id: id,
      chainId: chainId,
      account: TokenInfo.normalizeContractAddress(account),
      name: name,
      symbol: symbol,
      decimals: decimals,
      wholeSupply: wholeSupply,
      payloadSha256: payloadSha,
      artifactSha256: artifactSha,
      nonce: nonce,
      state: state,
      txHash: txHash,
      contractAddress: contractAddress,
      createdAtUtc: createdAt.toUtc(),
    );
  }

  bool isForAccount(String address) =>
      chainId == AppConfig.current.chainId &&
      account == TokenInfo.normalizeContractAddress(address);
}
