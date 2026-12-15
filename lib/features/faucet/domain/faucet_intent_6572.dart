import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_models.dart';

// Contract 6572 r2. No JSON serialization, floating point or Unicode
// normalization participates in the signed bytes.
Never invalid6572() =>
    throw const FormatException('Invalid 6572 owner contract');
Map<String, dynamic> object6572(Object? value) =>
    value is Map<String, dynamic> ? value : invalid6572();
String text6572(Map<String, dynamic> map, String key) =>
    map[key] is String ? map[key] as String : invalid6572();
bool bool6572(Map<String, dynamic> map, String key) =>
    map[key] is bool ? map[key] as bool : invalid6572();
final id6572 = RegExp(r'^[A-Za-z0-9][A-Za-z0-9_.-]{0,95}$');
final key6572 = RegExp(
  r'^(?:[A-Za-z0-9][A-Za-z0-9._~-]{0,127}|deposit:0x[0-9a-f]{64})$',
);
final version6572 = RegExp(r'^sha256:[0-9a-f]{64}$');
final digest6572 = RegExp(r'^[0-9a-f]{64}$');
final policyId6572 = RegExp(r'^pol_[0-9a-f]{32}$');
final hash6572 = RegExp(r'^0x[0-9a-f]{64}$');
final address6572 = RegExp(r'^0x[0-9a-f]{40}$');
final decimal6572 = RegExp(r'^(0|[1-9][0-9]*)$');
String addressCanonical6572(String value) {
  final s = value.toLowerCase();
  if (!address6572.hasMatch(s) || s == '0x${'0' * 40}') invalid6572();
  return s;
}

BigInt uint6572(String value, {bool positive = false}) {
  if (!decimal6572.hasMatch(value) || value.length > 78) invalid6572();
  final n = BigInt.parse(value);
  if (n.bitLength > 256 || (positive && n == BigInt.zero)) invalid6572();
  return n;
}

// Check calendar and nanosecond spelling. Keep the original text for CAS.
BigInt nanos6572(String s) {
  if (!RegExp(
    r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d{0,8}[1-9])?Z$',
  ).hasMatch(s)) {
    invalid6572();
  }
  final dt = DateTime.tryParse(s);
  if (dt == null ||
      dt.toIso8601String().substring(0, 19) != s.substring(0, 19)) {
    invalid6572();
  }
  final second = DateTime.parse('${s.substring(0, 19)}Z');
  final frac = s.length == 20 ? '' : s.substring(20, s.length - 1);
  return BigInt.from(second.millisecondsSinceEpoch) * BigInt.from(1000000) +
      BigInt.parse(frac.padRight(9, '0'));
}

BigInt nowNanos6572(DateTime d) =>
    BigInt.from(d.microsecondsSinceEpoch) * BigInt.from(1000);
String audience6572(String raw) {
  final uri = Uri.tryParse(raw);
  if (uri == null ||
      uri.scheme != 'https' ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty ||
      uri.hasQuery ||
      uri.hasFragment ||
      (uri.path.isNotEmpty && uri.path != '/')) {
    invalid6572();
  }
  return uri.origin;
}

class OwnerContract6572 {
  static bool advertised(Map<String, dynamic> config, String base) {
    final raw = config['owner_economic_lifecycle'];
    if (raw is! Map<String, dynamic>) return false;
    return raw['enabled'] == true &&
        raw['version'] == '6572' &&
        raw['intent_proof'] == 'eip191-v1' &&
        raw['intent_encoding'] == 'SCAVIUM-INTENT-LP1' &&
        raw['operation_recovery'] == 'fenced-v1' &&
        raw['managed_deposit_policy'] == 'durable-v1' &&
        raw['intent_audience'] == audience6572(base);
  }
}

