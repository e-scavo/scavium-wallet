#!/usr/bin/env python3
"""Impl16.2 focused checks: historical diagnostic and formatting regression."""
from pathlib import Path
import importlib.util
import sys

ROOT = Path(__file__).resolve().parents[1]
VERIFY = ROOT / 'tool/verify_phase10_impl16_1_contract.py'
spec = importlib.util.spec_from_file_location('wallet_campaign_verifier', VERIFY)
assert spec and spec.loader
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)
old_checks = module.run_checks()
new_test = (ROOT / 'test/features/faucet/test_verify_impl16_1_structure.py').read_text(encoding='utf-8')
http_source = (ROOT / 'lib/features/faucet/data/faucet_client.dart').read_text(encoding='utf-8')
checks = {
    'historical-impl16-1': all(old_checks.values()) and len(old_checks) == 18,
    'get-safe-scoped-metadata': module.safe_http_method_metadata(http_source, 'Future<Map<String, dynamic>> _getJsonUri(', 'Future<Map<String, dynamic>> _postJson(', 'GET'),
    'post-safe-scoped-metadata': module.safe_http_method_metadata(http_source, 'Future<Map<String, dynamic>> _postJson(', 'Future<Map<String, dynamic>> _putJson(', 'POST'),
    'put-safe-scoped-metadata': module.safe_http_method_metadata(http_source, 'Future<Map<String, dynamic>> _putJson(', 'Uri _uri(', 'PUT'),
    'negative-tests-present': all(x in new_test for x in ('test_rejects_raw_uri_in_any_metadata', 'test_rejects_wrong_http_verb', 'test_rejects_missing_endpoint_metadata', 'test_rejects_hidden_query_logging')),
    'faucet-evidence-separate': (ROOT / 'docs/phase10_impl16_2_faucet_diagnostic_handoff.md').exists(),
    'wallet-handoff': (ROOT / 'docs/phase10_impl16_2_handoff.md').exists(),
    'agent-step': (ROOT / '.agent/step10.16.2.md').exists(),
}
for name, passed in checks.items():
    print(('PASS' if passed else 'FAIL') + ': ' + name)
print(f'impl16.2 checks: {sum(checks.values())}/{len(checks)} PASS')
sys.exit(0 if all(checks.values()) else 1)
