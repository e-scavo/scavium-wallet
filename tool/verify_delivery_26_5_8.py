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
MANIFEST = 'docs/phase10_impl26_5_8_delivery_manifest.json'
REPO = 'scavium-wallet'
BASE_SHA = 'feee2db91a115a34e0123f7679a47b6acee0fd9f7a43720ce58d5b0e0e2746cf'
REGISTER = "docs/scavium_coordination_register.md"
SHARED = ('docs/scavium_coordination_register.md', 'docs/scavium_testnet_community_gate.md', 'docs/scavium_testnet_tester_guide.md', 'docs/scavium_testnet_rc_evidence_6579.md', 'docs/scavium_testnet_rc_evidence_6580.md', 'docs/scavium_testnet_rc_evidence_6581.md', 'docs/scavium_testnet_rc_evidence_6582.md', 'docs/scavium_testnet_rc_evidence_6583.md')
PEER_REPO = 'scavium-netgen'
PEER_MANIFEST = 'docs/scavium-faucet/SCAVIUM_Faucet_Impl26_CAMBIOS_Corte6583.json'
CONTRACT = 'docs/faucet6572_contract/SCAVIUM_Faucet_Impl26_CONTRATO_OWNER_ECONOMICO_Corte6572.md'
CONTRACT_SHA = "9e292cfa66df0207ecba84963f674a98275126c023fac66905d2a7119b7df973"
CUT = '26.5.8'
REGISTER_SHA = 'f9de72e95caf44bb8d84b70ddda49aec1678ebf0a07e26c2305ea0e392c81b17'
EXPECTED = ['.agent/commands.md', '.agent/current.md', '.agent/step10.26.5.8.md', 'docs/history/26.5.8/.agent/commands.md.original.txt', 'docs/history/26.5.8/.agent/current.md.original.txt', 'docs/history/26.5.8/docs/phase10_scavium_wallet.md.original.txt', 'docs/history/26.5.8/docs/release.md.original.txt', 'docs/history/26.5.8/docs/scavium_coordination_register.md.original.txt', 'docs/history/26.5.8/docs/scavium_testnet_community_gate.md.original.txt', 'docs/phase10_impl26_5_8_community_preparation.md', 'docs/phase10_scavium_wallet.md', 'docs/release.md', 'docs/scavium_coordination_register.md', 'docs/scavium_testnet_community_gate.md', 'docs/scavium_testnet_rc_evidence_6583.md', 'tool/prepare_community_candidate_26_5_8.py', 'tool/test_community_candidate_26_5_7.py', 'tool/test_prepare_community_candidate_26_5_8.py', 'tool/verify_community_candidate_26_5_7.py', 'tool/verify_delivery_26_5_7.py', 'tool/verify_delivery_26_5_8.py']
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
        need(matches(path(root,n).read_bytes(),e,strict), "digest mismatch "+n + (" (shared docs belong directly in docs/, not docs/scavium-faucet/)" if n in SHARED else ""))
        if e["action"]=="modified":
            old=e["preimage"]
            need(old in entries and entries[old]["action"]=="added" and sha(path(root,old).read_bytes())==e["previous_sha256"],"bad preimage "+n)
            need(sha(path(root,n).read_bytes())!=e["previous_sha256"],"unchanged modified "+n)
        print("PASS",n)
    # Prior sealed delivery: redirect only changed active paths to full preimages.
    old_manifest = 'docs/phase10_impl26_5_7_delivery_manifest.json'
    old_verifier = 'tool/verify_delivery_26_5_7.py'
    need(sha(path(root, old_manifest).read_bytes()) == 'f74470f69b53b316e13c6b5794b7f11b8c5d56098da477bd6dfb5e5d6cbcb3ac', "prior manifest changed")
    old_src = path(root, old_verifier)
    need(sha(old_src.read_bytes()) == 'bb0fd41941fe2dc0d17c6982da3ffdb7522f6ede59117b1b953f79d014d75b90', "prior verifier changed")
    spec = importlib.util.spec_from_file_location("prior_seal_26_5_8", old_src)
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
    order = {'.agent/commands.md': (66213, 'bf3ab3ae8fb4c080c8e849a48584f44ae2d52a8173c36dcd106cd14e1a88fa77'), 'docs/phase10_scavium_wallet.md': (19311, '8db35387993404ed09962086ed7426d9130c7a3270f11b4277fdaaae2f2ff592'), 'docs/release.md': (28988, '9808f6083da994b15f43b6164f4fca8a6af44d0c13a40fb914d3b6307829cca5'), 'docs/scavium_testnet_community_gate.md': (15352, 'e3cf05d2826bdd9fcfda1c4e541e02cbbe898b2d611b8251f079763f8a36dc9d')}
    for name, (old_size, old_sha) in order.items():
        doc=norm(path(root,name).read_bytes())
        need(sha(doc[:old_size])==old_sha, "cumulative document order mismatch: "+name)
    need(norm(path(root,'.agent/current.md').read_bytes()).endswith(norm(path(root,entries['.agent/current.md']["preimage"]).read_bytes())), "historic prompt changed")
    print("PASS chronological cumulative document prefixes and historic prompt")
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
        need(sha(Path(base_zip).read_bytes()) == BASE_SHA, "base ZIP SHA256 mismatch")
        print("PASS exact received base archive SHA256")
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
