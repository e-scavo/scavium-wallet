"""Negative/formatting regression tests for safe campaign HTTP diagnostics."""
import importlib.util
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[3]
MODULE_PATH = ROOT / 'tool' / 'verify_phase10_impl16_1_contract.py'
spec = importlib.util.spec_from_file_location('verify_impl16_1', MODULE_PATH)
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)

HTTP = (ROOT / 'lib/features/faucet/data/faucet_client.dart').read_text(encoding='utf-8')

METHODS = [
    ('Future<Map<String, dynamic>> _getJsonUri(', 'Future<Map<String, dynamic>> _postJson(', 'GET'),
    ('Future<Map<String, dynamic>> _postJson(', 'Future<Map<String, dynamic>> _putJson(', 'POST'),
    ('Future<Map<String, dynamic>> _putJson(', 'Uri _uri(', 'PUT'),
]


class HttpMethodSafeMetadataTests(unittest.TestCase):
    def test_existing_formatted_methods_all_pass(self):
        for start, end, verb in METHODS:
            with self.subTest(verb=verb):
                self.assertTrue(module.safe_http_method_metadata(HTTP, start, end, verb))

    def test_single_line_format_is_accepted(self):
        for start, end, verb in METHODS:
            with self.subTest(verb=verb):
                body = HTTP.split(start, 1)[1].split(end, 1)[0]
                altered = HTTP.replace(body, body.replace("endpointPath: uri.path,\n        httpMethod", "endpointPath: uri.path, httpMethod"))
                self.assertTrue(module.safe_http_method_metadata(altered, start, end, verb))

    def test_rejects_raw_uri_in_any_metadata(self):
        for start, end, verb in METHODS:
            with self.subTest(verb=verb):
                body = HTTP.split(start, 1)[1].split(end, 1)[0]
                altered_body = body.replace('endpointPath: uri.path', 'endpointPath: uri.toString()', 1)
                self.assertFalse(module.safe_http_method_metadata(HTTP.replace(body, altered_body), start, end, verb))

    def test_rejects_wrong_http_verb(self):
        for start, end, verb in METHODS:
            with self.subTest(verb=verb):
                body = HTTP.split(start, 1)[1].split(end, 1)[0]
                altered_body = body.replace("httpMethod: '" + verb + "'", "httpMethod: 'PATCH'", 1)
                self.assertFalse(module.safe_http_method_metadata(HTTP.replace(body, altered_body), start, end, verb))

    def test_rejects_missing_endpoint_metadata(self):
        for start, end, verb in METHODS:
            with self.subTest(verb=verb):
                body = HTTP.split(start, 1)[1].split(end, 1)[0]
                altered_body = body.replace('endpointPath: uri.path', 'endpointPath: null', 1)
                self.assertFalse(module.safe_http_method_metadata(HTTP.replace(body, altered_body), start, end, verb))

    def test_rejects_hidden_query_logging(self):
        for start, end, verb in METHODS:
            with self.subTest(verb=verb):
                body = HTTP.split(start, 1)[1].split(end, 1)[0]
                altered_body = body.replace('endpointPath: uri.path', 'endpointPath: uri.query', 1)
                self.assertFalse(module.safe_http_method_metadata(HTTP.replace(body, altered_body), start, end, verb))

    def test_no_missing_method_section(self):
        self.assertFalse(module.safe_http_method_metadata(HTTP, 'missing method', 'Uri _uri(', 'GET'))


if __name__ == '__main__':
    unittest.main()
