# Phase 10 / impl26.4.2 — Windows CI compatibility (19 December 2026)

## Authoritative base and observed run

Consolidated operator 26.4.1 ZIP SHA256 d6bb0480513c0e8d594a4c8497290ef67b5991dd3b03b8fd9d9ec111d6d9b6ce; operator main commit 6a03504. Independent offline manifest verification 9 EXACT, 2 EOL, 0 failed. The ZIP does not contain Git history; commit identity is operator evidence.

GitHub Actions Release run 50504510821, operator supplied Android/Windows logs, not independently downloaded from GitHub. Android transcript (SHA256 bea159e3b9a368fb6f739a84e7758d5782b23c3300414bd336ee880dd64f6447): AAB 51.0 MB and APK 67.1 MB built, version 0.2.3+2, reports emitted, four Android files uploaded, cleanup command executed. Artifact ID 17316548186, uploaded ZIP size 83481498 bytes and reported ZIP SHA256 1df763f1dca4a7df8412f4b820c0c78a13a13e3027484f87851a55d9cfb2b8f2. This is the uploaded ZIP digest, not a component digest or signer identity. Download link: https://github.com/e-scavo/scavium-wallet/actions/runs/50504510821/artifacts/17316548186 . Artifact bytes and signatures have not been independently verified here.

Windows transcript SHA256 996f229c6b25063794aa19080c26d721aa3bdfbc2a6597f1cb67ce7d7b088e61: Flutter dependency local_auth_windows 1.0.11, Visual Studio 18 Enterprise, MSVC 14.52.37025; experimental coroutine header rejects compilation with C2338 / STL1011 in local_auth_windows plugin. flutter build windows --release exits 1. MSIX package and final joint candidate not produced. No evidence of signing failure because that stage was not reached.

## Intervention

Windows-specific runner changed from windows-latest to windows-2022. GitHub runner-images migration announcement explicitly directs VS2022 consumers to that label; image README lists VS Enterprise 2022 17.x. References consulted 19 Dec 2026:
- https://github.com/actions/runner-images/issues/14017
- https://github.com/actions/runner-images/blob/main/images/windows/Windows2022-Readme.md

Preflight before restoring the MSIX certificate uses vswhere to locate the newest C++/CMake-capable installation including prereleases; requires installationVersion starting with 17., prints only version, fails before credentials if missing/nonmatching or discovery errors. This is a conservative environment check, not a guarantee of build success or an exact immutable MSVC patch. No compiler warning suppression, no package update, no authentication/runtime changes, no change to Flutter 3.41.5, pubspec, lockfile, version or release keys.

## Node.js 20 review

The Windows transcript explicitly warns actions/checkout@v4 targets Node20 but runs under Node24; Android logs also report Node20 deprecation, plus punycode deprecation in post-job cleanup. GitHub's 23 September 2026 notice states Node20 is no longer available and JavaScript actions run under Node24: https://blog.github.com/changelog/2026-09-23-node-20-is-no-longer-available-in-github-actions/ . The Android path completed with current action refs. The Windows failure is a C++ compiler incompatibility, not a JavaScript action failure. Retain all action refs in this narrowly scoped correction to avoid another unvalidated major-version migration before acceptance. Track eventual Node24-native action update as separate maintenance (verify compatibility for checkout, setup-java, upload/download-artifact, third-party actions). No insecure runtime opt-out, no warning suppression. This does not claim that deprecation warnings are resolved.

## Acceptance and evidence

Offline guards cover runner pin/preflight ordering, triggers and draft-only publication, Android path, Windows signing/cleanup, candidate dependency/assembly and action refs. YAML parsed independently; semantic comparison against original workflow requires no other differences. Focal asset and POSIX packer tests and frozen contract fixture checks. No Windows runner/pwsh or signed build performed in offline environment. The true acceptance test is a new complete manual Release run on main. Record preflight version, all 4 jobs PASS, candidate upload from that same run; do not mix artifacts from different runs. Verify eight-file candidate with tool/release_assets_26_4.py, independently validate APK/AAB/MSIX signatures and expected certificate identities and target trust, confirm controlled APK/MSIX runtime as applicable. Linux packer/launch on accepted real bundle remains required. Web acceptance remains historical; no replay of RC4 transfers or deployment. No tag, release, version increment, or public/store upload at this stage.

## Progress

Functional Phase 10 100% (RC4 closed with explicitly accepted exceptions); 4/5 accepted release readiness milestones = 80% by gate count, fifth partial (Android CI build confirmed, Windows and final candidate acceptance outstanding). Do not conflate milestone progress with estimated work remaining or historical Faucet X.5. iOS, blocked Chrome regression, independent dual-RPC receipt evidence remain deferred as agreed. No new Mainnet or public-distribution claim.
