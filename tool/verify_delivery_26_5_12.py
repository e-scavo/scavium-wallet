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
import tempfile

ROOT = Path(__file__).resolve().parents[1]
MANIFEST = 'docs/phase10_impl26_5_12_delivery_manifest.json'
REPO = 'scavium-wallet'
BASE_SHA = '167847348abfae0486a0826cdfc82921c419c4c8bef5b5397fef9d6c85e1f64f'
REGISTER = "docs/scavium_coordination_register.md"
SHARED = ('docs/scavium_coordination_register.md', 'docs/scavium_testnet_community_gate.md', 'docs/scavium_testnet_tester_guide.md', 'docs/scavium_testnet_rc_evidence_6579.md', 'docs/scavium_testnet_rc_evidence_6580.md', 'docs/scavium_testnet_rc_evidence_6581.md', 'docs/scavium_testnet_rc_evidence_6582.md', 'docs/scavium_testnet_rc_evidence_6583.md', 'docs/scavium_testnet_rc_evidence_6584.md', 'docs/scavium_mainnet_readiness_6584.md', 'docs/scavium_mainnet_evidence_6585.md', 'docs/scavium_mainnet_readiness_6585.md', 'docs/scavium_mainnet_evidence_6586.md', 'docs/scavium_mainnet_readiness_6586.md', 'docs/scavium_mainnet_evidence_6587.md', 'docs/scavium_mainnet_readiness_6587.md')
PEER_REPO = 'scavium-netgen'
PEER_MANIFEST = 'docs/scavium-faucet/SCAVIUM_Faucet_Impl26_CAMBIOS_Corte6587.json'
CONTRACT = 'docs/faucet6572_contract/SCAVIUM_Faucet_Impl26_CONTRATO_OWNER_ECONOMICO_Corte6572.md'
CONTRACT_SHA = "9e292cfa66df0207ecba84963f674a98275126c023fac66905d2a7119b7df973"
CUT = '26.5.12'
REGISTER_SHA = '30f5ec1e2f0298487b422358cea79253adebe4bbbe0468d6e56ffade8d61ffa9'
EXPECTED = ['.agent/commands.md', '.agent/current.md', '.agent/step10.26.5.12.md', 'docs/history/26.5.12/.agent/commands.md.original.txt', 'docs/history/26.5.12/.agent/current.md.original.txt', 'docs/history/26.5.12/docs/phase10_scavium_wallet.md.original.txt', 'docs/history/26.5.12/docs/release.md.original.txt', 'docs/history/26.5.12/docs/scavium_coordination_register.md.original.txt', 'docs/history/26.5.12/docs/scavium_testnet_community_gate.md.original.txt', 'docs/phase10_impl26_5_12_fencing_coordination.md', 'docs/phase10_scavium_wallet.md', 'docs/release.md', 'docs/scavium_coordination_register.md', 'docs/scavium_mainnet_evidence_6587.md', 'docs/scavium_mainnet_readiness_6587.md', 'docs/scavium_testnet_community_gate.md', 'tool/verify_delivery_26_5_12.py']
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
    old_manifest = 'docs/phase10_impl26_5_11_delivery_manifest.json'
    old_verifier = 'tool/verify_delivery_26_5_11.py'
    need(sha(path(root, old_manifest).read_bytes()) == 'd9478bc68024e629c5179fa818e1149a8266bdb84a1d50998cff17383d37538c', "prior manifest changed")
    old_src = path(root, old_verifier)
    need(sha(old_src.read_bytes()) == 'c79bb87b974d5bff0f2dcbac2de7d1ff8c1b7de8dd93ee7dccda56abb1d9ad92', "prior verifier changed")
    spec = importlib.util.spec_from_file_location("prior_seal_26_5_8", old_src)
    prior = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(prior)
    # Copy only the previous sealed inventory and referenced public docs.
    # This avoids reading .git, signing secrets, build output or user data.
    prior_names = {CONTRACT, *SHARED[:-2]}
    for revision in range(3, 12):
        name = f"docs/phase10_impl26_5_{revision}_delivery_manifest.json"
        prior_names.add(name)
        old = json.loads(path(root,name).read_bytes())
        prior_names.update(e["path"] for e in old["files"])
    previous_register = path(root, entries[REGISTER]["preimage"]).read_text(encoding="utf-8")
    for line in previous_register.splitlines():
        if "| Wallet: " in line:
            prior_names.add(line.split("| Wallet: ",1)[1].split(" |",1)[0])
    with tempfile.TemporaryDirectory(prefix="scavium-prior-26_5_10-") as directory:
        view = Path(directory).resolve()
        for name in sorted(prior_names):
            source = entries[name]["preimage"] if name in entries and entries[name]["action"] == "modified" else name
            destination = path(view,name)
            destination.parent.mkdir(parents=True,exist_ok=True)
            destination.write_bytes(path(root,source).read_bytes())
        prior.verify(view, strict=strict)
    print("PASS prior seal with full preimages")
    order = {'.agent/commands.md': (69062, 'a723597893b9a75f8a8f5f3c29fa7c37d1b160f43724fda8a29773c128312106'), 'docs/phase10_scavium_wallet.md': (22160, '59bc5122fa9943e4c689efde5208c9e6ea8eee252f46bf1360863ff5dcf2a72d'), 'docs/release.md': (31837, '091c73b4c8279c0bac8feb5dd9f7d38bf7ab7f229196eb463db94411d9305516'), 'docs/scavium_testnet_community_gate.md': (17062, 'e1a0939691eec3be34c08a9edb72ffcc93767b7fc6c4b8d113043f5f794a405b')}
    for name, (old_size, old_sha) in order.items():
        doc=norm(path(root,name).read_bytes())
        need(sha(doc[:old_size])==old_sha, "cumulative document order mismatch: "+name)
    need(norm(path(root,'.agent/current.md').read_bytes()).endswith(norm(path(root,entries['.agent/current.md']["preimage"]).read_bytes())), "historic prompt changed")
    print("PASS chronological cumulative document prefixes and historic prompt")
    old_register=norm(path(root,entries[REGISTER]["preimage"]).read_bytes()).decode()
    new_register=norm(path(root,REGISTER).read_bytes()).decode()
    heading="## 8. Registro de decisiones (append-only)"
    need(new_register.split(heading,1)[1].startswith(old_register.split(heading,1)[1]), "historical decisions changed")
    data=norm(path(root,REGISTER).read_bytes())
    need(sha(data)==REGISTER_SHA, "shared register identity mismatch")
    text=data.decode()
    found=re.findall(r"^\| ((?:F|W|J)-\d\d) \|",text,re.M)
    need(len(found)==len(set(found)) and found==IDS, "pending IDs mismatch")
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
