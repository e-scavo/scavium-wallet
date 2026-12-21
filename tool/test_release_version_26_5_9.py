import os
from pathlib import Path
import tempfile
import unittest
import json
import subprocess
import sys
import release_version_26_5_9 as v

ROOT = Path(__file__).resolve().parents[1]
BASE = b"name: sample\r\nversion: 0.2.4+2\r\nmsix_config:\r\n  publisher: CN=sample\r\n  msix_version: 0.2.3.2\r\n"
REF = "refs/tags/v0.2.5"
ENV = {"GITHUB_EVENT_NAME": "push", "GITHUB_REF": REF, "GITHUB_REF_NAME": "v0.2.5", "GITHUB_RUN_NUMBER": "15"}
EVENT = {"ref": REF, "created": True, "deleted": False, "forced": False}


class VersionTests(unittest.TestCase):
    def sync(self, data=BASE, env=ENV, event=EVENT):
        return v.synchronize(data, env, event)

    def test_next(self):
        data, full, msix = self.sync()
        self.assertEqual((full, msix), ("0.2.5+3", "0.2.5.3"))
        self.assertEqual(data, BASE.replace(b"0.2.4+2", b"0.2.5+3").replace(b"0.2.3.2", b"0.2.5.3"))

    def test_rerun_idempotent(self):
        first = self.sync()
        self.assertEqual(first, self.sync(first[0], {**ENV, "GITHUB_RUN_ATTEMPT": "3"}))

    def test_gap_and_major(self):
        ref = "refs/tags/v1.0.0"
        self.assertEqual(self.sync(env={**ENV, "GITHUB_REF": ref, "GITHUB_REF_NAME": "v1.0.0", "GITHUB_RUN_NUMBER": "20"}, event={**EVENT, "ref": ref})[1:], ("1.0.0+8", "1.0.0.8"))

    def test_manual_branch(self):
        self.assertEqual(self.sync(env={"GITHUB_EVENT_NAME": "workflow_dispatch", "GITHUB_REF": "refs/heads/main"}, event={})[1:], ("0.2.4+2", "0.2.4.2"))

    def test_manual_tag(self):
        self.assertEqual(self.sync(env={**ENV, "GITHUB_EVENT_NAME": "workflow_dispatch"}, event={})[1], "0.2.5+3")

    def test_malformed_historical_or_downgrade(self):
        for tag in ("v0.2.4", "v0.2.3", "v0.02.5", "v65536.0.0", "v0.2.5+3", "v0.2.5-rc", "0.2.5"):
            with self.subTest(tag=tag), self.assertRaises(ValueError):
                self.sync(env={**ENV, "GITHUB_REF": "refs/tags/"+tag, "GITHUB_REF_NAME": tag}, event={**EVENT, "ref": "refs/tags/"+tag})
        with self.assertRaises(ValueError):
            self.sync(data=BASE.replace(b"0.2.4+2", b"0.2.6+2"))

    def test_invalid_run(self):
        for run in ("", "0", "14", "015", "-1", "65548"):
            with self.subTest(run=run), self.assertRaises(ValueError):
                self.sync(env={**ENV, "GITHUB_RUN_NUMBER": run})
        with self.assertRaises(ValueError):
            self.sync(data=BASE.replace(b"+2", b"+4"))

    def test_event_guards(self):
        for event in ({**EVENT, "created": False}, {**EVENT, "deleted": True}, {**EVENT, "forced": True}, {**EVENT, "ref": "refs/tags/v0.2.6"}):
            with self.assertRaises(ValueError):
                self.sync(event=event)
        for env in ({**ENV, "GITHUB_REF_NAME": "v0.2.6"}, {**ENV, "GITHUB_REF": "refs/heads/main"}, {**ENV, "GITHUB_EVENT_NAME": "pull_request"}):
            with self.assertRaises(ValueError):
                self.sync(env=env)

    def test_yaml_strict(self):
        for data in (BASE+b"version: 0.2.4+2\n",
                     BASE+b"  msix_version: 0.2.3.2\n",
                     BASE.replace(b"msix_config:", b"other:"),
                     BASE.replace(b"  msix_version:", b"other:\n  msix_version:"),
                     BASE.replace(b"version: 0.2.4+2", b"version: 0.2.4"),
                     BASE.replace(b"msix_config:", b"msix_config: {}")):
            with self.assertRaises(ValueError):
                self.sync(data=data)

    def test_remote_inventory(self):
        prefix = "a"*40+"\trefs/tags/"
        inventory = prefix+"v0.2.4\n"+prefix+"v0.2.5\n"+prefix+"backup-foo\n"
        v.verify_latest(REF, inventory)
        for wrong in (inventory+prefix+"v0.2.6\n", prefix+"v0.2.4\n", "bad"):
            with self.assertRaises(ValueError):
                v.verify_latest(REF, wrong)

    def test_workflow_all_jobs_and_actual_pubspec(self):
        from test_release_publication_26_5_5 import jobs
        j = jobs((ROOT/".github/workflows/release.yml").read_text())
        self.assertEqual(set(j), {"validate","build_android","build_windows_msix","build_linux","publish_release","release_on_tag"})
        base = (ROOT/"pubspec.yaml").read_bytes()
        copies = []
        for name, body in j.items():
            self.assertEqual(body.count("tool/release_version_26_5_9.py"), 1)
            self.assertLess(body.index("Checkout"), body.index("Synchronize CI release version"))
            self.assertEqual("--require-latest-tag" in body, name in ("validate", "release_on_tag"))
            copies.append(self.sync(data=base))
        self.assertTrue(all(c == copies[0] for c in copies))

    def test_new_release_matrix_and_publication_guard(self):
        import release_assets_26_5_5 as matrix
        import publish_testnet_release_26_5_5 as pub
        from test_release_assets_26_5 import make_source
        _, full, _ = self.sync()
        with tempfile.TemporaryDirectory() as d:
            root = Path(d)
            source, out = root/"source", root/"out"
            make_source(source, matrix.expected(full))
            for report in source.rglob("*report.json"):
                data = json.loads(report.read_text())
                data["version"] = {"name":"0.2.5","build_number":3,"full":full}
                report.write_text(json.dumps(data))
            matrix.assemble(source, out, full)
            matrix.verify(out, full)
            self.assertEqual(len(list(out.iterdir())), 12)
            pub.authorize({**ENV,"GITHUB_REPOSITORY":"test/fixture"}, EVENT, full)
            with self.assertRaises(ValueError):
                matrix.verify(out, "0.2.4+2")
            with self.assertRaises(ValueError):
                pub.authorize({**ENV,"GITHUB_EVENT_NAME":"workflow_dispatch"}, EVENT, full)

    def test_cli_writes_and_check(self):
        with tempfile.TemporaryDirectory() as d:
            p = Path(d)/"pubspec.yaml"
            p.write_bytes(BASE)
            event = Path(d)/"event.json"
            event.write_text(json.dumps(EVENT))
            args = [sys.executable, "-B", str(ROOT/"tool/release_version_26_5_9.py"), "--pubspec", str(p)]
            env = {**os.environ, **ENV, "GITHUB_EVENT_PATH": str(event)}
            self.assertNotEqual(subprocess.run(args+["--check"], env=env, capture_output=True).returncode, 0)
            self.assertEqual(p.read_bytes(), BASE)
            for additional in ([], ["--check"], []):
                self.assertEqual(subprocess.run(args+additional, env=env, capture_output=True).returncode, 0)
                self.assertEqual(p.read_bytes(), self.sync()[0])


if __name__ == "__main__":
    unittest.main()
