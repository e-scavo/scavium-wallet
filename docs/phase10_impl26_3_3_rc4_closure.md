# Phase 10 / implementation 26.3.3 — RC4 functional and operational acceptance

Date: 19 December 2026. Authoritative full operator 26.3.2 ZIP SHA256 9fd5896cc6205b50b7409cd95419e29340b7bb154163b25c23071a3a090f0386; full operator 26.3.1 SHA256 5edc2bedac58820ab3c4400a481e14bc552f8f77654d16e676eb68c47523ad53. Operator and local 26.3.2 manifest 4/4 (2 exact, 2 EOL). Comparing full snapshots: no removals, three new documentation/manifest files and three Android Gradle wrapper files (gradlew, gradlew.bat, gradle-wrapper.jar); common files differ only by CRLF/LF except append-only current.md and commands.md. No changes in runtime logic, dependencies or existing tests. No key.properties or keystore in the delivery. Keep Gradle wrapper as received; no change to signing identity or release configuration. Web 26.3 deployed artifact remains unchanged, Faucet 6574 and contract 6572 r2 frozen.

## Acceptance record
| Gate | Decision | Evidence |
| --- | --- | --- |
| Windows Desktop | ACCEPTED | Prior signed review and operator functional tests. |
| Web | ACCEPTED | Prior deploy hashes and operator tests (copy, native/token MAX, fee-inclusive balance rejection, owner isolation, contract discovery). |
| Linux Desktop | ACCEPTED | Prior operator full runtime confirmation and onboarding/unlock/Home/Send screenshots. Successful build transcript not supplied. |
| Real native SCV and ERC20 transfers | FUNCTIONAL PASS (operator) | Operator explicitly confirms both real transfer types work, repeated confirmation in this turn. No hash or dual RPC verifier transcript supplied: independent receipt verification remains NOT EXECUTED here. |
| Android release | PASS | Operator final console: assembleRelease 710.4 s, Built build/app/outputs/flutter-apk/app-release.apk (64.0 MB). Earlier missing storeFile and missing JKS resolved locally, NDK 28.2.13676358 installed. Not an application defect established; Java 8 source/target deprecation warnings nonfatal. No APK hash/certificate verification performed here. |
| Android device | ACCEPTED (operator) | Operator explicitly confirms installed and tested the entire Wallet, everything works. Not independent device automation. |
| VM regression and analyzer | PASS (prior) | 486 PASS, one browser-only skip, analyzer clean; runtime source and tests unchanged modulo EOL. |
| Browser-specific Flutter regression | BLOCKED / NOT PASS | Operator reports Chrome invocation hung for more than 30 minutes. No test output or phase of hang supplied; cannot establish cause, nor assert browser test passed. Actual Web functional acceptance retained independently. Do not retry unbounded command. |
| iOS | DEFERRED | Previously agreed. |
| RC4 implementation and functional acceptance | COMPLETE | No open demonstrated application defect; all four target platforms accepted functionally. |
| Formal unconditional RC4 technical closure | CONDITIONAL | Recommend explicitly deferring the blocked browser-only regression and the unavailable receipt evidence to a separate non-blocking technical verification track, retaining both as OPEN evidence obligations. Operator authorization for that exception is still required; no Mainnet claim. |

## Internal validation
Fresh offline 26.3.2 receipt verifier mock tests 12 PASS; release preparation 7 PASS; mock POSIX deploy 6 PASS; Node bootstrap and both CAPTCHA bridge suites PASS (including 20 readiness scenarios); documentary fixtures 96 HTTP/10 intents/26 negatives/6 sequences PASS. Local offline SDK lacks Flutter Web SDK; no new Chrome runtime/build, Android build, live transfer or deployment run by assistant. No source changes introduced by 26.3.3. Historical acceptance logs remain immutable.

## Residual evidence (no new transactions)
Do not repeat Web, Linux, Windows or Android functional tests or rebuild solely for this acceptance checkpoint. Do not clear storage, disable focus lock, change signing secrets, or redeploy. If original public hashes or verifier transcript are available later, use the existing read-only verifier against the existing prescribed pair; if amounts/directions differ, assess those existing transactions; never resend. The Chrome test is supplemental and not equivalent to actual deployed Web acceptance. Optional later diagnosis: obtain console output from a small isolated named test in Chrome, stop after a bounded manual interval, note whether launch/compile/load/test execution is reached. The local offline Flutter SDK cannot reproduce it. Do not infer caused by Chrome, FVM, SDK, firewall or test code until evidence obtained. Do not modify security behavior to get a green test. 
The user can accept functional RC4 closure with the two explicitly retained evidence limitations; otherwise keep formal gate conditional until evidence arrives. This is not a Mainnet or iOS release certification, and does not change Faucet implementation 26 or X.5.
