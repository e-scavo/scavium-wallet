import hashlib
import importlib.util
import json
from pathlib import Path
import unittest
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


if __name__ == '__main__':
    unittest.main()
