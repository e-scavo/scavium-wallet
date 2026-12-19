import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:scavium_wallet/core/config/app_config.dart';
import 'package:scavium_wallet/core/constants/storage_keys.dart';
import 'package:scavium_wallet/core/services/local_storage_service.dart';
import 'package:scavium_wallet/core/utils/rpc_url_validator.dart';
import 'package:scavium_wallet/features/assets/domain/token_info.dart';
import 'package:scavium_wallet/features/contracts/domain/contract_deployment_quote.dart';
import 'package:scavium_wallet/features/blockchain/domain/erc20_contract_inspection.dart';
import 'package:scavium_wallet/features/blockchain/domain/network_info.dart';
import 'package:scavium_wallet/features/blockchain/domain/scavium_rpc_status.dart';
import 'package:scavium_wallet/features/blockchain/domain/transaction_send_result.dart';
import 'package:scavium_wallet/features/blockchain/domain/wallet_transfer_quote.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_campaign_funding.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_funding_recovery.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_funding_transfer.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_models.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_policy_6564.dart';
import 'package:scavium_wallet/features/signing/domain/signing_mode.dart';
import 'package:scavium_wallet/features/signing/domain/signing_result.dart';
import 'package:scavium_wallet/features/wallet/data/wallet_repository_impl.dart';
import 'package:scavium_wallet/features/wallet/domain/wallet_repository.dart';
import 'package:web3dart/crypto.dart';
import 'package:web3dart/web3dart.dart';

final httpClientProvider = Provider<http.Client>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return client;
});

final scaviumRpcServiceProvider = Provider<ScaviumRpcService>((ref) {
  return ScaviumRpcService(
    client: ref.read(httpClientProvider),
    walletRepository: ref.read(walletRepositoryProvider),
    localStorage: LocalStorageService(),
  );
});

/// All checks failed before web3dart was asked to broadcast. Safe to
/// invalidate the old quote, but any NEW attempt requires a new preview.
class ContractDeploymentNotSent implements Exception {
  const ContractDeploymentNotSent();
}

class WalletTransferUncertain implements Exception {
  final String hash;
  const WalletTransferUncertain(this.hash);
}

class ScaviumRpcService {
  final http.Client client;
  final WalletRepository walletRepository;
  final LocalStorageService localStorage;

  int _activeRpcIndex = 0;
  bool _hydrated = false;
  bool _contractDeploymentInFlight = false;
  bool _fundingTransferInFlight = false;
  bool _writeInFlight = false;
  final Map<String, int> _cooldownUntilEpochMsByUrl = {};

  DateTime? _lastSwitchAt;
  String? _lastSwitchReason;
  String? _lastFailedRpcUrl;

  static const Duration _rpcCooldown = Duration(seconds: 60);

  ScaviumRpcService({
    required this.client,
    required this.walletRepository,
    required this.localStorage,
  });

  static const String _erc20Abi = '''
[
  {"constant":true,"inputs":[{"name":"owner","type":"address"}],"name":"balanceOf","outputs":[{"name":"","type":"uint256"}],"type":"function","stateMutability":"view"},
  {"constant":true,"inputs":[],"name":"name","outputs":[{"name":"","type":"string"}],"type":"function","stateMutability":"view"},
  {"constant":true,"inputs":[],"name":"symbol","outputs":[{"name":"","type":"string"}],"type":"function","stateMutability":"view"},
  {"constant":true,"inputs":[],"name":"decimals","outputs":[{"name":"","type":"uint8"}],"type":"function","stateMutability":"view"},
  {"constant":true,"inputs":[],"name":"totalSupply","outputs":[{"name":"","type":"uint256"}],"type":"function","stateMutability":"view"},
  {"constant":false,"inputs":[{"name":"to","type":"address"},{"name":"value","type":"uint256"}],"name":"transfer","outputs":[{"name":"","type":"bool"}],"type":"function","stateMutability":"nonpayable"}
]
''';

  List<String> _validatedRpcUrls() {
    RpcUrlValidator.validateAll(AppConfig.current.rpcUrls);
    return AppConfig.current.rpcUrls;
  }

  Future<void> _ensureHydrated() async {
    if (_hydrated) return;
    await _hydrateState();
    _hydrated = true;
  }