/// Private capability. Never interpret a missing/blocked capability as
/// managed permission, and never turn a managed resource into legacy.
class OwnerLifecycle6572 {
  final Map<String, dynamic> raw;
  OwnerLifecycle6572._(this.raw);
  static OwnerLifecycle6572? parse(Object? value) {
    if (value == null) return null;
    final map = object6572(value);
    final mode = text6572(map, 'mode');
    final state = text6572(map, 'state');
    if (map['version'] != '6572' ||
        !const {'managed', 'legacy', 'blocked'}.contains(mode)) {
      invalid6572();
    }
    text6572(map, 'reason');
    if (mode != 'managed') {
      if (state != mode ||
          map.keys.any(
            (k) => !const {'version', 'mode', 'state', 'reason'}.contains(k),
          )) {
        invalid6572();
      }
      return OwnerLifecycle6572._(Map.unmodifiable(map));
    }
    final campaign = map.containsKey('campaign_id');
    if (!(campaign
            ? const {
              'draft',
              'enabled',
              'owner_disabled',
              'admin_hold',
              'resume_required',
              'blocked',
            }
            : const {
              'preparation',
              'enabled',
              'owner_disabled',
              'admin_hold',
              'resume_required',
              'blocked',
            })
        .contains(state)) {
      invalid6572();
    }
    for (final k in [
      'resource_version',
      if (campaign) 'token_resource_version',
    ]) {
      if (!version6572.hasMatch(text6572(map, k))) invalid6572();
    }
    for (final k in [
      'registration_id',
      'token_id',
      if (campaign) 'campaign_id',
    ]) {
      if (!id6572.hasMatch(text6572(map, k))) invalid6572();
    }
    for (final k in ['owner_address', 'token_contract']) {
      addressCanonical6572(text6572(map, k));
    }
    if (map['token_type'] != 'erc20' ||
        map['decimals'] is! int ||
        (map['decimals'] as int) < 0 ||
        (map['decimals'] as int) > 255) {
      invalid6572();
    }
    uint6572(text6572(map, 'chain_id'), positive: true);
    uint6572(
      text6572(map, campaign ? 'per_claim_wei' : 'amount_wei'),
      positive: true,
    );
    uint6572(text6572(map, 'daily_budget_wei'));
    if (campaign) uint6572(text6572(map, 'budget_wei'));
    for (final k in [
      'distribution_enabled',
      'administrative_hold',
      'requires_reactivation',
      'can_request_enable',
      'can_request_disable',
      if (campaign) ...[
        'campaign_authorized',
        'campaign_enabled',
        'can_edit_draft',
        'can_fund',
      ] else ...[
        'distribution_authorized',
        'can_create_draft',
      ],
    ]) {
      bool6572(map, k);
    }
    if (map['administrative_hold'] == true &&
        (map['distribution_enabled'] == true ||
            map['can_request_enable'] == true ||
            map['can_fund'] == true ||
            map['can_create_draft'] == true ||
            map['can_edit_draft'] == true)) {
      // A campaign-local hold does not disable the parent token.
      if (!campaign ||
          map['campaign_enabled'] == true ||
          map['can_request_enable'] == true ||
          map['can_fund'] == true ||
          map['can_edit_draft'] == true) {
        invalid6572();
      }
    }
    if (campaign &&
        map['campaign_enabled'] == true &&
        (map['campaign_authorized'] != true ||
            map['distribution_enabled'] != true)) {
      invalid6572();
    }
    if (!campaign &&
        map['distribution_enabled'] == true &&
        map['distribution_authorized'] != true) {
      invalid6572();
    }
    return OwnerLifecycle6572._(Map.unmodifiable(map));
  }

  bool get managed => raw['mode'] == 'managed';
  bool get legacy => raw['mode'] == 'legacy';
  bool get campaign => raw.containsKey('campaign_id');
  String get state => text6572(raw, 'state');
  String get version => text6572(raw, 'resource_version');
  String get tokenId => text6572(raw, 'token_id');
  String get owner => addressCanonical6572(text6572(raw, 'owner_address'));
  String get contract => addressCanonical6572(text6572(raw, 'token_contract'));
  String get chain => text6572(raw, 'chain_id');
  int get decimals => raw['decimals'] as int;
  String get amount => text6572(raw, campaign ? 'per_claim_wei' : 'amount_wei');
  bool can(String flag) => managed && raw[flag] == true;
  void requireScope(
    String expectedOwner,
    int expectedChain,
    String expectedToken, {
    String? campaignId,
  }) {
    if (!managed ||
        owner != addressCanonical6572(expectedOwner) ||
        chain != '$expectedChain' ||
        tokenId != expectedToken ||
        (campaignId != null &&
            (!campaign || raw['campaign_id'] != campaignId))) {
      invalid6572();
    }
  }

