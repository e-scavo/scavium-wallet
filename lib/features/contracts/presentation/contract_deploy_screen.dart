import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:scavium_wallet/shared/widgets/exact_asset_amount.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scavium_wallet/core/config/app_config.dart';
import 'package:scavium_wallet/core/security/native_file_dialog_guard.dart';
import 'package:scavium_wallet/core/utils/evm_format.dart';
import 'package:scavium_wallet/features/assets/domain/token_info.dart';
import 'package:scavium_wallet/features/blockchain/data/scavium_rpc_service.dart';
import 'package:scavium_wallet/features/contracts/application/contract_deployment_coordinator.dart';
import 'package:scavium_wallet/features/contracts/data/contract_deployment_repository.dart';
import 'package:scavium_wallet/features/contracts/domain/contract_deployment_quote.dart';
import 'package:scavium_wallet/features/contracts/domain/contract_create_address.dart';
import 'package:scavium_wallet/features/contracts/domain/contract_deployment_record.dart';
import 'package:scavium_wallet/features/contracts/application/confirmed_deployment_tracker.dart';
import 'package:scavium_wallet/features/contracts/domain/erc20_deployment_artifact.dart';
import 'package:scavium_wallet/features/wallet/application/wallet_controller.dart';

/// Explicit, human-confirmed contract deployment. Never imports secrets or
/// accepts an arbitrary backend instruction to deploy a contract.
class ContractDeployScreen extends ConsumerStatefulWidget {
  final String account;
  final ValueChanged<String> onRegisterContract;

  const ContractDeployScreen({
    super.key,
    required this.account,
    required this.onRegisterContract,
  });

  @override
  ConsumerState<ContractDeployScreen> createState() =>
      _ContractDeployScreenState();
}

