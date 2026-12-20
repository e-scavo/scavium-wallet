"""Offline publication state machine, signatures output, and workflow guards."""
import json
import shutil
import tempfile
import unittest
from pathlib import Path
import release_assets_26_5_5 as matrix
import publish_testnet_release_26_5_5 as pub
from verify_android_release_26_5_5 import PIN, verify_apk_output
from test_release_assets_26_5 import make_source, VERSION
from test_release_workflow_26_4_2 import WORKFLOW, jobs

# Matrix fixture is historic version; new tag gate independently tested with 0.2.4.
NEW_VERSION="0.2.4+1"
TAG="v0.2.4"
ENV={"GITHUB_EVENT_NAME":"push","GITHUB_REF_NAME":TAG,"GITHUB_REF":"refs/tags/"+TAG,"GITHUB_REPOSITORY":"test/fixture"}
EVENT={"ref":"refs/tags/"+TAG,"created":True,"deleted":False,"forced":False}

class Publication(unittest.TestCase):
    def setUp(self):
        self.temp=tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root=Path(self.temp.name)
        self.out=self.root/"output"
        make_source(self.root/"source",matrix.expected(NEW_VERSION))
        for report in (self.root/"source").rglob("*report.json"):
            data=json.loads(report.read_text())
            data["version"]={"name":"0.2.4","build_number":1,"full":NEW_VERSION}
            report.write_text(json.dumps(data))
        matrix.assemble(self.root/"source",self.out,NEW_VERSION)
        self.calls=[]
        self.existing=False
        self.tamper=False
        self.bad_inventory=False
        self.api_error=False
        self.moved=False

    def fake(self,*args):
        self.calls.append(args)
        if args[:2]==("git","rev-parse"): return "abc\n"
        if args[:2]==("git","ls-remote"):
            return ("def" if self.moved else "abc")+"\trefs/tags/"+TAG+"\n"
        if args[:2]==("gh","api"):
            if self.api_error: raise RuntimeError("API denied")
            return json.dumps([[{"tag_name":TAG}]] if self.existing else [[]])
        if args[:3]==("gh","release","create"): return ""
        if args[:3]==("gh","release","view"):
            assets=[{"name":p.name,"size":p.stat().st_size} for p in self.out.iterdir()]
            return json.dumps({"isDraft":True,"isPrerelease":True,"tagName":TAG,"assets":assets[1:] if self.bad_inventory else assets})
        if args[:3]==("gh","release","download"):
            dst=Path(args[args.index("--dir")+1])
            for p in self.out.iterdir(): shutil.copyfile(p,dst/p.name)
            if self.tamper: (dst/matrix.SUMS).write_text("tampered")
            return ""
        if args[:3]==("gh","release","edit"): return ""
        raise AssertionError(args)

    def invoke(self,env=ENV,event=EVENT):
        pub.publish(self.out,NEW_VERSION,env,event,self.fake)

    def assert_not_published(self):
        self.assertFalse(any(c[:3]==("gh","release","edit") for c in self.calls))

    def test_success(self):
        self.invoke()
        self.assertIn("--draft=false",self.calls[-1])
        self.assertIn("--prerelease",self.calls[-1])
        self.assertIn("--latest=false",self.calls[-1])
        self.assertTrue(any(c[:3]==("gh","release","download") for c in self.calls))

    def test_manual_even_on_tag(self):
        with self.assertRaises(ValueError): self.invoke({**ENV,"GITHUB_EVENT_NAME":"workflow_dispatch"})
        self.assertEqual(self.calls,[])

    def test_unauthorized_tags(self):
        for event in ({**EVENT,"created":False},{**EVENT,"forced":True},{**EVENT,"deleted":True}):
            with self.assertRaises(ValueError): self.invoke(event=event)
        for tag in pub.HISTORIC:
            with self.assertRaises(ValueError):
                pub.authorize({**ENV,"GITHUB_REF_NAME":tag,"GITHUB_REF":"refs/tags/"+tag},{**EVENT,"ref":"refs/tags/"+tag},tag[1:]+"+1")
        with self.assertRaises(ValueError): pub.authorize(ENV,EVENT,"1.2.3+1")

    def test_existing(self):
        self.existing=True
        with self.assertRaises(ValueError): self.invoke()
        self.assertFalse(any(c[:3]==("gh","release","create") for c in self.calls))

    def test_api_denied(self):
        self.api_error=True
        with self.assertRaises(RuntimeError): self.invoke()
        self.assert_not_published()

    def test_remote_moved(self):
        self.moved=True
        with self.assertRaises(ValueError): self.invoke()
        self.assert_not_published()

    def test_bad_inventory(self):
        self.bad_inventory=True
        with self.assertRaises(ValueError): self.invoke()
        self.assert_not_published()

    def test_tampered_download(self):
        self.tamper=True
        with self.assertRaises(ValueError): self.invoke()
        self.assert_not_published()

    def test_candidate_bad_bytes(self):
        (self.out/matrix.SUMS).write_text("bad")
        with self.assertRaises(ValueError): self.invoke()
        self.assertEqual(self.calls,[])

    def test_new_manifest(self):
        m=json.loads((self.out/matrix.MANIFEST).read_text())
        self.assertEqual(m["schema"],4)
        self.assertNotIn("draft",m)
        self.assertEqual(m["network_scope"],"TESTNET")

    def test_apk_output(self):
        good=f"Verifies\nNumber of signers: 1\nSigner #1 certificate SHA-256 digest: {PIN}\n"
        verify_apk_output(good)
        for bad in (good.replace("Verifies","NOT VERIFIED"),good.replace(PIN,"0"*64),good.replace("signers: 1","signers: 2"),good+f"Signer #2 certificate SHA-256 digest: {PIN}\n"):
            with self.assertRaises(ValueError): verify_apk_output(bad)

    def test_workflow_gates(self):
        text=WORKFLOW.read_text()
        j=jobs(text)
        self.assertEqual(text.count("contents: write"),1)
        self.assertIn("github.event_name == 'push'",j["release_on_tag"])
        self.assertIn("github.event.created == true",j["release_on_tag"])
        self.assertIn("needs: publish_release",j["release_on_tag"])
        self.assertLess(j["build_android"].index("verify_android_release_26_5_6.py verify"),j["build_android"].index("Upload Android artifacts"))
        self.assertLess(j["build_windows_msix"].index("verify_msix_release_26_5_6.ps1"),j["build_windows_msix"].index("Upload Windows artifact"))
        self.assertNotIn("continue-on-error",text)

if __name__=="__main__": unittest.main()
