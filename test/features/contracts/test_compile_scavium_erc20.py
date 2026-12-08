import hashlib
import importlib.util
import json
from pathlib import Path
import unittest
from tempfile import TemporaryDirectory
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[3]
spec = importlib.util.spec_from_file_location('build_template', ROOT / 'tool' / 'compile_scavium_erc20.py')
compiler = importlib.util.module_from_spec(spec)
spec.loader.exec_module(compiler)


class CompilerContractTest(unittest.TestCase):
    def test_pinned_input_settings_and_checksums(self):
        source = compiler.SOURCE.read_bytes()
        abi = [{'type': 'constructor', 'inputs': []}]
        code = '60' * 100
        calls = []

        def fake_run(args, **kw):
            calls.append((args, kw))
            if '--version' in args:
                return type('Completed', (), {'stdout': 'solc, the solidity compiler\nVersion: 0.8.30+commit.73712a01.Linux.g++'})()
            self.assertIn('--standard-json', args)
            solc_input = json.loads(kw['input'])
            self.assertEqual(solc_input['settings']['evmVersion'], 'paris')
            self.assertEqual(solc_input['settings']['metadata']['bytecodeHash'], 'none')
            self.assertIn(compiler.SOURCE.name, solc_input['sources'])
            output = {'contracts': {compiler.SOURCE.name: {
                compiler.CONTRACT: {'abi': abi, 'evm': {'bytecode': {'object': code}}}}}}
            return type('Completed', (), {'stdout': json.dumps(output)})()

        with patch.object(compiler.subprocess, 'run', side_effect=fake_run):
            artifact = compiler.compile_artifact('solc', source)
        self.assertEqual(len(calls), 2)
        self.assertEqual(artifact['source_sha256'], hashlib.sha256(source).hexdigest())
        self.assertEqual(artifact['bytecode_sha256'], hashlib.sha256(bytes.fromhex(code)).hexdigest())
        self.assertEqual(artifact['compiler'], '0.8.30')
        self.assertEqual(artifact['creation_bytecode'], '0x' + code)

    def test_wrong_compiler_version_is_rejected(self):
        with patch.object(compiler.subprocess, 'run', return_value=type(
                'Completed', (), {'stdout': 'Version: 0.8.31+commit.12345678'})()):
            with self.assertRaises(ValueError):
                compiler.compile_artifact('solc', b'pragma solidity 0.8.30;')

    def test_artifact_verification_recompiles_and_rejects_rehashed_bytecode(self):
        source = compiler.SOURCE.read_bytes()
        code = '60' * 100
        def fake_run(args, **kw):
            if '--version' in args:
                return type('Completed', (), {'stdout': 'Version: 0.8.30+commit.73712a01'})()
            output = {'contracts': {compiler.SOURCE.name: {
                compiler.CONTRACT: {'abi': [{'type': 'constructor', 'inputs': []}],
                                    'evm': {'bytecode': {'object': code}}}}}}
            return type('Completed', (), {'stdout': json.dumps(output)})()

        with TemporaryDirectory() as temporary, patch.object(
            compiler.subprocess, 'run', side_effect=fake_run
        ):
            path = Path(temporary) / 'candidate.json'
            good = compiler.compile_artifact('solc', source)
            path.write_text(json.dumps(good), encoding='utf-8')
            self.assertEqual(compiler.verify_artifact('solc', path), good)
            tampered = dict(good)
            tampered['creation_bytecode'] = '0x' + '61' * 100
            tampered['bytecode_sha256'] = hashlib.sha256(bytes.fromhex('61' * 100)).hexdigest()
            path.write_text(json.dumps(tampered), encoding='utf-8')
            with self.assertRaisesRegex(ValueError, 'does not match'):
                compiler.verify_artifact('solc', path)
            path.write_text('{invalid', encoding='utf-8')
            with self.assertRaises(ValueError):
                compiler.verify_artifact('solc', path)


if __name__ == '__main__':
    unittest.main()
