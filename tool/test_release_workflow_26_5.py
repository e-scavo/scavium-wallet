"""Focused CI matrix and scope guard."""
import unittest
from test_release_workflow_26_4_2 import WORKFLOW, jobs


class LinuxWorkflowTest(unittest.TestCase):
    def setUp(self):
        self.text = WORKFLOW.read_text(encoding='utf-8')
        self.jobs = jobs(self.text)

    def test_linux_runner_and_build(self):
        linux = self.jobs['build_linux']
        for token in ('runs-on: ubuntu-24.04', 'needs: validate', 'flutter-version: "3.41.5"',
                      'libsecret-1-dev', 'libgtk-3-dev', 'flutter build linux --release',
                      'tool/test_linux_distribution_26_5.py', 'tool/package_linux_26_5.py',
                      'build/linux/x64/release/bundle', 'dpkg-deb --info', 'readelf -d', 'ldd',
                      'name: scavium-wallet-linux-release-artifacts', 'if-no-files-found: error'):
            self.assertIn(token, linux)
        self.assertNotIn('secrets.', linux)
        self.assertNotIn('contents: write', linux)

    def test_all_three_required_for_candidate(self):
        publish = self.jobs['publish_release']
        self.assertIn('needs:\n      - build_android\n      - build_windows_msix\n      - build_linux', publish)
        self.assertIn('name: scavium-wallet-linux-release-artifacts\n          path: release-assets/linux', publish)
        self.assertLess(publish.index('Download Linux artifacts'), publish.index('tool/release_assets_26_5_5.py assemble'))
        self.assertLess(publish.index('tool/release_assets_26_5_5.py verify'), publish.index('Retain verified candidate artifacts'))
        self.assertLess(publish.index('sha256sum -c SHA256SUMS.txt'), publish.index('Retain verified candidate artifacts'))
        self.assertIn('needs: publish_release', self.jobs['release_on_tag'])
        self.assertNotIn('continue-on-error', self.text)


if __name__ == '__main__':
    unittest.main()
