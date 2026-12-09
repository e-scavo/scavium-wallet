#!/usr/bin/env python3
"""Static source/fixture contract checks for impl16.3 exact campaign budgets."""
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[1]
model = (ROOT / 'lib/features/faucet/domain/faucet_owner_models.dart').read_text(encoding='utf-8')
ui = (ROOT / 'lib/features/faucet/presentation/faucet_owner_screen.dart').read_text(encoding='utf-8')
tests = (ROOT / 'test/features/faucet/faucet_campaign_exact_budget_test.dart').read_text(encoding='utf-8')
fn = model.split('String? _exactWei(', 1)[-1].split('\nclass FaucetOwnerTokenRegistrationRequest', 1)[0]
checks = {
  'web-platform-gate': 'show kIsWeb' in model and 'kIsWeb && value > maxJsSafeInteger' in fn,
  'safe-web-numeric-threshold': '9007199254740991' in fn,
  'native-exact-integer-serialization': 'value is int' in fn and 'value.toString()' in fn,
  'string-exactness-retained': 'value is String' in fn and 'validOwnerWei(value)' in fn,
  'no-double-conversion': 'double' not in fn.split('return null; // Never', 1)[0] and 'value.toDouble()' not in fn,
  'invalid-budgets-fail-closed': 'return validOwnerWei(decimal) ? decimal : null;' in fn,
  'edit-uses-validated-exact-value': "_budget.text = item.budgetWei ?? '';" in ui,
  'edit-requires-valid-budget': "validOwnerWei(v ?? '')" in ui,
  'no-change-to-campaign-wire-format': "'budget_wei': budgetWei.trim()," in model,
  'native-real-response-fixture': "_campaign(2000000000000000000)" in tests,
  'web-fail-closed-test': "kIsWeb ? null : '2000000000000000000'" in tests,
  'floating-point-negative-test': '_campaign(2.0e18)' in tests,
  'negative-and-missing-tests': "_campaign(-3)" in tests and "_campaign(null)" in tests,
  'safe-ints-test': "_campaign(2000000)" in tests,
  'historical-audit-preserved': (ROOT / 'tool/verify_phase10_impl16_2_contract.py').exists(),
  'handoff-present': (ROOT / 'docs/phase10_impl16_3_handoff.md').exists(),
  'agent-step-present': (ROOT / '.agent/step10.16.3.md').exists(),
}
for name, passed in checks.items():
  print(('PASS' if passed else 'FAIL') + ': ' + name)
print(f'impl16.3 checks: {sum(checks.values())}/{len(checks)} PASS')
sys.exit(0 if all(checks.values()) else 1)
