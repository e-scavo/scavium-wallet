"""Offline regression tests for the impl14.1 picker guard verifier.

No Flutter runtime, network access, user data or native dialogs are accessed.
"""

import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT))

from tool.verify_phase10_impl14_1_contract import native_picker_is_scoped  # noqa: E402


class NativePickerScopeVerifierTest(unittest.TestCase):
    def test_formatted_artifact_screen(self):
        text = (ROOT / 'lib/features/contracts/presentation/contract_deploy_screen.dart').read_text(encoding='utf-8')
        self.assertTrue(native_picker_is_scoped(text, 'file'))

    def test_formatted_restore_screen(self):
        text = (ROOT / 'lib/features/wallet/presentation/restore_backup_screen.dart').read_text(encoding='utf-8')
        self.assertTrue(native_picker_is_scoped(text, 'file'))

    def test_formatted_export_screen(self):
        text = (ROOT / 'lib/features/settings/presentation/export_backup_screen.dart').read_text(encoding='utf-8')
        self.assertTrue(native_picker_is_scoped(text, 'save'))

    def test_one_line_callback(self):
        self.assertTrue(native_picker_is_scoped(
            'await ref.read(nativeFileDialogGuardProvider).runDialog(() => FilePicker.platform.pickFiles(type: FileType.any));',
            'file',
        ))

    def test_unprotected_call_rejected(self):
        self.assertFalse(native_picker_is_scoped(
            'await FilePicker.platform.pickFiles(type: FileType.any);', 'file'))

    def test_wrong_provider_rejected(self):
        self.assertFalse(native_picker_is_scoped(
            'await ref.read(otherProvider).runDialog(() => FilePicker.platform.pickFiles());', 'file'))

    def test_duplicate_unprotected_call_rejected(self):
        self.assertFalse(native_picker_is_scoped(
            'ref.read(nativeFileDialogGuardProvider).runDialog(() => FilePicker.platform.pickFiles());'
            'FilePicker.platform.pickFiles();', 'file'))

    def test_wrong_picker_rejected(self):
        self.assertFalse(native_picker_is_scoped(
            'ref.read(nativeFileDialogGuardProvider).runDialog(() => getSaveLocation());', 'file'))

    def test_save_dialog_wrong_provider_rejected(self):
        self.assertFalse(native_picker_is_scoped(
            'ref.read(otherProvider).runDialog(() => getSaveLocation());', 'save'))

    def test_unknown_picker_rejected(self):
        with self.assertRaises(ValueError):
            native_picker_is_scoped('', 'unknown')


if __name__ == '__main__':
    unittest.main()
