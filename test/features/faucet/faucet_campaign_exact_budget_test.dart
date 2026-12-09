import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_test/flutter_test.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_models.dart';

Map<String, dynamic> _campaign(Object? budget) => <String, dynamic>{
  'ID': 'sctest1-pilot-1',
  'Name': 'SCTEST1 - Campaña piloto 01',
  'TokenID': 'sctest1',
  'Scope': 'public',
  'BudgetWei': budget,
  'Enabled': false,
  'OwnerAddress': '0x22d35d752a4204cc58e3fa93e944a8cced35c310',
  'StartsAt': null,
  'EndsAt': null,
  'UpdatedAt': '2026-12-09T18:58:11.162215518Z',
};

void main() {
  test('native JSON integer 2 SCTEST1 is exact; Web fails closed', () {
    final result = FaucetOwnerCampaign.fromJson(
      jsonDecode(jsonEncode(_campaign(2000000000000000000)))
          as Map<String, dynamic>,
    );
    expect(result.id, 'sctest1-pilot-1');
    expect(result.budgetWei, kIsWeb ? null : '2000000000000000000');
  });

  test('decimal-string budgets remain exact across platforms', () {
    final campaign = FaucetOwnerCampaign.fromJson(
      _campaign('2000000000000000000'),
    );
    expect(campaign.budgetWei, '2000000000000000000');
  });

  test('safe JSON integers parse exactly on native and Web', () {
    final campaign = FaucetOwnerCampaign.fromJson(_campaign(2000000));
    expect(campaign.budgetWei, '2000000');
  });

  test('floats must never be rounded into a budget', () {
    final campaign = FaucetOwnerCampaign.fromJson(_campaign(2.0e18));
    expect(campaign.budgetWei, isNull);
  });

  test('invalid, negative and missing budget do not prefill', () {
    expect(FaucetOwnerCampaign.fromJson(_campaign(-3)).budgetWei, isNull);
    expect(FaucetOwnerCampaign.fromJson(_campaign(null)).budgetWei, isNull);
    expect(FaucetOwnerCampaign.fromJson(_campaign('2e18')).budgetWei, isNull);
  });

  test('non-quoted large JSON number does not bypass Web safety', () {
    final campaign = FaucetOwnerCampaign.fromJson(_campaign(9007199254740992));
    expect(campaign.budgetWei, kIsWeb ? null : '9007199254740992');
  });
}
