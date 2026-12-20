"""Fail-closed Android signing checks; approved pin retained from 26.5.5."""
import argparse
import os
from pathlib import Path
import re
import subprocess
import zipfile

from verify_android_release_26_5_5 import PIN
from release_assets_26_5 import expected

HERE = Path(__file__).resolve().parent

def run_java(source, *args, classpath=None):
    cmd = ["java"]
    if classpath is not None:
        cmd += ["--class-path", str(classpath)]
    subprocess.run(cmd + [str(HERE / source), *map(str, args)], check=True, timeout=180)

def apksig_jar(sdk):
    jars = []
    for path in (sdk / "build-tools").glob("*/lib/apksigner.jar"):
        version = path.parent.parent.name
        if not re.fullmatch(r"\d+\.\d+\.\d+", version):
            continue
        jars.append((tuple(map(int, version.split("."))), path))
    if not jars:
        raise ValueError("Android SDK apksigner.jar not found")
    version, jar = max(jars)
    with zipfile.ZipFile(jar) as z:
        if "com/android/apksig/ApkVerifier.class" not in z.namelist():
            raise ValueError("SDK apksigner.jar has no ApkVerifier class")
    print("Android SDK build-tools:", ".".join(map(str, version)), flush=True)
    return jar

def verify(directory, version):
    names = expected(version)
    apk = next(directory/n for n,s in names.items() if s[1]=='android-apk' and not s[2])
    aab = next(directory/n for n,s in names.items() if s[1]=='android-bundle' and not s[2])
    if not apk.is_file() or not aab.is_file():
        raise ValueError("Expected both final Android artifacts")
    jar = apksig_jar(Path(os.environ["ANDROID_HOME"]))
    run_java("verify_apk_26_5_6.java", apk, PIN, classpath=jar)
    run_java("verify_aab_26_5_5.java", aab, PIN)

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="mode", required=True)
    pre = sub.add_parser("preflight")
    pre.add_argument("properties", type=Path)
    final = sub.add_parser("verify")
    final.add_argument("directory", type=Path)
    final.add_argument("version")
    args = parser.parse_args()
    if args.mode == "preflight":
        run_java("verify_android_keystore_26_5_6.java", args.properties, PIN)
    else:
        verify(args.directory, args.version)

if __name__ == "__main__":
    main()
