#!/usr/bin/env python3
"""Read-only coordinated cut verifier. Integrity, not runtime acceptance."""
import argparse
import importlib.util
import sys
sys.dont_write_bytecode = True
import hashlib
import json
from pathlib import Path, PurePosixPath
import re
import sys
import zipfile

ROOT = Path(__file__).resolve().parents[1]
MANIFEST = 'docs/phase10_impl26_5_4_delivery_manifest.json'
REPO = 'scavium-wallet'
BASE_SHA = '296d5e4cae1ced75e777763a008aa61182486daf59f5766e6c1b9aa3e1e5fc9f'
REGISTER = "docs/scavium_coordination_register.md"
SHARED = (REGISTER, 'docs/scavium_testnet_community_gate.md', "docs/scavium_testnet_tester_guide.md", 'docs/scavium_testnet_rc_evidence_6579.md')
PEER_REPO = 'scavium-netgen'
PEER_MANIFEST = 'docs/scavium-faucet/SCAVIUM_Faucet_Impl26_CAMBIOS_Corte6579.json'
CONTRACT = 'docs/faucet6572_contract/SCAVIUM_Faucet_Impl26_CONTRATO_OWNER_ECONOMICO_Corte6572.md'
CONTRACT_SHA = "9e292cfa66df0207ecba84963f674a98275126c023fac66905d2a7119b7df973"
CUT = '26.5.4'
REGISTER_SHA = 'a5b58baee31593391eb1eedf27974f0949a5d8cb35bfcaa23163f9d9a4be4624'
EXPECTED = ['.agent/commands.md', '.agent/current.md', '.agent/step10.26.5.4.md', 'docs/history/26.5.4/.agent/commands.md.original.txt', 'docs/history/26.5.4/.agent/current.md.original.txt', 'docs/history/26.5.4/docs/phase10_scavium_wallet.md.original.txt', 'docs/history/26.5.4/docs/release.md.original.txt', 'docs/history/26.5.4/docs/scavium_coordination_register.md.original.txt', 'docs/history/26.5.4/docs/scavium_testnet_community_gate.md.original.txt', 'docs/phase10_impl26_5_4_community_progress.md', 'docs/phase10_scavium_wallet.md', 'docs/release.md', 'docs/scavium_coordination_register.md', 'docs/scavium_testnet_community_gate.md', 'docs/scavium_testnet_rc_evidence_6579.md', 'tool/verify_delivery_26_5_4.py']
HEX = re.compile(r"[0-9a-f]{64}")
IDS = ['F-01', 'F-02', 'F-03', 'F-04', 'F-05', 'F-06', 'F-07', 'F-08', 'F-09', 'F-10', 'F-11', 'F-12', 'F-13', 'F-14', 'F-15', 'F-16', 'F-17', 'F-18', 'F-19', 'F-20', 'F-21', 'F-22', 'F-23', 'F-24', 'F-25', 'F-26', 'F-27', 'W-01', 'W-02', 'W-03', 'W-04', 'W-05', 'W-06', 'W-07', 'W-08', 'W-09', 'W-10', 'W-11', 'W-12', 'W-13', 'W-14', 'W-15', 'W-16', 'W-17', 'W-18', 'W-19', 'W-20', 'J-01', 'J-02', 'J-03', 'J-04', 'J-05', 'J-06', 'J-07', 'J-08', 'J-09']

def sha(data):
    return hashlib.sha256(data).hexdigest()

def norm(data):
    data.decode("utf-8")
    if b"\0" in data or b"\r" in data.replace(b"\r\n", b"\n"):
        raise ValueError("invalid text")
    return data.replace(b"\r\n", b"\n")

def need(condition, message):
    if not condition:
        raise ValueError(message)

def path(root, name):
    p = PurePosixPath(name)
    need(bool(p.parts) and not p.is_absolute() and ".." not in p.parts and str(p)==name and ":" not in name and "\\" not in name, "unsafe path: "+name)
    need(not any(root.joinpath(*p.parts[:i]).is_symlink() for i in range(1,len(p.parts)+1)), "symlink: "+name)
    return root.joinpath(*p.parts)

def matches(data, entry, strict):
    if len(data)==entry["size"] and sha(data)==entry["sha256"]:
        return True
    return not strict and entry["kind"]=="text" and sha(norm(data))==entry["normalized_sha256"] and len(norm(data))==entry["normalized_size"]

