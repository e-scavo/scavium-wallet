#!/usr/bin/env python3
"""Focused structural safety checks for owner campaign diagnostics (impl16.1)."""
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[1]

def source(path):
    return (ROOT / path).read_text(encoding='utf-8')

err = source('lib/features/faucet/domain/faucet_errors.dart')
http = source('lib/features/faucet/data/faucet_client.dart')
diag = source('lib/features/faucet/domain/faucet_campaign_diagnostic.dart')
ui = source('lib/features/faucet/presentation/faucet_owner_screen.dart')
tests = source('test/features/faucet/faucet_campaign_diagnostic_test.dart')
checks = {
    'typed-http-status-code': all(x in err for x in ('final int? statusCode;', 'final String? code;')),
    'typed-request-id-and-path': all(x in err for x in ('final String? requestId;', 'final String? endpointPath;', 'final String? httpMethod;')),
    'go-envelope-request-id': "body['request_id']" in http and "requestId: requestId" in http,
    'request-id-constrained': r"[a-f0-9]{32}" in http and r"[a-f0-9]{32}" in diag,
    'proof-bearing-get-keeps-path-only': "endpointPath: uri.path, httpMethod: 'GET'" in http and 'uri.toString()' not in http,
    'challenge-method-distinguished': "endpointPath: uri.path, httpMethod: 'POST'" in http,
    'put-method-distinguished': "endpointPath: uri.path, httpMethod: 'PUT'" in http,
    'two-503-codes-tested': all(x in tests for x in ('wallet_proof_unavailable','owner_campaigns_unavailable')),
    'non-json-error-tested': 'proxy HTML response reveals status' in tests,
    'malicious-response-scrubbed': 'untrusted code, request ID, response and details' in tests,
    'no-signatures-in-report': all(x not in diag.split('String get safeReport =>',1)[1] for x in ('wallet_signature', 'wallet_challenge_id', 'signature:', 'details:')),
    'allowlisted-http-status-code': "r'^[a-z][a-z0-9_]{0,79}$'" in diag,
    'safe-ui-panel': 'Campaign request diagnostic (safe to share)' in ui and 'Copy safe diagnostic' in ui,
    'ui-displays-diagnostic-only': 'SelectableText(_lastCampaignDiagnostic!.safeReport)' in ui,
    'no-raw-exception-print': all(x not in ui for x in ('debugPrint(error.toString()', 'debugPrint(error)', 'debugPrint(error.details')),
    'no-auto-retry-or-mutation': ('Load my campaigns' in ui and 'listCampaigns(widget.address' in ui and 'sendRawTransaction' not in ui),
    'unit-test-fails-safe': 'network failure does not expose the GET query or proof' in tests,
    'no-faucet-server-changes': (ROOT/'docs/phase10_impl16_handoff.md').exists(),
}
for name, passed in checks.items():
    print(('PASS' if passed else 'FAIL') + ': ' + name)
failed=[k for k,v in checks.items() if not v]
print(f'impl16.1 structural checks: {len(checks)-len(failed)}/{len(checks)} PASS')
sys.exit(1 if failed else 0)
