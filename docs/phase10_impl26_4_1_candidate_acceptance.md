# Phase 10 / impl26.4.1 — candidate acceptance checkpoint (19 December 2026)

## Base audit
Operator full 26.4 ZIP SHA256: 759343770e7fe5d4f3831bf8c3891bab969311d1bac1dfb745bea5faec49a048. Historical manifest independently found 12/14 exact/EOL; two differences compared with the delivered 26.4 files after CRLF normalization: tool/build.dart (three formatting hunks; four formatting expressions) and test/build_tool_version_test.dart (one conditional wrapping hunk). No changed tokens or string content. This explains the stop; remaining operator tests in the block did not execute. New delivery manifest describes the actual new cut, historical manifest retained, verifier not weakened. Format with actual package language version (pubspec SDK 3.7.2) before cut, not after manifest verification.

## Candidate integrity
The previous release asset assembly bound report label/platform/version and output checksums, but not the source binary bytes. Now build.dart streams SHA256 and records size_bytes for each nonempty published regular file after build/signing, before CI copying. Local-only directories are not hashed as files. The staged binary must match the corresponding report digest and length; projected sanitized report retains these two fields. Manifest schema 2; verify recomputes both the outer manifest/checksums and each report/binary relationship. Old schema 1 cannot pass as 2. Uses existing cryptography package; no new dependencies. The release workflow itself is unchanged in 26.4.1, and its existing assembler invocation automatically uses the stronger validator. This checks consistency, not authenticity or proof of a trusted signer; malicious rewriting of all unsigned metadata is not prevented. Do not hash artifacts manually to fabricate a build report.

## GitHub behavior and acceptance
26.4 deliberately pinned FVM Flutter 3.41.5, changed flat asset assembly, limited write permission to final job, and stopped manual branch dispatch from mutating a GitHub Release; tag builds can create a **draft**. It also avoided persisting CI signing overrides into pubspec and suppressed signer command output. These changes do affect future GitHub workflows. Nothing was pushed, run or published by this cut. Keep existing GitHub secrets and signing identities; no automatic tag, no public release. CI builds may fail because of SDK/credentials/trust and must be checked on the actual runner, not assumed PASS. Never share private key, keystore password, seed or PIN. The preexisting DEV-only MSIX credentials are not production signing material.

## Final acta (operator fills only actual evidence)
Version: 0.2.3+2; scope TESTNET chain 1987374788. Record exact candidate commit/run identifier, date, and below results; no live claim/transfer/deployment needed. No signature checks or real artifact builds performed by this offline cut.

| Acceptance item | Required evidence | Status |
| --- | --- | --- |
| New delivery verification and focused tests | Console exit codes and output | Pending operator |
| GitHub manual branch run | Intended commit and run identifier; all jobs successful; verified flat 8-file candidate retained; no GitHub Release published | Pending operator |
| APK | Candidate SHA256, Android signature verification and expected certificate fingerprint, update/install check with same trusted signing identity | Pending operator |
| AAB | Candidate SHA256, JAR signature verification and expected upload certificate fingerprint; no store publication needed | Pending operator |
| MSIX | Candidate SHA256, signature validity and expected signer/publisher identity; trust on target or record restricted TESTNET distribution explicitly | Pending operator |
| Linux | Existing accepted bundle packaged with packer, archive SHA256 and clean extracted launch with required dependencies, existing wallet data not deleted | Pending operator |
| Web | Preserve already accepted deployed release/hash evidence; no mandatory redeploy | Historical accepted |
| RC4 functional | Windows, Web, Linux, Android and real transfers accepted; Chrome hang and independent dual RPC receipts explicitly deferred earlier; iOS deferred | Closed with exceptions |

Candidate verification: extract downloaded workflow artifact into an empty directory, run `python tool/release_assets_26_4.py verify --directory <directory> --version 0.2.3+2`. On Linux also compare SHA256SUMS.txt using sha256sum -c. For signatures use the installed Android SDK apksigner verify --print-certs on APK, JDK jarsigner -verify -verbose -certs on AAB plus known expected signer comparison, and Windows SDK signtool verify /pa /v on MSIX plus expected certificate identity and actual target trust. Do not equate self-signed developer certificate or checksum verification with public trust. Return only non-secret output, hashes, expected certificate fingerprints and result. If no trusted public signing certificate yet, restricted TESTNET acceptance requires explicit operator decision, separate from public distribution.

## Progress
RC4 functional scope 100% by accepted history; release-readiness milestone count 4/5 = 80%, fifth (distribution evidence) partially implemented, not accepted. 26.4.1 code and offline validation reduce remaining technical uncertainty but do not increase count of accepted gates. No changes to app runtime, frozen 6572 r2 contract, Faucet 6574, workflow YAML, version, or release key. Historical Faucet X.5 82% remains distinct. Phase 10 acceptance requires actual evidence or explicit scope/exception decisions, not a fabricated all-green result.