  Map<String, String> get identity => {
    'chain_id': chain,
    'owner_address': owner,
    'token_id': tokenId,
    'registration_id': text6572(raw, 'registration_id'),
    'token_contract': contract,
    'token_type': 'erc20',
    'decimals': '$decimals',
    'amount_wei': amount,
    'daily_budget_wei': text6572(raw, 'daily_budget_wei'),
  };
  bool sameIdentity(OwnerLifecycle6572 other) =>
      managed &&
      other.managed &&
      identity.entries.every((e) => other.identity[e.key] == e.value);
}

class OwnerIntent6572 {
  static const protocol = 'scavium-faucet-owner-intent/6572';
  static const common = [
    'protocol',
    'audience',
    'chain_id',
    'owner_address',
    'operation',
    'resource_type',
    'resource_id',
    'request_key',
    'token_id',
    'registration_id',
    'token_contract',
    'token_type',
    'decimals',
    'amount_wei',
    'daily_budget_wei',
  ];
  static const extras = <String, List<String>>{
    'campaign_create': [
      'name',
      'scope',
      'budget_wei',
      'enabled',
      'starts_at',
      'ends_at',
      'expected_token_version',
    ],
    'campaign_update': [
      'name',
      'scope',
      'budget_wei',
      'enabled',
      'starts_at',
      'ends_at',
      'expected_updated_at',
      'expected_version',
      'expected_token_version',
    ],
    'campaign_disable': ['expected_version', 'expected_token_version'],
    'token_enable_verified': [
      'expected_version',
      'campaign_id',
      'expected_campaign_version',
    ],
    'campaign_enable_verified': ['expected_version', 'expected_token_version'],
    'token_disable': ['expected_version'],
    'funding_deposit': [
      'asset',
      'tx_hash',
      'origin_policy_id',
      'policy_id',
      'policy_revision',
      'policy_expires_at',
      'erc20_recipient',
      'scv_recipient',
      'min_canonical_confirmations',
    ],
  };
  final Map<String, String> fields;
  OwnerIntent6572(Map<String, String> input)
    : fields = Map.unmodifiable(input) {
    _validate();
  }
  factory OwnerIntent6572.fromJson(Object? raw) => OwnerIntent6572(
    object6572(raw).map((k, v) => MapEntry(k, v is String ? v : invalid6572())),
  );
  factory OwnerIntent6572.forResource({
    required String audience,
    required OwnerLifecycle6572 identity,
    required String operation,
    required String resourceId,
    required String requestKey,
    required Map<String, String> parameters,
  }) => OwnerIntent6572({
    ...identity.identity,
    'protocol': protocol,
    'audience': audience6572(audience),
    'operation': operation,
    'resource_type': operation.startsWith('token_') ? 'token' : 'campaign',
    'resource_id': resourceId,
    'request_key': requestKey,
    ...parameters,
  });
  String operator [](String key) => fields[key] ?? invalid6572();
  bool get deposit => this['operation'] == 'funding_deposit';
  void _validate() {
    final op = this['operation'];
    final additional = extras[op];
    if (additional == null ||
        fields.length != common.length + additional.length ||
        ![...common, ...additional].every(fields.containsKey)) {
      invalid6572();
    }
    if (this['protocol'] != protocol ||
        audience6572(this['audience']) != this['audience'] ||
        this['resource_type'] !=
            (op.startsWith('token_') ? 'token' : 'campaign') ||
        this['token_type'] != 'erc20' ||
        !key6572.hasMatch(this['request_key'])) {
      invalid6572();
    }
    if (this['resource_type'] == 'token' &&
        this['resource_id'] != this['token_id']) {
      invalid6572();
    }
    for (final key in [
      'resource_id',
      'token_id',
      'registration_id',
      if (fields.containsKey('campaign_id')) 'campaign_id',
    ]) {
      if (!id6572.hasMatch(this[key])) invalid6572();
    }
    for (final key in [
      'owner_address',
      'token_contract',
      if (deposit) ...['erc20_recipient', 'scv_recipient'],
    ]) {
      if (addressCanonical6572(this[key]) != this[key]) invalid6572();
    }
    for (final key in fields.keys.where(
      (k) => k.endsWith('_version') || k == 'policy_revision',
    )) {
      if (!version6572.hasMatch(this[key])) invalid6572();
    }
    for (final key in [
      'chain_id',
      'amount_wei',
      'daily_budget_wei',
      'decimals',
      if (fields.containsKey('budget_wei')) 'budget_wei',
    ]) {
      uint6572(
        this[key],
        positive: const {'chain_id', 'amount_wei', 'budget_wei'}.contains(key),
      );
    }
    if (uint6572(this['decimals']) > BigInt.from(255)) invalid6572();
    for (final entry in fields.entries) {
      final val = entry.value;
      if (val.runes.any(
            (r) =>
                r <= 31 ||
                (r >= 127 && r <= 159) ||
                (r >= 0xd800 && r <= 0xdfff),
          ) ||
          utf8.decode(utf8.encode(val)) != val) {
        invalid6572();
      }
    }
    if (fields.containsKey('name')) {
      final name = this['name'];
      final whitespace = RegExp(
        r'^[ \u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000]|[ \u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000]$',
      );
      if (name.isEmpty ||
          whitespace.hasMatch(name) ||
          !const {'public', 'invite', 'allowlist'}.contains(this['scope']) ||
          this['enabled'] != 'false') {
        invalid6572();
      }
      for (final key in ['starts_at', 'ends_at']) {
        if (this[key].isNotEmpty) nanos6572(this[key]);
      }
      if (this['starts_at'].isNotEmpty &&
          this['ends_at'].isNotEmpty &&
          nanos6572(this['starts_at']) >= nanos6572(this['ends_at'])) {
        invalid6572();
      }
    }
    if (fields.containsKey('expected_updated_at')) {
      nanos6572(this['expected_updated_at']);
    }
    if (deposit) {
      if (!hash6572.hasMatch(this['tx_hash']) ||
          this['request_key'] != 'deposit:${this['tx_hash']}' ||
          !const {'erc20', 'scv'}.contains(this['asset']) ||
          !policyId6572.hasMatch(this['origin_policy_id']) ||
          !policyId6572.hasMatch(this['policy_id']) ||
          uint6572(this['min_canonical_confirmations'], positive: true) >
              BigInt.parse('9007199254740991')) {
        invalid6572();
      }
      nanos6572(this['policy_expires_at']);
    } else if (this['request_key'].startsWith('deposit:')) {
      invalid6572();
    }
  }

