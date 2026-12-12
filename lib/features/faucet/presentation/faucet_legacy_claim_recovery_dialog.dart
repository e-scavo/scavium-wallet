import 'package:flutter/material.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_claim_journal.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_claim_review.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_models.dart';

/// Impl22 stored only a key and digest. Restore exact original metadata,
/// not the currently eligible campaign or a newly generated intent.
class FaucetLegacyClaimRecoveryDialog extends StatefulWidget {
  final FaucetClaimIntent saved;
  final String address;
  final int chainId;
  final String baseUrl;
  final FaucetToken? suggestedToken;
  final String suggestedCampaign;

  const FaucetLegacyClaimRecoveryDialog({
    super.key,
    required this.saved,
    required this.address,
    required this.chainId,
    required this.baseUrl,
    this.suggestedToken,
    this.suggestedCampaign = '',
  });

  @override
  State<FaucetLegacyClaimRecoveryDialog> createState() =>
      _FaucetLegacyClaimRecoveryDialogState();
}

class _FaucetLegacyClaimRecoveryDialogState
    extends State<FaucetLegacyClaimRecoveryDialog> {
  late final _id = TextEditingController(text: widget.suggestedToken?.id);
  late final _symbol = TextEditingController(
    text: widget.suggestedToken?.symbol,
  );
  late final _contract = TextEditingController(
    text: widget.suggestedToken?.address,
  );
  late final _amount = TextEditingController(
    text: widget.suggestedToken?.amountWei,
  );
  late final _decimals = TextEditingController(
    text: '${widget.suggestedToken?.decimals ?? 18}',
  );
  late final _campaign = TextEditingController(text: widget.suggestedCampaign);
  final _invitation = TextEditingController();
  final _fingerprint = TextEditingController();
  late String _type =
      widget.suggestedToken?.type.toLowerCase() == 'native'
          ? 'native'
          : 'erc20';
  bool _legacy = false;
  bool _signed = true;
  bool _mismatch = false;

  @override
  void dispose() {
    for (final c in [
      _id,
      _symbol,
      _contract,
      _amount,
      _decimals,
      _campaign,
      _invitation,
      _fingerprint,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _restore() {
    try {
      final token = FaucetToken(
        id: _id.text.trim(),
        symbol: _symbol.text.trim(),
        name: _symbol.text.trim(),
        type: _type,
        address: _contract.text.trim().isEmpty ? null : _contract.text.trim(),
        amountWei: _amount.text.trim(),
        decimals: int.parse(_decimals.text.trim()),
      );
      final review = FaucetClaimReview.validate(
        selection: _legacy ? legacyNativeClaimSelection : token.id,
        catalog: [token],
        address: widget.address,
        chainId: widget.chainId,
        campaignId: _campaign.text,
        nativeSymbol: token.symbol,
        nativeDecimals: token.decimals,
        defaultTokenId: _legacy ? token.id : null,
      );
      // The old digest distinguished null from empty optional values. Try
      // only those equivalent representations; never guess nonempty metadata.
      final invitations = [
        _invitation.text,
        if (_invitation.text.trim().isEmpty) null,
      ];
      final fingerprints = [
        _fingerprint.text,
        if (_fingerprint.text.trim().isEmpty) null,
      ];
      for (final invitation in invitations) {
        for (final fingerprint in fingerprints) {
          final reconstructed = FaucetClaimIntent.reviewed(
            review,
            review.request(
              idempotencyKey: widget.saved.key,
              admissionMode: _signed ? 'wallet_proof' : null,
              invitationCode: invitation,
              fingerprint: fingerprint,
            ),
            widget.baseUrl,
          );
          if (widget.saved.matches(reconstructed)) {
            Navigator.pop(context, widget.saved.withScope(reconstructed));
            return;
          }
        }
      }
    } catch (_) {
      // Do not display or log raw original metadata.
    }
    setState(() => _mismatch = true);
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    bool secret = false,
  }) => TextField(
    controller: controller,
    obscureText: secret,
    decoration: InputDecoration(labelText: label),
  );

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Restore original claim context'),
    content: SizedBox(
      width: 520,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'This older journal stores a key and digest only. Enter the exact originally reviewed details. Matching the saved digest enables a read-only lookup, never a new claim.',
            ),
            Text('Recipient: ${widget.address}\nChain: ${widget.chainId}'),
            _field(_id, 'Original token ID'),
            DropdownButton<String>(
              value: _type,
              items: const [
                DropdownMenuItem(value: 'erc20', child: Text('ERC-20')),
                DropdownMenuItem(value: 'native', child: Text('Native')),
              ],
              onChanged:
                  (v) => setState(() {
                    _type = v!;
                    if (_type != 'native') _legacy = false;
                  }),
            ),
            _field(_symbol, 'Original token symbol'),
            _field(_contract, 'Original token contract (blank for native)'),
            _field(_amount, 'Original amount in exact base units'),
            _field(_decimals, 'Original token decimals'),
            _field(_campaign, 'Original campaign ID'),
            _field(_invitation, 'Original invitation (if used)', secret: true),
            _field(
              _fingerprint,
              'Original fingerprint (if used)',
              secret: true,
            ),
            CheckboxListTile(
              value: _legacy,
              title: const Text(
                'Original selection used verified legacy native default',
              ),
              onChanged:
                  _type == 'native'
                      ? (v) => setState(() => _legacy = v!)
                      : null,
            ),
            CheckboxListTile(
              value: _signed,
              title: const Text('Original admission used signed wallet proof'),
              onChanged: (v) => setState(() => _signed = v!),
            ),
            if (_mismatch)
              const Text(
                'Original details do not match the saved journal. Recovery remains blocked; no request was sent.',
              ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: _restore,
        child: const Text('Verify saved context and look up result'),
      ),
    ],
  );
}
