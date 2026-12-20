"""Publish only a new authorized tag push, after full candidate and draft download verification."""
import json
import os
import re
import subprocess
import sys
import tempfile
from pathlib import Path
from release_assets_26_5_5 import verify, sha

HISTORIC = {"v0.2.1", "v0.2.2", "v0.2.3"}

def authorize(env, event, version):
    tag = env.get("GITHUB_REF_NAME", "")
    if (env.get("GITHUB_EVENT_NAME") != "push" or env.get("GITHUB_REF") != "refs/tags/"+tag
        or not re.fullmatch(r"v\d+\.\d+\.\d+", tag) or tag in HISTORIC
        or tag != "v"+version.split("+")[0] or event.get("ref") != "refs/tags/"+tag
        or event.get("created") is not True or event.get("deleted") is not False
        or event.get("forced") is not False):
        raise ValueError("Only a new, non-historical version-matched tag push is authorized")
    return tag

def run(*args):
    return subprocess.check_output(args, text=True)

def remote_matches(tag, commit, run_command):
    ref = "refs/tags/"+tag
    rows = dict(line.split("\t")[::-1] for line in run_command("git", "ls-remote", "origin", ref, ref+"^{}").splitlines())
    if rows.get(ref+"^{}", rows.get(ref)) != commit:
        raise ValueError("Remote tag does not resolve to the checked-out commit")

def publish(directory, version, env, event, run_command=run):
    tag = authorize(env, event, version)
    verify(directory, version)
    repo = env["GITHUB_REPOSITORY"]
    commit = run_command("git", "rev-parse", "HEAD").strip()
    remote_matches(tag, commit, run_command)
    # List includes authenticated drafts. Any API failure aborts, never interpreted as absence.
    releases = json.loads(run_command("gh","api","--paginate","--slurp",f"repos/{repo}/releases?per_page=100"))
    if any(r["tag_name"] == tag for page in releases for r in page):
        raise ValueError("Release already exists; no overwrite or automatic retry")
    files = sorted(directory.iterdir())
    run_command("gh","release","create",tag,*map(str,files),"--repo",repo,"--verify-tag",
                "--draft","--prerelease","--latest=false","--title",f"SCAVIUM Wallet {tag} — TESTNET",
                "--notes","TESTNET only. Windows MSIX uses operator-approved self-issued certificate; public trust is not certified. Verify SHA256SUMS.txt. Not Mainnet.")
    draft = json.loads(run_command("gh","release","view",tag,"--repo",repo,"--json","isDraft,isPrerelease,tagName,assets"))
    if not draft["isDraft"] or not draft["isPrerelease"] or draft["tagName"] != tag:
        raise ValueError("Unexpected draft state")
    assets = draft["assets"]
    if len(assets) != len(files) or {a["name"]:a["size"] for a in assets} != {p.name:p.stat().st_size for p in files}:
        raise ValueError("Draft asset inventory or size mismatch")
    with tempfile.TemporaryDirectory() as temp:
        downloaded = Path(temp)
        run_command("gh","release","download",tag,"--repo",repo,"--dir",temp,"--pattern","*")
        verify(downloaded, version)
        if any(sha(p)!=sha(downloaded/p.name) for p in files):
            raise ValueError("Draft bytes differ from verified candidate")
    remote_matches(tag, commit, run_command)
    run_command("gh","release","edit",tag,"--repo",repo,"--verify-tag","--draft=false","--prerelease","--latest=false")
    print("TESTNET prerelease published from verified draft:",tag)

if __name__ == "__main__":
    publish(Path(sys.argv[1]),sys.argv[2],os.environ,json.loads(Path(os.environ["GITHUB_EVENT_PATH"]).read_text()))