  Future<void> _hydrateState() async {
    final rpcUrls = _validatedRpcUrls();

    final savedIndex = await localStorage.getInt(StorageKeys.rpcActiveIndex);
    if (savedIndex != null && savedIndex >= 0 && savedIndex < rpcUrls.length) {
      _activeRpcIndex = savedIndex;
    } else {
      _activeRpcIndex = 0;
    }

    final rawCooldown = await localStorage.getString(
      StorageKeys.rpcCooldownUntilByUrl,
    );

    if (rawCooldown != null && rawCooldown.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawCooldown);

        if (decoded is Map<String, dynamic>) {
          for (final entry in decoded.entries) {
            final value = entry.value;
            if (value is int) {
              _cooldownUntilEpochMsByUrl[entry.key] = value;
            }
          }
        }
      } catch (_) {
        _cooldownUntilEpochMsByUrl.clear();
      }
    }

    _pruneExpiredCooldowns();

    if (_activeRpcIndex < 0 || _activeRpcIndex >= rpcUrls.length) {
      _activeRpcIndex = 0;
    }
  }

  Future<void> _persistState() async {
    await localStorage.setInt(StorageKeys.rpcActiveIndex, _activeRpcIndex);

    _pruneExpiredCooldowns();

    if (_cooldownUntilEpochMsByUrl.isEmpty) {
      await localStorage.remove(StorageKeys.rpcCooldownUntilByUrl);
      return;
    }

    await localStorage.setString(
      StorageKeys.rpcCooldownUntilByUrl,
      jsonEncode(_cooldownUntilEpochMsByUrl),
    );
  }

  void _pruneExpiredCooldowns() {
    final now = DateTime.now().millisecondsSinceEpoch;
    _cooldownUntilEpochMsByUrl.removeWhere((_, until) => until <= now);
  }

  DateTime? _cooldownUntilForUrl(String rpcUrl) {
    _pruneExpiredCooldowns();
    final epoch = _cooldownUntilEpochMsByUrl[rpcUrl];
    if (epoch == null) return null;
    return DateTime.fromMillisecondsSinceEpoch(epoch);
  }

  bool _isRpcCoolingDown(String rpcUrl) {
    final until = _cooldownUntilForUrl(rpcUrl);
    if (until == null) return false;
    return until.isAfter(DateTime.now());
  }

  void _markRpcFailedByIndex(int index) {
    final rpcUrls = _validatedRpcUrls();
    if (index < 0 || index >= rpcUrls.length) return;

    final until = DateTime.now().add(_rpcCooldown).millisecondsSinceEpoch;
    _cooldownUntilEpochMsByUrl[rpcUrls[index]] = until;
  }

  void _clearRpcCooldownByIndex(int index) {
    final rpcUrls = _validatedRpcUrls();
    if (index < 0 || index >= rpcUrls.length) return;

    _cooldownUntilEpochMsByUrl.remove(rpcUrls[index]);
  }

  void _recordRpcSwitch({required String reason, String? failedRpcUrl}) {
    _lastSwitchAt = DateTime.now();
    _lastSwitchReason = reason;
    _lastFailedRpcUrl = failedRpcUrl;
  }

  String _activeRpcUrlSync() {
    final rpcUrls = _validatedRpcUrls();

    if (_activeRpcIndex < 0 || _activeRpcIndex >= rpcUrls.length) {
      _activeRpcIndex = 0;
    }

    return rpcUrls[_activeRpcIndex];
  }

  List<int> _rpcAttemptOrderSync({bool skipCoolingDown = true}) {
    final rpcUrls = _validatedRpcUrls();
    if (rpcUrls.isEmpty) return const [];

    final order = <int>[];
    for (var offset = 0; offset < rpcUrls.length; offset++) {
      order.add((_activeRpcIndex + offset) % rpcUrls.length);
    }

    if (!skipCoolingDown) {
      return order;
    }

    final preferred =
        order.where((index) {
          final rpcUrl = rpcUrls[index];
          return !_isRpcCoolingDown(rpcUrl);
        }).toList();

    if (preferred.isNotEmpty) {
      return preferred;
    }

    return order;
  }

  Future<void> _promoteRpcIndex(
    int index, {
    String? reason,
    String? failedRpcUrl,
  }) async {
    final rpcUrls = _validatedRpcUrls();
    if (index < 0 || index >= rpcUrls.length) return;

    final previousIndex = _activeRpcIndex;
    _activeRpcIndex = index;
    _clearRpcCooldownByIndex(index);

    if (reason != null && previousIndex != index) {
      _recordRpcSwitch(reason: reason, failedRpcUrl: failedRpcUrl);
    }

    await _persistState();
  }

  Future<void> _advanceRpcIndexAfterFailure(int failedIndex) async {
    final rpcUrls = _validatedRpcUrls();
    if (rpcUrls.isEmpty) return;

    _markRpcFailedByIndex(failedIndex);

    final previousIndex = _activeRpcIndex;
    final failedRpcUrl = rpcUrls[failedIndex];

    final order = _rpcAttemptOrderSync(skipCoolingDown: true);
    if (order.isNotEmpty) {
      _activeRpcIndex = order.first;
    } else {
      _activeRpcIndex = (_activeRpcIndex + 1) % rpcUrls.length;
    }

    if (previousIndex != _activeRpcIndex) {
      _recordRpcSwitch(reason: 'failover', failedRpcUrl: failedRpcUrl);
    }

    await _persistState();
  }

  bool _isRetryableRpcError(Object error) {
    final raw = error.toString().toLowerCase();

    if (error is SocketException) return true;
    if (error is HandshakeException) return true;
    if (error is HttpException) return true;
    if (error is FormatException) return true;

    if (raw.contains('socketexception')) return true;
    if (raw.contains('handshakeexception')) return true;
    if (raw.contains('failed host lookup')) return true;
    if (raw.contains('connection closed before full header was received')) {
      return true;
    }
    if (raw.contains('connection refused')) return true;
    if (raw.contains('connection reset by peer')) return true;
    if (raw.contains('network is unreachable')) return true;
    if (raw.contains('software caused connection abort')) return true;
    if (raw.contains('timed out')) return true;
    if (raw.contains('timeout')) return true;
    if (raw.contains('http exception')) return true;
    if (raw.contains('clientexception')) return true;
    if (raw.contains('tls')) return true;
    if (raw.contains('handshake')) return true;
    if (raw.contains('502 bad gateway')) return true;
    if (raw.contains('503 service unavailable')) return true;
    if (raw.contains('504 gateway timeout')) return true;
    if (raw.contains('formatexception')) return true;
    if (raw.contains('unexpected character')) return true;
    if (raw.contains('<html>')) return true;
    if (raw.contains('<!doctype html')) return true;

    return false;
  }

  Web3Client _web3ForUrl(String rpcUrl) {
    return Web3Client(rpcUrl, client);
  }

  Future<T> _executeReadWithFallback<T>(
    Future<T> Function(Web3Client web3) action,
  ) async {
    await _ensureHydrated();

    final initialIndex = _activeRpcIndex;
    final initialRpcUrl = _validatedRpcUrls()[initialIndex];

    final order = _rpcAttemptOrderSync(skipCoolingDown: true);
    Object? lastError;

    for (final index in order) {
      final rpcUrl = _validatedRpcUrls()[index];
      final web3 = _web3ForUrl(rpcUrl);

      try {
        final result = await action(web3);

        if (index != initialIndex) {
          await _promoteRpcIndex(
            index,
            reason: 'failover',
            failedRpcUrl: initialRpcUrl,
          );
        } else {
          await _promoteRpcIndex(index);
        }

        return result;
      } catch (error) {
        lastError = error;

        if (!_isRetryableRpcError(error)) {
          rethrow;
        }

        _markRpcFailedByIndex(index);
        await _persistState();
      } finally {
        web3.dispose();
      }
    }

    if (lastError != null) {
      throw lastError;
    }

    throw StateError('No RPC endpoints available');
  }

  Future<T> _executeWriteOnActiveRpc<T>(
    Future<T> Function(Web3Client web3) action, {
    bool funding = false,
  }) async {
    if (_writeInFlight || (_fundingTransferInFlight && !funding)) {
      throw StateError('Another wallet write is in flight');
    }
    _writeInFlight = true;
    try {
      await _ensureHydrated();

      final failedIndex = _activeRpcIndex;
      final rpcUrl = _activeRpcUrlSync();
      final web3 = _web3ForUrl(rpcUrl);

      try {
        final result = await action(web3);
        _clearRpcCooldownByIndex(failedIndex);
        await _persistState();
        return result;
      } catch (error) {
        if (_isRetryableRpcError(error)) {
          await _advanceRpcIndexAfterFailure(failedIndex);
        }
        rethrow;
      } finally {
        web3.dispose();
      }
    } finally {
      _writeInFlight = false;
    }
  }

  Future<ScaviumRpcStatus> getRpcStatus() async {
    await _ensureHydrated();

    final rpcUrls = _validatedRpcUrls();
    final cooldowns = <String, DateTime?>{
      for (final url in rpcUrls) url: _cooldownUntilForUrl(url),
    };

    return ScaviumRpcStatus(
      activeIndex: _activeRpcIndex,
      activeRpcUrl: _activeRpcUrlSync(),
      rpcUrls: List<String>.unmodifiable(rpcUrls),
      cooldownUntilByRpcUrl: Map<String, DateTime?>.unmodifiable(cooldowns),
      lastSwitchAt: _lastSwitchAt,
      lastSwitchReason: _lastSwitchReason,
      lastFailedRpcUrl: _lastFailedRpcUrl,
    );
  }

  Future<void> setActiveRpcByIndex(int index) async {
    await _ensureHydrated();

    final rpcUrls = _validatedRpcUrls();

    if (index < 0 || index >= rpcUrls.length) {
      throw ArgumentError('Índice RPC inválido: $index');
    }

    final previousIndex = _activeRpcIndex;
    final web3 = _web3ForUrl(rpcUrls[index]);

    try {
      await web3.getChainId();
      _activeRpcIndex = index;
      _clearRpcCooldownByIndex(index);

      if (previousIndex != index) {
        _recordRpcSwitch(reason: 'manual');
      }

      await _persistState();
    } finally {
      web3.dispose();
    }
  }

  Future<bool> pingActiveRpc() async {
    await _ensureHydrated();

    final web3 = _web3ForUrl(_activeRpcUrlSync());

    try {
      await web3.getChainId();
      return true;
    } catch (_) {
      return false;
    } finally {
      web3.dispose();
    }
  }

  Future<bool> pingRpcByIndex(int index) async {
    await _ensureHydrated();

    final rpcUrls = _validatedRpcUrls();

    if (index < 0 || index >= rpcUrls.length) {
      return false;
    }

    final web3 = _web3ForUrl(rpcUrls[index]);

    try {
      await web3.getChainId();
      return true;
    } catch (_) {
      return false;
    } finally {
      web3.dispose();
    }
  }

  Future<NetworkInfo> getNetworkInfo() async {
    return _executeReadWithFallback((web3) async {
      final chainId = await web3.getChainId();
      final gasPrice = await web3.getGasPrice();
      final block = await web3.getBlockNumber();

      return NetworkInfo(
        chainId: chainId.toInt(),
        gasPriceWei: gasPrice.getInWei,
        latestBlock: block,
      );
    });
  }

  Future<EthereumAddress> getCurrentAddress() async {
    final profile = await walletRepository.loadWalletProfile();
    if (profile == null) {
      throw Exception('No wallet profile loaded');
    }
    return EthereumAddress.fromHex(profile.account.address);
  }

  Future<Credentials> getCredentials() async {
    return walletRepository.credentialsForActiveAccount();
  }

  Future<SigningResult> signPersonalMessage(String message) {
    return _signMessage(message: message, mode: SigningMode.personalMessage);
  }

  Future<SigningResult> signChallengeMessage(String message) {
    return _signMessage(message: message, mode: SigningMode.challengeMessage);
  }

  Future<SigningResult> _signMessage({
    required String message,
    required SigningMode mode,
  }) async {
    final normalizedMessage = message.trim();
    if (normalizedMessage.isEmpty) {
      throw Exception('Signing message cannot be empty');
    }

    final profile = await walletRepository.loadWalletProfile();
    if (profile == null) {
      throw Exception('No wallet profile loaded');
    }

    final activeAccount = profile.activeAccount;
    final credentials = await walletRepository.credentialsForActiveAccount();
    final signatureBytes = credentials.signPersonalMessageToUint8List(
      Uint8List.fromList(utf8.encode(normalizedMessage)),
    );

    return SigningResult(
      mode: mode,
      accountAddress: activeAccount.address,
      message: normalizedMessage,
      signature: bytesToHex(signatureBytes, include0x: true),
      signedAt: DateTime.now().toUtc(),
    );
  }

  Future<EtherAmount> getNativeBalance() async {
    final address = await getCurrentAddress();

    return _executeReadWithFallback((web3) async {
      return web3.getBalance(address);
    });
  }

  /// Read-only, pinned owner and chain. The entire snapshot uses the existing
  /// read failover; no mixed account or partial portfolio is cached.
  Future<Map<String, BigInt>> readPortfolioBalances({
    required String owner,
    required List<String> contracts,
  }) async {
    if (!validOwnerAddress(owner) ||
        contracts.any((c) => !validOwnerAddress(c))) {
      throw ArgumentError('Invalid portfolio scope');
    }
    final address = EthereumAddress.fromHex(owner);
    return _executeReadWithFallback((web3) async {
      if (await web3.getChainId() != BigInt.from(AppConfig.current.chainId)) {
        throw StateError('Wrong chain for portfolio');
      }
      final result = <String, BigInt>{
        'native': (await web3.getBalance(address)).getInWei,
      };
      for (final raw in contracts) {
        final contract = _erc20Contract(raw);
        final value =
            (await web3.call(
                  contract: contract,
                  function: contract.function('balanceOf'),
                  params: [address],
                )).single
                as BigInt;
        if (value.isNegative || value.bitLength > 256) {
          throw StateError('Invalid ERC-20 balance');
        }
        result[raw.toLowerCase()] = value;
      }
      return result;
    });
  }

  /// Read-only, pinned scope and pending balances. Null amount means MAX.
  Future<WalletTransferQuote> quoteWalletTransfer({
    required String owner,
    required String recipient,
    required String? contract,
    required BigInt? amount,
  }) async {
    if (!validOwnerAddress(owner) ||
        !validOwnerAddress(recipient) ||
        (contract != null && !validOwnerAddress(contract)) ||
        owner.toLowerCase() == recipient.toLowerCase()) {
      throw StateError('Invalid transfer scope');
    }
    final chain = AppConfig.current.chainId;
    final quote = await _executeReadWithFallback(
      (web3) => _readWalletTransferQuote(
        web3,
        owner,
        recipient,
        contract,
        amount,
        chain,
      ),
    );
    if ((await getCurrentAddress()).hex.toLowerCase() != owner.toLowerCase() ||
        AppConfig.current.chainId != chain) {
      throw StateError('Account or network changed');
    }
    return quote;
  }

  Future<WalletTransferQuote> _readWalletTransferQuote(
    Web3Client web3,
    String owner,
    String recipient,
    String? contractAddress,
    BigInt? amount,
    int chain,
  ) async {
    if (await web3.getChainId() != BigInt.from(chain)) {
      throw StateError('Wrong chain');
    }
    final sender = EthereumAddress.fromHex(owner);
    final receiver = EthereumAddress.fromHex(recipient);
    final contract =
        contractAddress == null ? null : _erc20Contract(contractAddress);
    final nativeBalance =
        (await web3.getBalance(
          sender,
          atBlock: const BlockNum.pending(),
        )).getInWei;
    final assetBalance =
        contract == null
            ? nativeBalance
            : (await web3.call(
                  contract: contract,
                  function: contract.function('balanceOf'),
                  params: [sender],
                  atBlock: const BlockNum.pending(),
                )).single
                as BigInt;
    final price = (await web3.getGasPrice()).getInWei;
    final result = await calculateTransferAmount(
      nativeBalance: nativeBalance,
      assetBalance: assetBalance,
      price: price,
      native: contract == null,
      requested: amount,
      estimate:
          (value) => web3.estimateGas(
            sender: sender,
            to: contract?.address ?? receiver,
            value: EtherAmount.inWei(contract == null ? value : BigInt.zero),
            gasPrice: EtherAmount.inWei(price),
            data: contract?.function('transfer').encodeCall([receiver, value]),
          ),
    );
    final quote = WalletTransferQuote(
      owner: owner,
      recipient: recipient,
      contract: contractAddress,
      chainId: chain,
      amount: result.amount,
      gas: result.gas,
      price: price,
      nativeBalance: nativeBalance,
      assetBalance: assetBalance,
    );
    if (!quote.valid) throw StateError('Invalid quote');
    return quote;
  }

  /// Send only the exact reviewed amount and fee cap. Recheck on the write
  /// endpoint, sign explicitly, then recheck scope/nonce/funds before broadcast.
  Future<TransactionSendResult> sendReviewedWalletTransfer(
    WalletTransferQuote quote, {
    required void Function() assertCurrent,
  }) async {
    if (!quote.valid ||
        !validOwnerAddress(quote.owner) ||
        !validOwnerAddress(quote.recipient) ||
        quote.owner.toLowerCase() == quote.recipient.toLowerCase() ||
        (quote.contract != null && !validOwnerAddress(quote.contract!)) ||
        quote.chainId != AppConfig.current.chainId ||
        _contractDeploymentInFlight) {
      throw StateError('Review transfer again');
    }
    assertCurrent();
    TransactionSendResult? acknowledged;
    try {
      return await _executeWriteOnActiveRpc((web3) async {
        final sender = EthereumAddress.fromHex(quote.owner);
        final receiver = EthereumAddress.fromHex(quote.recipient);
        final contract =
            quote.contract == null ? null : _erc20Contract(quote.contract!);
        Future<void> check() async {
          assertCurrent();
          if (quote.chainId != AppConfig.current.chainId ||
              (await getCurrentAddress()).hex.toLowerCase() !=
                  quote.owner.toLowerCase()) {
            throw StateError('Account or network changed');
          }
          final fresh = await _readWalletTransferQuote(
            web3,
            quote.owner,
            quote.recipient,
            quote.contract,
            quote.amount,
            quote.chainId,
          );
          if (!quote.covers(fresh)) {
            throw StateError('Fee or balance changed; review again');
          }
          assertCurrent();
        }

        await check();
        final nonce = await web3.getTransactionCount(
          sender,
          atBlock: const BlockNum.pending(),
        );
        final credentials =
            await walletRepository.credentialsForActiveAccount();
        if (credentials.address.hex.toLowerCase() !=
            quote.owner.toLowerCase()) {
          throw StateError('Signer changed');
        }
        assertCurrent();
        final signed = await web3.signTransaction(
          credentials,
          Transaction(
            from: sender,
            to: contract?.address ?? receiver,
            nonce: nonce,
            value: EtherAmount.inWei(
              contract == null ? quote.amount : BigInt.zero,
            ),
            data: contract?.function('transfer').encodeCall([
              receiver,
              quote.amount,
            ]),
            maxGas: quote.gas.toInt(),
            gasPrice: EtherAmount.inWei(quote.price),
          ),
          chainId: quote.chainId,
          fetchChainIdFromNetworkId: false,
        );
        await check();
        if (await web3.getTransactionCount(
              sender,
              atBlock: const BlockNum.pending(),
            ) !=
            nonce) {
          throw StateError('Nonce changed; review again');
        }
        assertCurrent();
        final hash = '0x${bytesToHex(keccak256(signed))}';
        try {
          final returned = await web3.sendRawTransaction(signed);
          if (returned.toLowerCase() != hash.toLowerCase()) {
            throw WalletTransferUncertain(hash);
          }
        } catch (_) {
          throw WalletTransferUncertain(hash);
        }
        // Return the submitted hash immediately; history refresh reconciles receipts.
        return acknowledged = TransactionSendResult(
          txHash: hash,
          confirmed: false,
        );
      });
    } catch (_) {
      if (acknowledged != null) return acknowledged!;
      rethrow;
    }
  }

  Future<BigInt> estimateGasForNativeTransfer({
    required EthereumAddress to,
    required EtherAmount value,
  }) async {
    final from = await getCurrentAddress();

    return _executeReadWithFallback((web3) async {
      return web3.estimateGas(sender: from, to: to, value: value);
    });
  }

  Future<TransactionSendResult> sendNativeTransaction({
    required String toAddress,
    required EtherAmount amount,
  }) async {
    final credentials = await getCredentials();
    final to = EthereumAddress.fromHex(toAddress);

    return _executeWriteOnActiveRpc((web3) async {
      final txHash = await web3.sendTransaction(
        credentials,
        Transaction(to: to, value: amount),
        chainId: AppConfig.current.chainId,
        fetchChainIdFromNetworkId: false,
      );

      final receipt = await waitForReceipt(txHash);

      return TransactionSendResult(txHash: txHash, confirmed: receipt == true);
    });
  }

  DeployedContract _erc20Contract(String contractAddress) {
    return DeployedContract(
      ContractAbi.fromJson(_erc20Abi, 'ERC20'),
      EthereumAddress.fromHex(contractAddress),
    );
  }

  static const String _erc20OwnerAbi = '''
[
  {"constant":true,"inputs":[],"name":"owner","outputs":[{"name":"","type":"address"}],"type":"function","stateMutability":"view"}
]
''';

  /// Strict, read-only on-chain inspection before owner self-service.
  /// Unlike the portfolio metadata loader, this never invents placeholder
  /// name/symbol/decimals when calls fail. All observations are made through
  /// one RPC and only after checking its chain ID and non-empty contract code.
  /// A backend owner-verification decision cannot be inferred from owner().
  Future<Erc20ContractInspection> inspectErc20Contract(
    String contractAddress,
  ) async {
    final normalized = TokenInfo.normalizeContractAddress(contractAddress);
    if (BigInt.parse(normalized.substring(2), radix: 16) == BigInt.zero) {
      throw const FormatException('Contract address must not be zero');
    }
    final address = EthereumAddress.fromHex(normalized);
    final erc20 = _erc20Contract(normalized);

    return _executeReadWithFallback((web3) async {
      final chainId = await web3.getChainId();
      if (chainId != BigInt.from(AppConfig.current.chainId)) {
        throw StateError('RPC does not serve the configured SCAVIUM chain');
      }
      final code = await web3.getCode(address);
      if (code.isEmpty) {
        throw StateError('No deployed contract bytecode at this address');
      }
      // Fingerprint observed runtime code. Not a substitute for a contract audit
      // and cannot detect changes behind a constant proxy bytecode.
      final codeDigest = await Sha256().hash(code);
      final codeSha256 = bytesToHex(codeDigest.bytes, include0x: true);
      final blockNumber = await web3.getBlockNumber();
      final nameResult = await web3.call(
        contract: erc20,
        function: erc20.function('name'),
        params: const [],
      );
      final symbolResult = await web3.call(
        contract: erc20,
        function: erc20.function('symbol'),
        params: const [],
      );
      final decimalsResult = await web3.call(
        contract: erc20,
        function: erc20.function('decimals'),
        params: const [],
      );
      if (nameResult.length != 1 ||
          symbolResult.length != 1 ||
          decimalsResult.length != 1 ||
          nameResult.first is! String ||
          symbolResult.first is! String ||
          (decimalsResult.first is! BigInt && decimalsResult.first is! int)) {
        throw const FormatException('Invalid ERC-20 metadata response');
      }
      final name = (nameResult.first as String).trim();
      final symbol = (symbolResult.first as String).trim();
      final rawDecimals = decimalsResult.first;
      final decimalsRaw =
          rawDecimals is BigInt ? rawDecimals : BigInt.from(rawDecimals as int);
      if (name.isEmpty ||
          name.length > 128 ||
          symbol.isEmpty ||
          symbol.length > 32 ||
          decimalsRaw < BigInt.zero ||
          decimalsRaw > BigInt.from(36)) {
        throw const FormatException(
          'ERC-20 metadata is outside supported bounds',
        );
      }

      String? declaredOwner;
      try {
        final ownerContract = DeployedContract(
          ContractAbi.fromJson(_erc20OwnerAbi, 'ERC20Owner'),
          address,
        );
        final ownerResult = await web3.call(
          contract: ownerContract,
          function: ownerContract.function('owner'),
          params: const [],
        );
        if (ownerResult.length == 1 && ownerResult.first is EthereumAddress) {
          declaredOwner = (ownerResult.first as EthereumAddress).hexEip55;
        }
      } catch (_) {
        // owner() is not part of ERC-20; absence is not an error and does not
        // grant or deny authority. Faucet performs authoritative verification.
      }
      return Erc20ContractInspection(
        chainId: chainId.toInt(),
        blockNumber: blockNumber,
        inspectedAtUtc: DateTime.now().toUtc(),
        contractAddress: address.hexEip55,
        name: name,
        symbol: symbol,
        decimals: decimalsRaw.toInt(),
        declaredOwner: declaredOwner,
        codeSha256: codeSha256,
      );
    });
  }

  /// Strict fixed-supply post-deployment check. A zero or malformed supply
  /// fails rather than falling back to local metadata. Read-only, chain-bound.
  Future<BigInt> getErc20TotalSupply(String contractAddress) async {
    final normalized = TokenInfo.normalizeContractAddress(contractAddress);
    final erc20 = _erc20Contract(normalized);
    return _executeReadWithFallback((web3) async {
      if (await web3.getChainId() != BigInt.from(AppConfig.current.chainId)) {
        throw StateError('Wrong chain for ERC-20 total supply');
      }
      final result = await web3.call(
        contract: erc20,
        function: erc20.function('totalSupply'),
        params: const [],
      );
      if (result.length != 1 ||
          (result.first is! BigInt && result.first is! int)) {
        throw const FormatException('Malformed ERC-20 total supply');
      }
      final raw = result.first;
      final supply = raw is BigInt ? raw : BigInt.from(raw as int);
      if (supply <= BigInt.zero || supply >= (BigInt.one << 256)) {
        throw const FormatException('Invalid ERC-20 total supply');
      }
      return supply;
    });
  }

  Future<TokenInfo> loadTokenMetadata(String contractAddress) async {
    final contract = _erc20Contract(contractAddress);

    return _executeReadWithFallback((web3) async {
      final nameFn = contract.function('name');
      final symbolFn = contract.function('symbol');
      final decimalsFn = contract.function('decimals');

      String name = '';
      String symbol = '';
      int decimals = 18;

      try {
        final nameRes = await web3.call(
          contract: contract,
          function: nameFn,
          params: const [],
        );
        name = (nameRes.first as String).trim();
      } catch (_) {
        name = 'Unknown Token';
      }

      try {
        final symbolRes = await web3.call(
          contract: contract,
          function: symbolFn,
          params: const [],
        );
        symbol = (symbolRes.first as String).trim();
      } catch (_) {
        symbol = 'TOKEN';
      }

      try {
        final decimalsRes = await web3.call(
          contract: contract,
          function: decimalsFn,
          params: const [],
        );
        final raw = decimalsRes.first;
        if (raw is int) {
          decimals = raw;
        } else if (raw is BigInt) {
          decimals = raw.toInt();
        }
      } catch (_) {
        decimals = 18;
      }

      return TokenInfo(
        contractAddress: EthereumAddress.fromHex(contractAddress).hexEip55,
        name: name.isEmpty ? 'Unknown Token' : name,
        symbol: symbol.isEmpty ? 'TOKEN' : symbol,
        decimals: decimals,
      );
    });
  }

  Future<BigInt> getErc20Balance(String contractAddress) async {
    final owner = await getCurrentAddress();
    final contract = _erc20Contract(contractAddress);
    final fn = contract.function('balanceOf');

    return _executeReadWithFallback((web3) async {
      final result = await web3.call(
        contract: contract,
        function: fn,
        params: [owner],
      );

      return result.first as BigInt;
    });
  }

  Future<BigInt> estimateGasForErc20Transfer({
    required String contractAddress,
    required String toAddress,
    required BigInt amountRaw,
  }) async {
    final sender = await getCurrentAddress();
    final contract = _erc20Contract(contractAddress);
    final fn = contract.function('transfer');
    final data = fn.encodeCall([EthereumAddress.fromHex(toAddress), amountRaw]);

    return _executeReadWithFallback((web3) async {
      return web3.estimateGas(
        sender: sender,
        to: EthereumAddress.fromHex(contractAddress),
        data: data,
      );
    });
  }

  Future<TransactionSendResult> sendErc20Transaction({
    required String contractAddress,
    required String toAddress,
    required BigInt amountRaw,
  }) async {
    final credentials = await getCredentials();
    final contract = _erc20Contract(contractAddress);
    final fn = contract.function('transfer');

    return _executeWriteOnActiveRpc((web3) async {
      final txHash = await web3.sendTransaction(
        credentials,
        Transaction.callContract(
          contract: contract,
          function: fn,
          parameters: [EthereumAddress.fromHex(toAddress), amountRaw],
        ),
        chainId: AppConfig.current.chainId,
        fetchChainIdFromNetworkId: false,
      );

      final receipt = await waitForReceipt(txHash);

      return TransactionSendResult(txHash: txHash, confirmed: receipt == true);
    });
  }

  /// Read-only owner-scoped balances, not distributor balances or a quote.
  /// Pin both reads to one endpoint and reject the wrong chain.
  Future<FaucetFundingOwnerBalances> readFaucetFundingOwnerBalances({
    required String owner,
    required String contractAddress,
  }) async {
    if (!validOwnerAddress(owner) || !validOwnerAddress(contractAddress)) {
      throw ArgumentError('Invalid funding balance scope');
    }
    final address = EthereumAddress.fromHex(owner);
    final contract = _erc20Contract(contractAddress);
    return _executeReadWithFallback((web3) async {
      if (await web3.getChainId() != BigInt.from(AppConfig.current.chainId)) {
        throw StateError('Wrong chain for funding balances');
      }
      final native = (await web3.getBalance(address)).getInWei;
      final token = await web3.call(
        contract: contract,
        function: contract.function('balanceOf'),
        params: [address],
      );
      final raw = token.single as BigInt;
      if (native < BigInt.zero || raw < BigInt.zero || raw.bitLength > 256) {
        throw StateError('Invalid funding balance');
      }
      return FaucetFundingOwnerBalances(
        nativeWei: native,
        tokenWei: raw,
        contractAddress: contractAddress,
      );
    });
  }

  /// Estimate a direct funding transfer and check owner balances, on a single
  /// chain-verified read endpoint. Does not sign or broadcast.
  Future<FaucetFundingQuote> quoteFaucetFunding({
    required String owner,
    required FaucetDepositPolicy policy,
    required String asset,
    required BigInt amountWei,
  }) async {
    final active = await getCurrentAddress();
    if (!validOwnerAddress(owner) ||
        active.hex.toLowerCase() != owner.toLowerCase() ||
        amountWei <= BigInt.zero ||
        amountWei.bitLength > 256) {
      throw StateError('Invalid funding quote scope');
    }
    void checkPolicy() => policy.requireScope(
      chain: AppConfig.current.chainId,
      campaign: policy.campaignId,
      token: policy.tokenId,
      contract: policy.tokenContract,
      now: DateTime.now().toUtc(),
      asset: asset,
    );
    checkPolicy();
    final recipient = EthereumAddress.fromHex(policy.recipientFor(asset));
    if (recipient == active) throw StateError('Funding receiver equals owner');
    final quote = await _executeReadWithFallback((web3) async {
      if (await web3.getChainId() != BigInt.from(AppConfig.current.chainId)) {
        throw StateError('Wrong chain for funding quote');
      }
      final nativeBalance = (await web3.getBalance(active)).getInWei;
      final BigInt gas;
      if (asset == 'erc20') {
        final contract = _erc20Contract(policy.tokenContract);
        final balance = await web3.call(
          contract: contract,
          function: contract.function('balanceOf'),
          params: [active],
        );
        if ((balance.single as BigInt) < amountWei) {
          throw StateError('Insufficient owner token balance');
        }
        gas = await web3.estimateGas(
          sender: active,
          to: contract.address,
          data: contract.function('transfer').encodeCall([
            recipient,
            amountWei,
          ]),
        );
      } else {
        gas = await web3.estimateGas(
          sender: active,
          to: recipient,
          value: EtherAmount.inWei(amountWei),
        );
      }
      final price = (await web3.getGasPrice()).getInWei;
      if (gas <= BigInt.zero ||
          gas > BigInt.from(8000000) ||
          price <= BigInt.zero ||
          nativeBalance <
              gas * price + (asset == 'scv' ? amountWei : BigInt.zero)) {
        throw StateError('Insufficient native balance or invalid gas quote');
      }
      return FaucetFundingQuote(
        owner: owner,
        asset: asset,
        recipient: recipient.hex,
        amountWei: amountWei,
        gasLimit: gas,
        gasPriceWei: price,
        revision: policy.revision,
        expiresAtRaw: policy.expiresAtRaw,
      );
    });
    checkPolicy();
    if ((await getCurrentAddress()).hex.toLowerCase() != owner.toLowerCase()) {
      throw StateError('Owner changed during quote');
    }
    return quote;
  }

  /// Sign exactly the reviewed transfer and submit at most once on a single
  /// chain-checked RPC. Acknowledged persistent hash MUST precede any write.
  /// No automatic retry, replacement, rebroadcast or receipt polling.
  Future<String> broadcastFaucetFunding({
    required FaucetFundingTransferIntent intent,
    required Future<FaucetDepositPolicy> Function() renewPolicy,
    required Future<void> Function(FaucetFundingTransferRecord) onSignedReady,
    required void Function() assertCurrent,
  }) async {
    if (!faucetFundingTransferEnabled ||
        AppConfig.current.chainId != 1987374788 ||
        intent.chainId != AppConfig.current.chainId ||
        _fundingTransferInFlight ||
        _writeInFlight ||
        _contractDeploymentInFlight) {
      throw StateError(
        'Funding broadcast is unavailable or another write is in flight',
      );
    }
    _fundingTransferInFlight = true;
    try {
      final q = intent.quote;
      final sender = EthereumAddress.fromHex(q.owner);
      final receiver = EthereumAddress.fromHex(q.recipient);
      final contract = _erc20Contract(intent.contractAddress);
      final isToken = q.asset == 'erc20';
      final data =
          isToken
              ? contract.function('transfer').encodeCall([
                receiver,
                q.amountWei,
              ])
              : Uint8List(0);
      final to = isToken ? contract.address : receiver;
      final value = EtherAmount.inWei(isToken ? BigInt.zero : q.amountWei);

      Future<void> checkAccount() async {
        final profile = await walletRepository.loadWalletProfile();
        if (profile == null ||
            profile.activeAccount.address.toLowerCase() !=
                q.owner.toLowerCase()) {
          throw StateError('Active owner changed before funding write');
        }
        assertCurrent();
      }

      intent.validate(DateTime.now().toUtc());
      assertCurrent();
      await _ensureHydrated();
      final rpcUrl = _activeRpcUrlSync();
      return await _executeWriteOnActiveRpc((web3) async {
        Future<void> checkChainAndAccount() async {
          if (_activeRpcUrlSync() != rpcUrl ||
              await web3.getChainId() != BigInt.from(intent.chainId)) {
            throw StateError('Funding RPC or chain changed');
          }
          await checkAccount();
        }

        Future<int> checkNonce() async {
          final pending = await web3.getTransactionCount(
            sender,
            atBlock: const BlockNum.pending(),
          );
          final latest = await web3.getTransactionCount(sender);
          if (pending < 0 || pending != latest) {
            throw StateError(
              'Pending owner transactions must be reconciled first',
            );
          }
          return pending;
        }

        Future<void> checkFundsAndFee() async {
          final price = (await web3.getGasPrice()).getInWei;
          if (price <= BigInt.zero ||
              price > q.gasPriceWei ||
              (await web3.getBalance(sender)).getInWei <
                  q.feeWei + value.getInWei) {
            throw StateError(
              'Funding fee or native balance changed; review again',
            );
          }
          if (isToken) {
            final balance = await web3.call(
              contract: contract,
              function: contract.function('balanceOf'),
              params: [sender],
            );
            if ((balance.single as BigInt) < q.amountWei) {
              throw StateError('Insufficient ERC-20 funding balance');
            }
            // A token returning false is not a successful direct transfer.
            final result = await web3.call(
              sender: sender,
              contract: contract,
              function: contract.function('transfer'),
              params: [receiver, q.amountWei],
            );
            if (result.length != 1 || result.single != true) {
              throw StateError('ERC-20 transfer simulation did not succeed');
            }
          }
          final gas = await web3.estimateGas(
            sender: sender,
            to: to,
            value: value,
            data: data,
            gasPrice: EtherAmount.inWei(q.gasPriceWei),
          );
          if (gas <= BigInt.zero || gas > q.gasLimit) {
            throw StateError(
              'Funding gas limit changed; prepare another quote',
            );
          }
        }

        await checkChainAndAccount();
        final firstPolicy = await renewPolicy();
        intent.requireRenewedPolicy(firstPolicy, DateTime.now().toUtc());
        await checkFundsAndFee();
        final nonce = await checkNonce();
        final credentials =
            await walletRepository.credentialsForActiveAccount();
        if (credentials.address.hex.toLowerCase() != q.owner.toLowerCase()) {
          throw StateError('Funding signer differs from owner');
        }
        await checkChainAndAccount();
        intent.requireRenewedPolicy(firstPolicy, DateTime.now().toUtc());
        assertCurrent();
        final signed = await web3.signTransaction(
          credentials,
          Transaction(
            from: sender,
            to: to,
            value: value,
            data: data,
            nonce: nonce,
            gasPrice: EtherAmount.inWei(q.gasPriceWei),
            maxGas: q.gasLimit.toInt(),
          ),
          chainId: intent.chainId,
          fetchChainIdFromNetworkId: false,
        );
        final hash = '0x${bytesToHex(keccak256(signed))}';
        // Re-read authenticated instruction and exact funding shortfall AFTER
        // signing, BEFORE the journal and the only possible broadcast.
        final latestPolicy = await renewPolicy();
        intent.requireRenewedPolicy(latestPolicy, DateTime.now().toUtc());
        await checkFundsAndFee();
        await checkChainAndAccount();
        if (await checkNonce() != nonce) {
          throw StateError('Owner nonce changed before broadcast');
        }
        assertCurrent();
        final record = FaucetFundingTransferRecord.signed(
          intent,
          hash,
          nonce,
          latestPolicy,
        );
        await onSignedReady(record);
        // A storage/lock/account/nonce/policy failure here MUST NOT send.
        await checkChainAndAccount();
        if (await checkNonce() != nonce || _activeRpcUrlSync() != rpcUrl) {
          throw StateError('Owner nonce or RPC changed after journal write');
        }
        intent.requireRenewedPolicy(latestPolicy, DateTime.now().toUtc());
        assertCurrent();
        final returned = await web3.sendRawTransaction(signed);
        if (returned.toLowerCase() != hash.toLowerCase()) {
          throw StateError(
            'RPC returned a different hash; reconcile original hash',
          );
        }
        return hash;
      }, funding: true);
    } finally {
      _fundingTransferInFlight = false;
    }
  }

  /// Read an existing transfer from the chain. Never broadcasts, and never
  /// considers a decoded destination to be an authorized Faucet address.
  Future<FaucetFundingObservation> observeFaucetFundingTransfer({
    required FaucetFundingDepositRequest request,
    required String tokenId,
    required String contractAddress,
  }) async {
    request.validate();
    return _executeReadWithFallback((web3) async {
      final chain = await web3.getChainId();
      if (chain != BigInt.from(AppConfig.current.chainId)) {
        throw StateError('Wrong chain for funding evidence');
      }
      final tx = await web3.getTransactionByHash(request.txHash);
      final receipt = await web3.getTransactionReceipt(request.txHash);
      Map<String, dynamic>? block;
      var head = 0;
      if (receipt != null && receipt.blockNumber.useAbsolute) {
        block = await web3.makeRPCCall<Map<String, dynamic>>(
          'eth_getBlockByNumber',
          [receipt.blockNumber.toBlockParam(), false],
        );
        head = await web3.getBlockNumber();
      }
      return FaucetFundingObservation.inspect(
        chainId: chain.toInt(),
        tokenId: tokenId,
        request: request,
        contractAddress: contractAddress,
        transaction: tx,
        receipt: receipt,
        canonicalBlock: block,
        head: head,
      );
    });
  }

  /// Read-only contract creation estimate. Never calls a write RPC.
  /// The prepared creation payload must be supplied again, unchanged, to send.
  Future<ContractDeploymentQuote> quoteContractDeployment(
    Uint8List creationPayload,
  ) async {
    if (creationPayload.length < 100 || creationPayload.length > 130000) {
      throw const FormatException('Invalid contract creation payload size');
    }
    final from = await getCurrentAddress();
    final payloadHash = await Sha256().hash(creationPayload);
    final quote = await _executeReadWithFallback((web3) async {
      final chainId = await web3.getChainId();
      if (chainId != BigInt.from(AppConfig.current.chainId)) {
        throw StateError('RPC does not serve configured SCAVIUM chain');
      }
      final gas = await web3.estimateGas(sender: from, data: creationPayload);
      if (gas < BigInt.from(53000) || gas > BigInt.from(8000000)) {
        throw StateError('Contract gas estimate is outside safety limits');
      }
      final gasLimit =
          ((gas * BigInt.from(120)) ~/ BigInt.from(100) + BigInt.from(10000))
              .toInt();
      if (gasLimit > 10000000) {
        throw StateError('Contract gas limit exceeds safety limit');
      }
      final gasPrice = (await web3.getGasPrice()).getInWei;
      if (gasPrice <= BigInt.zero) {
        throw StateError('Invalid RPC gas price');
      }
      final maxFee = gasPrice * BigInt.from(gasLimit);
      final balance = (await web3.getBalance(from)).getInWei;
      if (balance < maxFee) {
        throw StateError('Insufficient SCV balance for maximum deployment fee');
      }
      final nonce = await web3.getTransactionCount(
        from,
        atBlock: const BlockNum.pending(),
      );
      return ContractDeploymentQuote(
        sender: from.hexEip55,
        rpcUrl: '', // The successful read endpoint is selected after fallback.
        chainId: chainId.toInt(),
        payloadSha256: bytesToHex(payloadHash.bytes),
        nonce: nonce,
        gasLimit: gasLimit,
        gasPriceWei: gasPrice,
        maximumFeeWei: maxFee,
        observedAtUtc: DateTime.now().toUtc(),
      );
    });
    return ContractDeploymentQuote(
      sender: quote.sender,
      rpcUrl: _activeRpcUrlSync(),
      chainId: quote.chainId,
      payloadSha256: quote.payloadSha256,
      nonce: quote.nonce,
      gasLimit: quote.gasLimit,
      gasPriceWei: quote.gasPriceWei,
      maximumFeeWei: quote.maximumFeeWei,
      observedAtUtc: quote.observedAtUtc,
    );
  }

  /// Signs and broadcasts exactly once; no failover/retry of a signed write.
  /// The canonical signed transaction hash MUST be durably acknowledged in
  /// the local journal before the sole network write. A timeout is ambiguous
  /// but can now be investigated by this known hash without sending again.
  Future<String> broadcastContractDeployment({
    required ContractDeploymentQuote quote,
    required Uint8List creationPayload,
    required Future<void> Function(String txHash) onSignedTransactionReady,
  }) async {
    if (_contractDeploymentInFlight || _fundingTransferInFlight) {
      throw StateError('Another contract deployment is in flight');
    }
    if (!quote.isFreshAt(DateTime.now().toUtc()) ||
        creationPayload.length < 100 ||
        creationPayload.length > 130000) {
      throw const ContractDeploymentNotSent();
    }
    final digest = await Sha256().hash(creationPayload);
    if (bytesToHex(digest.bytes) != quote.payloadSha256) {
      throw const ContractDeploymentNotSent();
    }
    _contractDeploymentInFlight = true;
    var broadcastStarted = false;
    try {
      await _ensureHydrated();
      if (_activeRpcUrlSync() != quote.rpcUrl) {
        throw StateError('RPC changed since preview');
      }
      final profile = await walletRepository.loadWalletProfile();
      if (profile == null ||
          profile.activeAccount.address.toLowerCase() !=
              quote.sender.toLowerCase()) {
        throw StateError('Active account changed since preview');
      }
      final credentials = await walletRepository.credentialsForActiveAccount();
      // EthPrivateKey.address is synchronous; extractAddress() is deprecated.
      // Keep the explicit signer/quote check before authorizing a CREATE write.
      final signer = credentials.address;
      if (signer.hex.toLowerCase() != quote.sender.toLowerCase()) {
        throw StateError('Signing credentials do not match preview account');
      }
      return await _executeWriteOnActiveRpc((web3) async {
        if (_activeRpcUrlSync() != quote.rpcUrl ||
            await web3.getChainId() != BigInt.from(quote.chainId)) {
          throw StateError('RPC or chain changed since preview');
        }
        final sender = EthereumAddress.fromHex(quote.sender);
        final pendingNonce = await web3.getTransactionCount(
          sender,
          atBlock: const BlockNum.pending(),
        );
        if (pendingNonce != quote.nonce) {
          throw StateError('Account nonce changed since preview');
        }
        if ((await web3.getBalance(sender)).getInWei < quote.maximumFeeWei) {
          throw StateError('SCV balance is below the quoted maximum fee');
        }
        // No address means CREATE, not a transfer. Sign exactly this
        // chain/nonce/gas/payload; never store the raw signed transaction.
        final signed = await web3.signTransaction(
          credentials,
          Transaction(
            from: sender,
            to: null,
            data: creationPayload,
            nonce: quote.nonce,
            gasPrice: EtherAmount.inWei(quote.gasPriceWei),
            maxGas: quote.gasLimit,
          ),
          chainId: quote.chainId,
          fetchChainIdFromNetworkId: false,
        );
        final predictedHash = '0x${bytesToHex(keccak256(signed))}';
        // If this acknowledgement fails, the transaction is NOT sent.
        await onSignedTransactionReady(predictedHash);
        broadcastStarted = true;
        final rpcHash = await web3.sendRawTransaction(signed);
        if (rpcHash.toLowerCase() != predictedHash.toLowerCase()) {
          // The node response contradicts the locally signed bytes.
          // Never replay to investigate: leave the signed hash for review.
          throw StateError('RPC returned an unexpected transaction hash');
        }
        return predictedHash;
      });
    } catch (_) {
      if (!broadcastStarted) {
        throw const ContractDeploymentNotSent();
      }
      rethrow;
    } finally {
      _contractDeploymentInFlight = false;
    }
  }

  /// Read-only signed CREATE transaction lookup. Receipt alone is insufficient
  /// to establish which payload/nonce/account actually created a contract.
  Future<TransactionInformation?> getDeploymentTransaction(
    String txHash,
  ) async {
    return _executeReadWithFallback((web3) async {
      if (await web3.getChainId() != BigInt.from(AppConfig.current.chainId)) {
        throw StateError('Wrong chain for deployment transaction');
      }
      return web3.getTransactionByHash(txHash);
    });
  }

  /// Receipt lookup for deployment acceptance: fail closed on wrong chain.
  Future<TransactionReceipt?> getDeploymentReceipt(String txHash) async {
    return _executeReadWithFallback((web3) async {
      if (await web3.getChainId() != BigInt.from(AppConfig.current.chainId)) {
        throw StateError('Wrong chain for deployment receipt');
      }
      return web3.getTransactionReceipt(txHash);
    });
  }

  Future<TransactionReceipt?> getReceipt(String txHash) async {
    return _executeReadWithFallback((web3) async {
      return web3.getTransactionReceipt(txHash);
    });
  }

  Future<bool?> waitForReceipt(
    String txHash, {
    int maxAttempts = 20,
    Duration delay = const Duration(seconds: 3),
  }) async {
    for (var i = 0; i < maxAttempts; i++) {
      try {
        final receipt = await getReceipt(txHash);
        if (receipt != null) {
          return receipt.status ?? true;
        }
      } catch (_) {}

      await Future<void>.delayed(delay);
    }

    return null;
  }

  String explorerAddressUrl(String address) {
    return '${AppConfig.current.addressExplorerPath}/$address';
  }

  String explorerTxUrl(String txHash) {
    return '${AppConfig.current.txExplorerPath}/$txHash';
  }

  Future<BigInt> getCurrentGasPriceWei() async {
    return _executeReadWithFallback((web3) async {
      final gasPrice = await web3.getGasPrice();
      return gasPrice.getInWei;
    });
  }

  Future<String> normalizeRpcError(Object error) async {
    final raw = error.toString();

    if (raw.contains('insufficient funds')) {
      return 'Fondos insuficientes para cubrir el monto y la comisión.';
    }

    if (raw.contains('nonce')) {
      return 'Problema de nonce al enviar la transacción.';
    }

    if (raw.contains('timeout')) {
      return 'Tiempo de espera agotado al comunicarse con el nodo RPC.';
    }

    if (raw.contains('SocketException')) {
      return 'No se pudo conectar al nodo RPC.';
    }

    if (raw.contains('HandshakeException')) {
      return 'No se pudo establecer una conexión segura con el nodo RPC.';
    }

    if (raw.contains('Invalid argument')) {
      return 'Argumentos inválidos al construir la transacción.';
    }

    return raw;
  }
}
