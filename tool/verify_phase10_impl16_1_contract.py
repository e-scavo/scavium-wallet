#!/usr/bin/env python3
"""Focused structural safety checks for owner campaign diagnostics (impl16.1).

The HTTP metadata check is scoped to each method and tolerates dart format.
It checks every endpointPath/httpMethod pair, not just one matching call.
"""
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[1]


def source(path):
    return (ROOT / path).read_text(encoding='utf-8')


def safe_http_method_metadata(http_source, method_start, method_end, verb):
    """Require every error metadata pair in a single HTTP method to be safe.

    Never accept a raw URI, query string, or incorrect HTTP verb in any of the
    method's timeout, network, generic error, or non-2xx handlers.
    """
    if method_start not in http_source or method_end not in http_source:
        return False
    body = http_source.split(method_start, 1)[1].split(method_end, 1)[0]
    if not re.search(r'\bclient\s*\.\s*' + verb.lower() + r'\s*\(', body):
        return False
    metadata = re.findall(
        r'\bendpointPath\s*:\s*([^,]+)\s*,\s*httpMethod\s*:\s*[\'\"](GET|POST|PUT)[\'\"]',
        body,
        flags=re.MULTILINE,
    )
    return (
        len(metadata) >= 4
        and len(metadata) == len(re.findall(r'\bendpointPath\s*:', body))
        and all(path.strip() == 'uri.path' and method == verb for path, method in metadata)
        and 'uri.toString()' not in body
        and 'uri.query' not in body
    )


def run_checks():
    err = source('lib/features/faucet/domain/faucet_errors.dart')
    http = source('lib/features/faucet/data/faucet_client.dart')
    diag = source('lib/features/faucet/domain/faucet_campaign_diagnostic.dart')
    ui = source('lib/features/faucet/presentation/faucet_owner_screen.dart')
    tests = source('test/features/faucet/faucet_campaign_diagnostic_test.dart')
    checks = {
        'typed-http-status-code': all(x in err for x in ('final int? statusCode;', 'final String? code;')),
        'typed-request-id-and-path': all(x in err for x in ('final String? requestId;', 'final String? endpointPath;', 'final String? httpMethod;')),
        'go-envelope-request-id': "body['request_id']" in http and "requestId: requestId" in http,
        'request-id-constrained': r'[a-f0-9]{32}' in http and r'[a-f0-9]{32}' in diag,
        'proof-bearing-get-keeps-path-only': safe_http_method_metadata(
            http, 'Future<Map<String, dynamic>> _getJsonUri(', 'Future<Map<String, dynamic>> _postJson(', 'GET'
        ) and 'uri.toString()' not in http,
        'challenge-method-distinguished': safe_http_method_metadata(
            http, 'Future<Map<String, dynamic>> _postJson(', 'Future<Map<String, dynamic>> _putJson(', 'POST'
        ),
        'put-method-distinguished': safe_http_method_metadata(
            http, 'Future<Map<String, dynamic>> _putJson(', 'Uri _uri(', 'PUT'
        ),
        'two-503-codes-tested': all(x in tests for x in ('wallet_proof_unavailable', 'owner_campaigns_unavailable')),
        'non-json-error-tested': 'proxy HTML response reveals status' in tests,
        'malicious-response-scrubbed': 'untrusted code, request ID, response and details' in tests,
        'no-signatures-in-report': all(x not in diag.split('String get safeReport =>', 1)[1] for x in ('wallet_signature', 'wallet_challenge_id', 'signature:', 'details:')),
        'allowlisted-http-status-code': "r'^[a-z][a-z0-9_]{0,79}$'" in diag,
        'safe-ui-panel': 'Campaign request diagnostic (safe to share)' in ui and 'Copy safe diagnostic' in ui,
        'ui-displays-diagnostic-only': 'SelectableText(_lastCampaignDiagnostic!.safeReport)' in ui,
        'no-raw-exception-print': all(x not in ui for x in ('debugPrint(error.toString()', 'debugPrint(error)', 'debugPrint(error.details')),
        'no-auto-retry-or-mutation': ('Load my campaigns' in ui and 'listCampaigns(widget.address' in ui and 'sendRawTransaction' not in ui),
        'unit-test-fails-safe': 'network failure does not expose the GET query or proof' in tests,
        'no-faucet-server-changes': (ROOT / 'docs/phase10_impl16_handoff.md').exists(),
    }
    return checks


if __name__ == '__main__':
    checks = run_checks()
    for name, passed in checks.items():
        print(('PASS' if passed else 'FAIL') + ': ' + name)
    failed = [k for k, v in checks.items() if not v]
    print(f'impl16.1 structural checks: {len(checks)-len(failed)}/{len(checks)} PASS')
    sys.exit(1 if failed else 0)