  Uint8List bytes({bool request = false}) {
    final keys =
        (request && deposit
              ? [...common, 'asset', 'tx_hash', 'origin_policy_id']
              : fields.keys.toList())
          ..sort();
    final b = BytesBuilder();
    b.add(utf8.encode('SCAVIUM-FAUCET-INTENT-LP1\n'));
    for (final key in keys) {
      final v = utf8.encode(this[key]);
      b.add(utf8.encode('${utf8.encode(key).length}:$key${v.length}:'));
      b.add(v);
    }
    return b.toBytes();
  }

  Future<String> digest({bool request = false}) async =>
      (await Sha256().hash(
        bytes(request: request),
      )).bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  String get path {
    final id = this['resource_id'];
    switch (this['operation']) {
      case 'campaign_create':
        return '/api/v1/wallet/campaigns';
      case 'campaign_update':
        return '/api/v1/wallet/campaigns/$id';
      case 'campaign_disable':
        return '/api/v1/wallet/campaigns/$id/disable';
      case 'campaign_enable_verified':
        return '/api/v1/wallet/campaigns/$id/enable-verified';
      case 'token_enable_verified':
        return '/api/v1/wallet/tokens/$id/enable-verified';
      case 'token_disable':
        return '/api/v1/wallet/tokens/$id/disable';
      case 'funding_deposit':
        return '/api/v1/wallet/campaigns/$id/funding/deposits';
      default:
        invalid6572();
    }
  }

