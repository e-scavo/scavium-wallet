#!/usr/bin/env python3
"""SCAVIUM Wallet Phase 10 impl24 delta/retained SHA and structural guard."""
import argparse
import hashlib
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
MANIFEST = ROOT / "docs" / "phase10_impl24_delivery_manifest.json"


def digest(data):
    return hashlib.sha256(data).hexdigest()


def normalized(data):
    return data.replace(b"\r\n", b"\n").replace(b"\r", b"\n")


def verify_row(row):
    rel = row["path"]
    if rel.startswith("/") or ".." in Path(rel).parts:
        return False, "INVALID PATH", rel
    file = ROOT / rel
    if not file.is_file():
        return False, "MISSING", rel
    payload = file.read_bytes()
    if digest(payload) == row["sha256"]:
        return True, "EXACT", rel
    if row["text"] and digest(normalized(payload)) == row["normalized_sha256"]:
        # For text, accept EOL transformation only, not formatting/content.
        return True, "EOL", rel
    return False, "DIFFERENT", rel


def structure_checks():
    def source(name):
        return (ROOT / name).read_text(encoding="utf-8")

    client = source("lib/features/faucet/data/faucet_client.dart")
    catalog = source("lib/features/faucet/domain/faucet_owner_catalog.dart")
    intent = source("lib/features/faucet/domain/faucet_owner_mutation.dart")
    journal = source("lib/features/faucet/data/faucet_owner_mutation_journal.dart")
    repository = source("lib/features/faucet/application/faucet_owner_catalog_repository.dart")
    public = source("lib/features/faucet/presentation/faucet_public_catalog_panel.dart")
    owner = source("lib/features/faucet/presentation/faucet_owner_screen.dart")
    tokens = source("lib/features/faucet/presentation/faucet_my_tokens_panel.dart")
    tools = source("lib/features/faucet/presentation/faucet_owner_campaign_tools.dart")
    status = source("lib/features/faucet/presentation/faucet_owner_mutation_status_panel.dart")
    faucet = source("lib/features/faucet/presentation/faucet_screen.dart")
    test = source("test/features/faucet/faucet_owner_catalog_6569_test.dart")
    return [
        ("Faucet 6569 public catalog paths",
         "/api/v1/catalog/tokens" in client and "/api/v1/catalog/campaigns" in client),
        ("signed owner-scoped GET routes",
         all(x in client for x in ["/api/v1/wallet/tokens", "/api/v1/wallet/token-registrations",
             "/invitations", "/allowlist", "/claims", "wallet_signature", "wallet_challenge_id"])),
        ("exact decimal strings in new catalog",
         "catalogWei" in catalog and "validOwnerWei" in catalog and "double.parse" not in catalog),
        ("publication separate from curation and distribution",
         all(x in catalog for x in ["published", "curationStatus", "distributionEnabled"])),
        ("public discovery is read only",
         "publicCampaigns" in public and "publicTokens" in public and ".submit(" not in public),
        ("existing live compatibility gate retained",
         "_checkCompatibility" in faucet and "_compatibility?.publicEligibleNow != true" in faucet),
        ("only allowlisted mutation routes",
         all(x in intent for x in ["^/api/v1/wallet/tokens/", "/invitations", "/allowlist",
             "'PUT'", "'POST'"]) and "admin/" not in intent),
        ("cryptographic intent key and digest",
         "Random.secure()" in intent and "keccakUtf8" in intent and "digest" in intent),
        ("secure storage before network send",
         "writeAndVerify" in journal and repository.index("journal.prepare(intent)") <
         repository.index("proofService.createProof(intent.ownerAddress)") <
         repository.index("client.mutateOwnerCatalog(intent, proof)")),
        ("exact saved request used for explicit retry",
         "return submit(saved" in repository and "retrySaved" in status and
         "Review retry of saved owner operation" in status),
        ("uncertain outcome remains pending",
         "journal.acknowledge(intent)" in repository and
         "No one-use signatures are written" in journal and
         "do not create a replacement" in status),
        ("lock and account checks in owner screens",
         "appLockStateControllerProvider" in status and
         "appLockStateControllerProvider" in tokens and
         "appLockStateControllerProvider" in tools),
        ("owner audience and history UI",
         "FaucetOwnerCampaignTools" in owner and
         all(s in tools for s in ["Create invitation", "Load allowlist", "Load owner claim history"])),
        ("owner token metadata / records UI",
         "FaucetMyTokensPanel" in owner and
         "Load my registrations" in tokens and "distributionEnabled" in tokens),
        ("new mock regressions",
         all(s in test for s in ["unknown outcome survives restart",
             "failure to persist prevents any challenge", "owner catalogs each consume a fresh proof"])),
    ]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--check-delivery", action="store_true")
    args = parser.parse_args()
    manifest = json.loads(MANIFEST.read_text(encoding="utf-8"))
    ok = True
    checks = structure_checks()
    for title, outcome in checks:
        print(f'{"PASS" if outcome else "FAIL"}: {title}')
        ok &= outcome
    print(f"impl24 static checks: {sum(x for _, x in checks)}/{len(checks)}")
    if args.check_delivery:
        delta = manifest["delta"]
        retained = manifest["retained"]
        for title, rows in [("incremental", delta), ("retained baseline", retained)]:
            if len({r["path"] for r in rows}) != len(rows):
                print("FAIL: duplicate manifest paths")
                ok = False
            exact = eol = failed = 0
            for row in rows:
                passed, mode, name = verify_row(row)
                exact += passed and mode == "EXACT"
                eol += passed and mode == "EOL"
                failed += not passed
                if title == "incremental" or not passed:
                    print(f'{"PASS" if passed else "FAIL"} {mode}: {name}')
            print(f"{title}: exact={exact}, EOL={eol}, failed={failed}, total={len(rows)}")
            ok &= failed == 0
        if set(r["path"] for r in delta) & set(r["path"] for r in retained):
            print("FAIL: retained and incremental manifests overlap")
            ok = False
    if not ok:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
