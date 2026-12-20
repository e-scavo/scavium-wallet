"""Focused signing regression: real temporary JKS/PKCS12 + signed JAR, SDK routing and workflow guards."""
import hashlib
import os
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch
import zipfile

import verify_android_release_26_5_6 as gate
from test_release_workflow_26_4_2 import WORKFLOW, jobs

class Signing(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.temp = tempfile.TemporaryDirectory()
        cls.root = Path(cls.temp.name)
        cls.certfile = cls.root / "fixture.p12"
        cls.pw = "fixture-only-pass"
        subprocess.run(["keytool", "-genkeypair", "-alias", "fixture", "-keyalg", "RSA", "-keysize", "2048",
                        "-validity", "30", "-dname", "CN=TEST FIXTURE", "-storetype", "PKCS12",
                        "-keystore", str(cls.certfile), "-storepass", cls.pw,
                        "-keypass", cls.pw], check=True, capture_output=True)
        der = subprocess.run(["keytool", "-exportcert", "-alias", "fixture", "-keystore", str(cls.certfile),
                             "-storepass", cls.pw], check=True, capture_output=True).stdout
        cls.pin = hashlib.sha256(der).hexdigest()
        cls.props = cls.root / "key.properties"
        cls.props.write_text("storeFile=fixture.p12\nstorePassword="+cls.pw+"\nkeyAlias=fixture\nkeyPassword="+cls.pw+"\n")
        cls.jar = cls.root / "fixture.aab"
        with zipfile.ZipFile(cls.jar, "w") as z:
            z.writestr("base/manifest/AndroidManifest.xml", b"fixture only")
            z.writestr("base/assets/file", b"payload")
        subprocess.run(["java", "-m", "jdk.jartool/sun.security.tools.jarsigner.Main", "-keystore",
                        str(cls.certfile), "-storepass", cls.pw, str(cls.jar), "fixture"],
                       check=True, capture_output=True)

    @classmethod
    def tearDownClass(cls):
        cls.temp.cleanup()

    def java(self, source, *args):
        return subprocess.run(["java", str(gate.HERE/source), *map(str,args)],
                              capture_output=True, text=True, timeout=60)

    def test_preflight_actual_key(self):
        r=self.java("verify_android_keystore_26_5_6.java", self.props, self.pin)
        self.assertEqual(r.returncode,0,r.stderr)
        self.assertIn(self.pin,r.stdout)
        self.assertNotIn(self.pw,r.stdout+r.stderr)

    def test_preflight_wrong_pin(self):
        r=self.java("verify_android_keystore_26_5_6.java",self.props,"0"*64)
        self.assertNotEqual(r.returncode,0)
        self.assertIn(self.pin,r.stdout)
        self.assertNotIn(self.pw,r.stdout+r.stderr)

    def test_preflight_wrong_password(self):
        bad=self.root/"bad.properties"
        bad.write_text(self.props.read_text().replace(self.pw,"never-log-this"))
        r=self.java("verify_android_keystore_26_5_6.java",bad,self.pin)
        self.assertNotEqual(r.returncode,0)
        self.assertNotIn("never-log-this",r.stdout+r.stderr)

    def test_apk_adapter_with_sdk_api_fixture(self):
        # This is an API-shape fixture, NOT real APK cryptographic validation.
        # The certificate itself is a real fixture from the temporary keystore.
        d=self.root/"apksig-stub"
        package=d/"com/android/apksig"
        package.mkdir(parents=True)
        public=self.root/"fixture.der"
        public.write_bytes(subprocess.run(["keytool","-exportcert","-alias","fixture",
            "-keystore",str(self.certfile),"-storepass",self.pw],check=True,capture_output=True).stdout)
        source=package/"ApkVerifier.java"
        source.write_text(r"""package com.android.apksig;
import java.io.*;
import java.util.*;
import java.security.cert.*;
public class ApkVerifier {
    public static class Builder {
        final File input;
        public Builder(File file) { input=file; }
        public ApkVerifier build() { return new ApkVerifier(input); }
    }
    final File input;
    ApkVerifier(File file) { input=file; }
    public Result verify() { return new Result(input); }
    public static class Result {
        final File input;
        Result(File file) { input=file; }
        public boolean isVerified() { return !input.getName().startsWith("bad"); }
        public boolean containsErrors() { return false; }
        public boolean isVerifiedUsingV31Scheme() { return input.getName().startsWith("rotated"); }
        public Lineage getSigningCertificateLineage() { return null; }
        public List<X509Certificate> getSignerCertificates() throws Exception {
            try (var in=new FileInputStream(System.getProperty("fixture.cert"))) {
                var cert=(X509Certificate)CertificateFactory.getInstance("X.509").generateCertificate(in);
                return input.getName().startsWith("multiple") ? List.of(cert,cert) : List.of(cert);
            }
        }
    }
    public static class Lineage { public int size() { return 1; } }
}
""")
        subprocess.run(["java","-m","jdk.compiler/com.sun.tools.javac.Main","-d",str(d),str(source)],
            check=True,capture_output=True)
        for name,pin,success in [("valid.apk",self.pin,True),("valid.apk","0"*64,False),
                                 ("bad.apk",self.pin,False),("multiple.apk",self.pin,False),
                                 ("rotated.apk",self.pin,False)]:
            r=subprocess.run(["java","-Dfixture.cert="+str(public),"--class-path",str(d),
                str(gate.HERE/"verify_apk_26_5_6.java"),str(d/name),pin],
                text=True,capture_output=True,timeout=60)
            self.assertEqual(r.returncode==0,success,r.stderr)
            if success: self.assertIn(self.pin,r.stdout)

    def test_aab_actual_signed_jar(self):
        r=self.java("verify_aab_26_5_5.java",self.jar,self.pin)
        self.assertEqual(r.returncode,0,r.stderr)
        self.assertIn("PASS",r.stdout)

    def test_aab_wrong_signer(self):
        r=self.java("verify_aab_26_5_5.java",self.jar,"0"*64)
        self.assertNotEqual(r.returncode,0)

    def test_aab_unsigned_payload(self):
        copy=self.root/"unsigned-extra.aab"
        copy.write_bytes(self.jar.read_bytes())
        with zipfile.ZipFile(copy,"a") as z: z.writestr("base/assets/unapproved",b"extra")
        r=self.java("verify_aab_26_5_5.java",copy,self.pin)
        self.assertNotEqual(r.returncode,0)

    def test_aab_tampered_payload(self):
        copy=self.root/"tampered.aab"
        with zipfile.ZipFile(self.jar) as src,zipfile.ZipFile(copy,"w") as dst:
            for n in src.namelist():
                dst.writestr(n,b"modified" if n=="base/assets/file" else src.read(n))
        r=self.java("verify_aab_26_5_5.java",copy,self.pin)
        self.assertNotEqual(r.returncode,0)

class Routing(unittest.TestCase):
    def test_sdk_jar_discovery_and_fail_closed(self):
        with tempfile.TemporaryDirectory() as tmp:
            sdk=Path(tmp)
            for version in ("35.0.0","36.0.0","99.0.0-rc"):
                jar=sdk/"build-tools"/version/"lib/apksigner.jar"
                jar.parent.mkdir(parents=True)
                with zipfile.ZipFile(jar,"w") as z: z.writestr("com/android/apksig/ApkVerifier.class",b"mock inventory")
            actual=gate.apksig_jar(sdk)
            self.assertIn("36.0.0",str(actual))
            with zipfile.ZipFile(actual,"w") as z: z.writestr("wrong.class",b"")
            with self.assertRaises(ValueError): gate.apksig_jar(sdk)

    def test_apk_failure_stops_aab(self):
        with tempfile.TemporaryDirectory() as tmp:
            d=Path(tmp)
            version="0.2.3+2"
            for n,s in gate.expected(version).items():
                if s[1] in ("android-apk","android-bundle") and not s[2]:
                    (d/n).write_bytes(b"fixture")
            with patch.dict(os.environ,{"ANDROID_HOME":tmp}), patch.object(gate,"apksig_jar",return_value=d/"fake.jar"), patch.object(gate,"run_java",side_effect=subprocess.CalledProcessError(1,"java")) as run:
                with self.assertRaises(subprocess.CalledProcessError): gate.verify(d,version)
                self.assertEqual(run.call_count,1)
                self.assertEqual(run.call_args.args[0],"verify_apk_26_5_6.java")

    def test_workflow_and_trust_guards(self):
        j=jobs(WORKFLOW.read_text())
        android=j["build_android"]
        win=j["build_windows_msix"]
        self.assertLess(android.index("preflight android/key.properties"),android.index("Build Android App Bundle"))
        self.assertLess(android.index("verify_android_release_26_5_6.py verify"),android.index("Upload Android artifacts"))
        self.assertLess(win.index("Get-PfxData"),win.index("- name: Build Windows MSIX"))
        self.assertLess(win.index("verify_msix_release_26_5_6.ps1"),win.index("Upload Windows artifact"))
        self.assertIn("if: always()",win[win.index("Ensure temporary MSIX trust removed"):])
        p=(gate.HERE/"verify_msix_release_26_5_6.ps1").read_text()
        self.assertIn("LocalMachine\\Root",p)
        self.assertNotIn("X509Store]::new('Root','CurrentUser')",p)
        self.assertLess(p.index("Thumbprint -ne $pin"),p.index("-addstore Root"))
        self.assertLess(p.index("Set-Content -LiteralPath $marker"),p.index("-addstore Root"))
        self.assertIn("verify /pa /v",p)
        self.assertIn("signature.Status -ne 'Valid'",p)
        self.assertIn("signature.SignerCertificate.Thumbprint -ne $pin",p)
        self.assertIn("finally",p)
        self.assertIn("github.event_name == 'push'",j["release_on_tag"])

if __name__=="__main__": unittest.main()
