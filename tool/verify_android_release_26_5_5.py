"""Verify final renamed Android artifacts; no private key access."""
import os
import re
import subprocess
import sys
from pathlib import Path
from release_assets_26_5 import expected

PIN = "3f6f193361d15e169233af97a3a34609a6baf5f0f9bb2dad784a37b37dc3d1aa"

def verify_apk_output(output):
    counts = re.findall(r"^Number of signers:\s*(\d+)\s*$", output, re.M)
    digests = re.findall(r"^Signer #\d+ certificate SHA-256 digest:\s*([0-9a-fA-F]{64})\s*$", output, re.M)
    if counts != ["1"] or [d.lower() for d in digests] != [PIN] or not re.search(r"^Verifies\s*$", output, re.M):
        raise ValueError("APK signature or signer mismatch")

def main(directory, version):
    names = expected(version)
    apk = next(directory/n for n,s in names.items() if s[1]=='android-apk' and not s[2])
    aab = next(directory/n for n,s in names.items() if s[1]=='android-bundle' and not s[2])
    sdk = Path(os.environ["ANDROID_HOME"])
    tools = [p for p in (sdk/"build-tools").glob("*/apksigner") if re.fullmatch(r"\d+\.\d+\.\d+",p.parent.name)]
    signer = max(tools, key=lambda p: tuple(map(int,p.parent.name.split("."))))
    result = subprocess.run([str(signer), "verify", "--verbose", "--print-certs", str(apk)], check=True, text=True, capture_output=True)
    verify_apk_output(result.stdout)
    print("APK signature and pinned signer PASS", PIN)
    subprocess.run(["java", str(Path(__file__).with_name("verify_aab_26_5_5.java")), str(aab), PIN], check=True)

if __name__ == "__main__":
    main(Path(sys.argv[1]), sys.argv[2])