class _ContractDeployScreenState extends ConsumerState<ContractDeployScreen> {
  final _name = TextEditingController();
  final _symbol = TextEditingController();
  final _decimals = TextEditingController(text: '18');
  final _supply = TextEditingController();
  Erc20DeploymentArtifact? _artifact;
  ContractDeploymentQuote? _quote;
  bool _understood = false;
  bool _busy = false;
  String? _message;
  List<ContractDeploymentRecord> _journal = const [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadJournal());
  }

  @override
  void dispose() {
    _name.dispose();
    _symbol.dispose();
    _decimals.dispose();
    _supply.dispose();
    super.dispose();
  }

  void _invalidateQuote() {
    if (_quote != null) setState(() => _quote = null);
  }

  bool get _accountMatches {
    final active =
        ref.read(walletControllerProvider).valueOrNull?.activeAccount.address;
    return active != null &&
        TokenInfo.normalizeContractAddress(active) ==
            TokenInfo.normalizeContractAddress(widget.account);
  }

  void _status(String message) {
    if (mounted) setState(() => _message = message);
  }

  Future<void> _loadJournal() async {
    try {
      final rows = await ref
          .read(contractDeploymentRepositoryProvider)
          .listFor(widget.account);
      if (mounted) setState(() => _journal = rows);
    } catch (_) {
      if (mounted) {
        setState(() {
          final prior = _message;
          const detail =
              'The local deployment journal is unavailable. '
              'Nothing was overwritten.';
          _message = prior == null ? detail : '$prior\n$detail';
        });
      }
    }
  }

  Future<void> _loadArtifact() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final files = await ref
          .read(nativeFileDialogGuardProvider)
          .runDialog(
            () => FilePicker.platform.pickFiles(
              type: FileType.custom,
              allowedExtensions: const ['json'],
              withData: true,
            ),
          );
      if (!mounted || files == null) return;
      if (files.files.length != 1 || files.files.single.bytes == null) {
        _status('Choose one small, locally compiled JSON artifact.');
        return;
      }
      final selected = await Erc20DeploymentArtifact.parse(
        Uint8List.fromList(files.files.single.bytes!),
      );
      if (!mounted) return;
      setState(() {
        _artifact = selected;
        _quote = null;
        _understood = false;
        _message =
            'Artifact loaded. Its checksum is internally consistent, '
            'but this does NOT prove compilation from the included Solidity source.';
      });
    } catch (_) {
      _status(
        'Invalid template artifact. Compile the included contract with trusted solc 0.8.30.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  FixedSupplyTokenDraft _draft() => FixedSupplyTokenDraft(
    name: _name.text,
    symbol: _symbol.text,
    decimals: int.parse(_decimals.text.trim()),
    wholeSupply: BigInt.parse(_supply.text.trim()),
  );

  Future<void> _prepare() async {
    if (_busy || _artifact == null) return;
    setState(() {
      _busy = true;
      _quote = null;
    });
    try {
      if (!_accountMatches) throw StateError('Account changed');
      final existing = await ref
          .read(contractDeploymentRepositoryProvider)
          .listFor(widget.account);
      if (existing.any((row) => row.unresolved)) {
        throw StateError('Unresolved prior deployment');
      }
      final draft = _draft();
      final payload = draft.constructorPayload(_artifact!);
      final quote = await ref
          .read(contractDeploymentCoordinatorProvider)
          .quote(payload);
      if (!mounted ||
          !_accountMatches ||
          quote.sender.toLowerCase() != widget.account.toLowerCase()) {
        throw StateError('Account changed while preparing');
      }
      setState(() {
        _quote = quote;
        _message =
            'Preview valid for 90 seconds. Review the fee and exact account.';
      });
    } catch (_) {
      _status(
        'Could not prepare deployment. Check parameters, account, RPC, gas and journal state.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _send() async {
    final quote = _quote;
    final artifact = _artifact;
    if (_busy || quote == null || artifact == null || !_understood) return;
    if (!quote.isFreshAt(DateTime.now().toUtc()) || !_accountMatches) {
      _invalidateQuote();
      _status('Preview expired or account changed. Prepare it again.');
      return;
    }
    final approved = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Deploy ERC-20 contract on SCAVIUM Testnet?'),
            content: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  SelectableText(
                    'From: ${quote.sender}\nChain ID: ${quote.chainId}\n'
                    'Nonce: ${quote.nonce}\n'
                    'Predicted CREATE address: ${ContractCreateAddress.fromSenderAndNonce(quote.sender, quote.nonce)}\n'
                    'Gas limit: ${quote.gasLimit}',
                  ),
                  ExactAssetAmount(
                    prefix: 'Maximum network fee: ',
                    units: quote.maximumFeeWei,
                    decimals: 18,
                    symbol: 'SCV',
                    selectable: true,
                  ),
                  SelectableText(
                    'Maximum network fee (wei): ${quote.maximumFeeWei}\n'
                    'Creation payload SHA256: ${quote.payloadSha256}\n\n'
                    'This is a REAL on-chain transaction with non-refundable fees. '
                    'The artifact origin was NOT independently proven by the Wallet. '
                    'No Faucet registration or curation will occur automatically.',
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Sign and broadcast once'),
              ),
            ],
          ),
    );
    if (approved != true || !mounted || !_accountMatches) return;
    setState(() => _busy = true);
    try {
      final deployed = await ref
          .read(contractDeploymentCoordinatorProvider)
          .deploy(
            artifact: artifact,
            token: _draft(),
            quote: quote,
            expectedAccount: widget.account,
          );
      _status(
        'Broadcast submitted: ${deployed.txHash}. It is NOT confirmed yet.',
      );
    } on ContractDeploymentNotSent {
      _status(
        'No contract transaction was sent. Prepare a new estimate before retrying.',
      );
    } on DeploymentAfterBroadcastError catch (error) {
      _status(
        'Transaction may be on-chain, but the local journal write failed. '
        'SAVE THIS TX HASH: ${error.txHash}. Do NOT retry.',
      );
    } catch (_) {
      _status(
        'Deployment outcome is uncertain. Check the transaction hash in the '
        'local journal; investigate using receipt lookup, never auto-retry.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _quote = null;
        });
        await _loadJournal();
      }
    }
  }

  Future<void> _trackConfirmed(ContractDeploymentRecord record) async {
    try {
      final added = await ref
          .read(confirmedDeploymentTrackerProvider)
          .sync(record);
      _status(
        added
            ? 'Deployed contract verified on-chain and saved in My contracts. Faucet registration is separate.'
            : 'Deployed contract verified on-chain. An existing My contracts entry was preserved.',
      );
    } catch (_) {
      _status(
        'Deployment remains confirmed, but local My contracts tracking could not be updated. Retry tracking or inspect manually; never redeploy for this.',
      );
    }
  }

  Future<void> _reconcile(ContractDeploymentRecord record) async {
    if (_busy || record.txHash == null) return;
    setState(() => _busy = true);
    try {
      final checked = await ref
          .read(contractDeploymentCoordinatorProvider)
          .reconcile(record);
      if (!mounted) return;
      if (checked.isConfirmed) {
        await _trackConfirmed(checked);
      } else {
        _status(
          'Current state: ${checked.state}. No new transaction was submitted.',
        );
      }
      await _loadJournal();
    } catch (_) {
      _status(
        'Could not check the receipt and contract. Existing journal record remains unchanged.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Deploy an ERC-20 token')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'SCAVIUM Testnet · chain ${AppConfig.current.chainId}',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        SelectableText('Signing account: ${widget.account}'),
        const SizedBox(height: 12),
        const Text(
          'Fixed-supply ERC-20 template: no future mint, no proxy, '
          'no blacklist, no trading fees. The initial supply is assigned to the deployer. '
          'Ownership only supports verification and transfer of authority.',
        ),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: _busy ? null : _loadArtifact,
          child: Text(
            _artifact == null
                ? 'Load locally compiled contract JSON'
                : 'Replace contract artifact',
          ),
        ),
        if (_artifact != null)
          SelectableText(
            'Creation bytecode SHA256: ${_artifact!.bytecodeSha256}',
          ),
        const SizedBox(height: 12),
        TextField(
          controller: _name,
          maxLength: 64,
          enabled: !_busy,
          onChanged: (_) => _invalidateQuote(),
          decoration: const InputDecoration(labelText: 'Token name'),
        ),
        TextField(
          controller: _symbol,
          maxLength: 16,
          enabled: !_busy,
          onChanged: (_) => _invalidateQuote(),
          decoration: const InputDecoration(labelText: 'Token symbol'),
        ),
        TextField(
          controller: _decimals,
          enabled: !_busy,
          keyboardType: TextInputType.number,
          onChanged: (_) => _invalidateQuote(),
          decoration: const InputDecoration(labelText: 'Decimals (0–18)'),
        ),
        TextField(
          controller: _supply,
          enabled: !_busy,
          maxLength: 77,
          keyboardType: TextInputType.number,
          onChanged: (_) => _invalidateQuote(),
          decoration: const InputDecoration(
            labelText: 'Whole-token initial supply (integer)',
          ),
        ),
        const SizedBox(height: 8),
        CheckboxListTile(
          value: _understood,
          onChanged:
              _busy
                  ? null
                  : (value) => setState(() => _understood = value ?? false),
          contentPadding: EdgeInsets.zero,
          title: const Text(
            'I independently trust/reproduced this compiler artifact, '
            'understand real network fees, and have a recovery backup.',
          ),
        ),
        OutlinedButton(
          onPressed: _busy || _artifact == null ? null : _prepare,
          child: Text(_busy ? 'Processing…' : 'Estimate gas and preview'),
        ),
        if (_quote != null) ...[
          const SizedBox(height: 8),
          SelectableText(
            'RPC: ${_quote!.rpcUrl}\nNonce: ${_quote!.nonce}\n'
            'Gas limit: ${_quote!.gasLimit}\n'
            'Gas price (wei): ${_quote!.gasPriceWei}\n'
            'Maximum fee: ${EvmFormat.formatUnits(_quote!.maximumFeeWei, 18, maxFractionDigits: 18)} SCV\n'
            'Maximum fee (wei): ${_quote!.maximumFeeWei}',
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: _busy || !_understood ? null : _send,
            child: const Text('Review, sign and deploy once'),
          ),
        ],
        if (_message != null) ...[
          const SizedBox(height: 16),
          SelectableText(_message!),
        ],
        const Divider(height: 32),
        Row(
          children: [
            Expanded(
              child: Text(
                'Deployment journal',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            TextButton(
              onPressed: _busy ? null : _loadJournal,
              child: const Text('Refresh'),
            ),
          ],
        ),
        const Text(
          'The signed transaction hash is saved before broadcasting. '
          'If the RPC times out, use Check receipt and contract to investigate '
          'the known hash. Unresolved or review-required attempts block new '
          'deployments; NEVER retry them automatically.',
        ),
        if (_journal.isEmpty) const Text('No recorded deployments.'),
        for (final record in _journal)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${record.name} (${record.symbol}) · ${record.state}'),
                  Text(
                    'Nonce: ${record.nonce} · ${record.createdAtUtc.toIso8601String()}',
                  ),
                  if (record.txHash != null)
                    SelectableText('Tx: ${record.txHash}'),
                  if (record.contractAddress != null)
                    SelectableText('Contract: ${record.contractAddress}'),
                  Wrap(
                    spacing: 8,
                    children: [
                      if (record.txHash != null &&
                          !record.isConfirmed &&
                          record.state != 'reverted' &&
                          record.state != 'not_sent')
                        OutlinedButton(
                          onPressed: _busy ? null : () => _reconcile(record),
                          child: const Text('Check receipt and contract'),
                        ),
                      if (record.isConfirmed)
                        OutlinedButton(
                          onPressed:
                              _busy ? null : () => _trackConfirmed(record),
                          child: const Text('Save to My contracts'),
                        ),
                      if (record.isConfirmed)
                        TextButton(
                          onPressed:
                              _busy
                                  ? null
                                  : () {
                                    widget.onRegisterContract(
                                      record.contractAddress!,
                                    );
                                    Navigator.of(context).pop();
                                  },
                          child: const Text('Register in Faucet'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}
