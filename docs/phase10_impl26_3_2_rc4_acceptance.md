# Phase 10 / implementation 26.3.2 — RC4 acceptance consolidation

## Baseline and scope (19 December 2026)
Full operator 26.3.1 ZIP SHA256 5edc2bedac58820ab3c4400a481e14bc552f8f77654d16e676eb68c47523ad53. Manifest 6/6 EXACT. Compared full 26.3 to full 26.3.1: five added files, two modified (.agent/current.md and .agent/commands.md), no removals, no application/build/dependency changes. Thus the already deployed Web 26.3 artifact remains authoritative (wallet-impl26.3-20261219T080942Z; release b08902031eda8ded587fa1102a408667d3366eb7b441001a6cc17d789281613a; JS 74a56e886f0d745ec1181a1ccd7a8ea7221142f1a07816000478a712fbd31955). Windows and Linux source synchronization logs show main = origin/main at 68a9f13b2ae564288765f97a2637dba9dc27ac80. No Git operation performed here. Frozen Faucet 6572 r2 / backend 6574 unchanged; no Mainnet or new economic action authorized.

## Acceptance matrix
| Gate | State | Evidence |
| --- | --- | --- |
| Exact SCV and token balances, copy, native MAX, ERC20 MAX and fee review | ACCEPTED | Desktop 26.3 screenshots, Web 26.3.1 operator confirmation; full native balance 0.987654318400234000, fee 0.000000000021000000, MAX 0.987654318379234000; token MAX 996.877 SCTEST1, maximum network fee 0.000000000034810000 SCV. |
| Native full balance including fee rejected | ACCEPTED (operator) | Operator explicitly confirmed on Web; no screenshots requested because focus change locks Wallet. |
| Owner catalog/contract tracking and journals | ACCEPTED | Previous Web A and B screenshots and Desktop A local journal; no remote journal promise. |
| Real SCV + ERC20 send | OPERATOR PASS; receipt evidence PENDING | Operator reports real transfers done. No transcript/tx hashes for these transactions in available uploads or current ZIP. Obtain existing verifier output only; do not resend. |
| VM regression and analyzer | PASS (prior local and unchanged code) | 486 passed, one browser-only skip, clean analyzer. Fresh 26.3.1 manifest and 12 verifier mock tests PASS; documentary fixtures PASS (96 HTTP, 10 intents, 26 negatives, 6 recovery sequences). |
| Chrome-specific test | PENDING supplemental regression | Complete SDK available on operator Linux according to flutter doctor; run targeted test only. |
| Linux desktop | ACCEPTED (operator runtime; successful build log not supplied) | Linux screenshots demonstrate keyring setup, onboarding, creation, unlock, Home with correct chain/RPC, Send/MAX control. Operator confirms full Wallet works. Initial build log failed due to missing linker (ld.lld/ld in LLVM 18); subsequent screenshots demonstrate running app. No evidence of funded transfer on Linux and none required. Record successful build log if already available, no repeat for screenshots. |
| Android release + device smoke | PENDING | Linux doctor reported SDK 29.0.2, requires 36; licenses incomplete. Existing Windows Android environment preferable if configured. Existing repo requires release keystore configuration; never change signing identity, disclose signing data, uninstall, clear storage or generate replacement signing material for acceptance. |
| iOS | DEFERRED | Already agreed. |
| RC4 final | OPEN | Receipt verification and Android gate/explicit deferral; Chrome run recommended to resolve skip. |

## Internal validation
No new Dart source, binary, schema, API, backend, policy, storage, release version, build or deploy. 26.3.2 affects documentation only. New manifest and ZIP replay validated against unmodified received base. Full suite not repeated because all runtime Dart and test files byte-identical across full 26.3 and 26.3.1; prior integral 486 PASS/1 skip is retained, not newly executed. Real TESTNET receipts, Linux build and Android runtime not executed here. Do not equate operator functional acceptance with independent chain receipt verification or Mainnet readiness.

## Remaining action (no new transfers)
See last commands block. Supply the original verifier output or invoke the unchanged verifier with the two existing hashes. If output is NOT PASS, preserve hashes, do not repeat or modify amounts; diagnose discrepancy. Successful verifier output records two RPCs, block inclusion, confirmations and actual fee; compare to review and balances. If actual transfer details differ from prescribed test, report them for assessment rather than sending again. Run browser test once. Build signed Android release and smoke on an existing controlled device without touching any existing wallet balance/keys. If Android unavailable, operator may explicitly defer it as a platform limitation; never call that Android PASS. No Web redeploy or Linux re-test required. After receiving these results, record RC4 final acceptance with explicit limitations.

Linux installation note (operator evidence, Ubuntu 24.04.5): full Flutter desktop tooling and LLVM linker must be present on build host; runtime needs GTK, libsecret and a working Secret Service/keyring session. Initial linker failure is a host prerequisite, not established application defect. Keyring password belongs to OS keyring, distinct from Wallet PIN/backup password. No disabling secure storage for convenience.
