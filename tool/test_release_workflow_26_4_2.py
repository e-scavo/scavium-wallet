"""Offline regression guards for the release workflow, no runner or secrets."""
import re
import unittest
from pathlib import Path

WORKFLOW = Path(__file__).resolve().parents[1] / ".github/workflows/release.yml"


def jobs(text):
    """Split the fixed job indentation; this is a contract test, not a YAML parser."""
    body = text.split("\njobs:\n", 1)[1]
    matches = list(re.finditer(r"^  ([a-z_]+):\s*$", body, re.M))
    return {
        match.group(1): body[match.start():matches[i + 1].start() if i + 1 < len(matches) else len(body)]
        for i, match in enumerate(matches)
    }


class WorkflowTest(unittest.TestCase):
    def setUp(self):
        self.text = WORKFLOW.read_text(encoding="utf-8")
        self.jobs = jobs(self.text)

    def test_windows_pin(self):
        windows = self.jobs["build_windows_msix"]
        self.assertRegex(windows, r"(?m)^    runs-on: windows-2022$")
        self.assertNotIn("windows-latest", windows)
        self.assertIn('flutter-version: "3.41.5"', windows)

    def test_windows_preflight_before_certificate(self):
        windows = self.jobs["build_windows_msix"]
        start = windows.index("- name: Verify Windows compiler generation")
        end = windows.index("- name: Restore MSIX certificate")
        self.assertLess(start, end)
        preflight = windows[start:end]
        for marker in ("vswhere.exe", "-latest", "-prerelease", "Microsoft.VisualStudio.Component.VC.Tools.x86.x64",
                       "Microsoft.VisualStudio.Component.VC.CMake.Project", "-utf8",
                       "-format json", "$LASTEXITCODE -ne 0", "$null -eq $installation",
                       "installationVersion -notmatch '^17\\.'", "throw", "Write-Host"):
            self.assertIn(marker, preflight)
        self.assertNotIn("secrets.", preflight)
        self.assertNotIn("_SILENCE_EXPERIMENTAL_COROUTINE", self.text)
        self.assertNotIn("ACTIONS_ALLOW_USE_UNSECURE_NODE_VERSION", self.text)

    def test_manual_and_tag_trigger(self):
        self.assertIn('on:\n  push:\n    tags:\n      - "v*"\n  workflow_dispatch:', self.text)
        self.assertIn("if: startsWith(github.ref, 'refs/tags/')", self.jobs["validate"])
        self.assertIn("--check-version --expected-tag", self.jobs["validate"])
        publish = self.jobs["publish_release"]
        self.assertNotIn("contents: write", publish)
        release = self.jobs["release_on_tag"]
        self.assertIn("github.event_name == 'push'", release)
        self.assertIn("github.event.created == true", release)
        self.assertIn("needs: publish_release", release)
        self.assertIn("publish_testnet_release_26_5_5.py", release)

    def test_android_preserved(self):
        android = self.jobs["build_android"]
        for marker in ('runs-on: ubuntu-latest', 'flutter-version: "3.41.5"',
                       'secrets.ANDROID_KEYSTORE_B64', 'secrets.ANDROID_KEY_PROPERTIES_B64',
                       '--platform android-bundle --no-version-bump --skip-clean',
                       '--platform android-apk --no-version-bump --skip-clean',
                       'name: scavium-wallet-android-release-artifacts',
                       'if: always()', 'rm -f android/keystores/scavium-wallet-upload.jks android/key.properties'):
            self.assertIn(marker, android)

    def test_windows_signing_and_cleanup_preserved(self):
        windows = self.jobs["build_windows_msix"]
        for marker in ('secrets.SCAVIUM_MSIX_CERT_B64', 'secrets.SCAVIUM_MSIX_CERT_PASSWORD',
                       '--platform windows-msix --no-version-bump --skip-clean',
                       'name: scavium-wallet-windows-release-artifact',
                       'if: always()', 'Remove-Item -LiteralPath .ci\\scavium-release.pfx -Force'):
            self.assertIn(marker, windows)

    def test_candidate_gate_preserved(self):
        publish = self.jobs["publish_release"]
        self.assertIn("needs:\n      - build_android\n      - build_windows_msix\n      - build_linux", publish)
        for marker in ("tool/release_assets_26_5_5.py assemble", "tool/release_assets_26_5_5.py verify",
                       "sha256sum -c SHA256SUMS.txt", "name: scavium-wallet-verified-draft-candidate"):
            self.assertIn(marker, publish)

    def test_action_refs_unchanged(self):
        actual = re.findall(r"(?m)^\s+uses: (\S+)$", self.text)
        self.assertEqual(actual, [
            "actions/checkout@v4", "subosito/flutter-action@v2",
            "actions/checkout@v4", "actions/setup-java@v4", "subosito/flutter-action@v2",
            "actions/upload-artifact@v4", "actions/checkout@v4", "subosito/flutter-action@v2",
            "actions/upload-artifact@v4", "actions/checkout@v4", "subosito/flutter-action@v2",
            "actions/upload-artifact@v4", "actions/checkout@v4", "actions/download-artifact@v4",
            "actions/download-artifact@v4", "actions/download-artifact@v4",
            "actions/upload-artifact@v4", "actions/checkout@v4", "actions/download-artifact@v4",
        ])


if __name__ == "__main__":
    unittest.main()