  Map<String, dynamic> body(FaucetWalletProof proof) {
    if (proof.walletAddress.toLowerCase() != this['owner_address'] ||
        !RegExp(r'^wch_int_[0-9a-f]{32}$').hasMatch(proof.challengeId) ||
        !RegExp(r'^0x[0-9a-fA-F]{130}$').hasMatch(proof.signature)) {
      invalid6572();
    }
    final op = this['operation'];
    return {
      'owner_address': this['owner_address'],
      'wallet_challenge_id': proof.challengeId,
      'wallet_signature': proof.signature,
      'request_key': this['request_key'],
      if (op == 'campaign_create' || op == 'campaign_update') ...{
        'id': this['resource_id'],
        'token_id': this['token_id'],
        'name': this['name'],
        'scope': this['scope'],
        'budget_wei': this['budget_wei'],
        'enabled': false,
        'starts_at': this['starts_at'],
        'ends_at': this['ends_at'],
      },
      for (final k in fields.keys.where(
        (k) => k.startsWith('expected_') || k == 'campaign_id',
      ))
        k: this[k],
      if (deposit)
        for (final k in [
          'asset',
          'tx_hash',
          'origin_policy_id',
          'policy_id',
          'policy_revision',
          'policy_expires_at',
        ])
          k: this[k],
    };
  }
}

class OwnerIntentChallenge6572 {
  final Map<String, dynamic> raw;
  final OwnerIntent6572 intent;
  OwnerIntentChallenge6572._(this.raw, this.intent);
  String get id => text6572(raw, 'challenge_id');
  String get message => text6572(raw, 'message');
  String get requestDigest => text6572(raw, 'request_sha256');
  String get intentDigest => text6572(raw, 'intent_sha256');
  BigInt get generation =>
      uint6572(text6572(raw, 'attempt_generation'), positive: true);
  bool get fenced => bool6572(raw, 'previous_generation_fenced');
  void requireFresh(DateTime now) {
    if (nanos6572(text6572(raw, 'expires_at')) <= nowNanos6572(now)) {
      invalid6572();
    }
  }

  static Future<OwnerIntentChallenge6572> verify(
    Map<String, dynamic> raw,
    OwnerIntent6572 expected, {
    required DateTime now,
    BigInt? previousGeneration,
  }) async {
    final echo = OwnerIntent6572.fromJson(raw['intent']);
    if (!expected.fields.entries.every((e) => echo.fields[e.key] == e.value) ||
        raw['proof_type'] != 'owner_intent_eip191_6572') {
      invalid6572();
    }
    final result = OwnerIntentChallenge6572._(Map.unmodifiable(raw), expected);
    if (!RegExp(r'^wch_int_[0-9a-f]{32}$').hasMatch(result.id) ||
        !digest6572.hasMatch(text6572(raw, 'nonce')) ||
        result.requestDigest != await expected.digest(request: true) ||
        result.intentDigest != await expected.digest()) {
      invalid6572();
    }
    if (previousGeneration != null) {
      if (result.generation <= previousGeneration || !result.fenced) {
        invalid6572();
      }
    } else if (result.generation != BigInt.one || result.fenced) {
      invalid6572();
    }
    final issued = nanos6572(text6572(raw, 'issued_at'));
    final expiry = nanos6572(text6572(raw, 'expires_at'));
    if (expiry <= issued ||
        expiry - issued > BigInt.from(120000000000) ||
        issued > nowNanos6572(now) + BigInt.from(5000000000) ||
        (expected.deposit &&
            expiry > nanos6572(expected['policy_expires_at']))) {
      invalid6572();
    }
    result.requireFresh(now);
    final lines = [
      'SCAVIUM Faucet owner intent v6572',
      'Audience: ${expected['audience']}',
      'Chain ID: ${expected['chain_id']}',
      'Owner: ${expected['owner_address']}',
      'Operation: ${expected['operation']}',
      'Resource: ${expected['resource_type']}:${expected['resource_id']}',
      'Request key: ${expected['request_key']}',
      'Request SHA256: ${result.requestDigest}',
      'Intent SHA256: ${result.intentDigest}',
      'Attempt: ${result.generation}',
      'Challenge ID: ${result.id}',
      'Nonce: ${raw['nonce']}',
      'Issued at: ${raw['issued_at']}',
      'Expires at: ${raw['expires_at']}',
    ];
    if (result.message != lines.join('\n')) invalid6572();
    return result;
  }
}