def verify(root, strict=False, base_zip=None, delta_zip=None, peer_root=None):
    raw = path(root, MANIFEST).read_bytes()
    m = json.loads(raw)
    need(m["project"]==REPO and m["cut"]==CUT and m["base_sha256"]==BASE_SHA and m["frozen_owner_contract"]=="6572 r2", "wrong manifest identity")
    rows = m["files"]
    names = [e["path"] for e in rows]
    need(len(names)==len(set(names)) and set(names)==set(EXPECTED), "manifest inventory mismatch")
    entries = {e["path"]:e for e in rows}
    for e in rows:
        n=e["path"]
        need(e["kind"] in ("text","binary") and e["action"] in ("added","modified") and HEX.fullmatch(e["sha256"]), "invalid entry "+n)
        need(matches(path(root,n).read_bytes(),e,strict), "digest mismatch "+n)
        if e["action"]=="modified":
            old=e["preimage"]
            need(old in entries and entries[old]["action"]=="added" and sha(path(root,old).read_bytes())==e["previous_sha256"],"bad preimage "+n)
            need(sha(path(root,n).read_bytes())!=e["previous_sha256"],"unchanged modified "+n)
        print("PASS",n)
    # Prior sealed delivery is evaluated against its exact historical preimages.
    old_manifest = 'docs/phase10_impl26_5_3_delivery_manifest.json'
    old_verifier = 'tool/verify_delivery_26_5_3.py'
    need(sha(path(root, old_manifest).read_bytes()) == '93ee01ef82dec48257fc14f87b903ffbeb17e6168d2906e3ba0400a010fcfa04', "prior manifest changed")
    old_src = path(root, old_verifier)
    need(sha(old_src.read_bytes()) == '995fc4e5b6caabde635508a2f5f7f3f73e6df3d6143e18ffcf7de2b914742ea5', "prior verifier changed")
    spec = importlib.util.spec_from_file_location("prior_seal_26_5_4", old_src)
    prior = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(prior)
    original_path = prior.path
    def historic_path(base, name):
        if base == root and name in entries and entries[name]["action"] == "modified":
            return original_path(base, entries[name]["preimage"])
        return original_path(base, name)
    prior.path = historic_path
    prior.verify(root, strict=strict)
    print("PASS prior seal with full preimages")
    data=norm(path(root,REGISTER).read_bytes())
    need(sha(data)==REGISTER_SHA, "shared register identity mismatch")
    text=data.decode()
    found=re.findall(r"^\| ((?:F|W|J)-\d\d) \|",text,re.M)
    need(len(found)==len(set(found)) and set(found)==set(IDS), "pending IDs mismatch")
    need(sha(path(root,CONTRACT).read_bytes())==CONTRACT_SHA,"frozen contract mismatch")
    # Local references are real files, not invented source aliases.
    for line in text.splitlines():
        prefix="Faucet: " if REPO=="scavium-netgen" else "Wallet: "
        if "| "+prefix in line:
            ref=line.split("| "+prefix,1)[1].split(" |",1)[0]
            need(path(root,ref).is_file(),"missing evidence "+ref)
    print("PASS shared register ID inventory, local sources and frozen contract")
    if peer_root:
        peer=Path(peer_root).resolve()
        for n in SHARED:
            need(norm(path(peer,n).read_bytes())==norm(path(root,n).read_bytes()),"peer shared file mismatch "+n)
        print("PASS peer shared files byte-equivalent (LF)")
    if delta_zip:
        with zipfile.ZipFile(delta_zip) as z:
            files=[i.filename for i in z.infolist() if not i.is_dir()]
            expected={REPO+"/"+n for n in names+[MANIFEST]}
            if any(n.startswith(PEER_REPO+"/") for n in files):
                need(peer_root is not None, "combined ZIP needs --peer-root (and run both verifiers)")
                peer_manifest=json.loads(path(peer,PEER_MANIFEST).read_bytes())
                peer_names=[e["path"] for e in peer_manifest["files"]]+[PEER_MANIFEST]
                need(len(peer_names)==len(set(peer_names)), "duplicate peer paths")
                for n in peer_names:
                    need(z.read(PEER_REPO+"/"+n)==path(peer,n).read_bytes(),"peer ZIP replay mismatch "+n)
                expected |= {PEER_REPO+"/"+n for n in peer_names}
            need(len(files)==len(set(files)) and set(files)==expected,"delta ZIP inventory mismatch")
            for n in names+[MANIFEST]:
                need(z.read(REPO+"/"+n)==path(root,n).read_bytes(),"ZIP replay mismatch "+n)
        print("PASS exact incremental ZIP")
    if base_zip:
        need(sha(Path(base_zip).read_bytes())==BASE_SHA,"wrong base ZIP")
        with zipfile.ZipFile(base_zip) as b:
            original={}
            for i in b.infolist():
                if i.is_dir(): continue
                need(i.filename.startswith(REPO+"/"),"wrong base prefix")
                n=i.filename[len(REPO)+1:]
                need(n not in original,"duplicate base path")
                original[n]=b.read(i)
            for n,data0 in original.items():
                p=path(root,n)
                need(p.is_file(),"deleted base "+n)
                if n in entries:
                    e=entries[n]
                    need(e["action"]=="modified" and path(root,e["preimage"]).read_bytes()==data0,"preimage unequal to base "+n)
                else:
                    need(p.read_bytes()==data0,"unlisted change "+n)
            actual={p.relative_to(root).as_posix() for p in root.rglob("*") if p.is_file()}
            need(actual==set(original)|set(names)|{MANIFEST},"unexpected files in replay tree")
            for n,e in entries.items():
                need((n in original)==(e["action"]=="modified"),"action mismatch "+n)
        print("PASS full base comparison: no deletions or unlisted changes")
    print("COORDINATED DELIVERY PASS",len(rows),"entries; no runtime certification")

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root",type=Path,default=ROOT)
    parser.add_argument("--strict",action="store_true")
    parser.add_argument("--base-zip",type=Path)
    parser.add_argument("--delta-zip",type=Path)
    parser.add_argument("--peer-root",type=Path)
    args=parser.parse_args()
    try:
        verify(args.root.resolve(),args.strict,args.base_zip,args.delta_zip,args.peer_root)
    except (OSError,ValueError,TypeError,KeyError,zipfile.BadZipFile) as e:
        print("FAIL:",e,file=sys.stderr)
        return 1
    return 0
if __name__=="__main__":
    sys.exit(main())
