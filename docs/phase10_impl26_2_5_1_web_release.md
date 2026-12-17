# Phase 10 impl26.2.5.1 — Flutter Wasm dry-run

Operator evidence: Windows 26.2.5 manifest 29/29 (17 exact, 12 newline equivalence); frozen contract verifier PASS; analyze clean; 110 focused Flutter tests PASS, one skipped; Python 2 PASS; Node executable unavailable; JS Web build succeeded. The post-build preparation failed at "Expected JS-only Flutter build", consequently wallet-release.txt was not generated. Do not deploy the unprepared archive SHA256 0a436e5eb4e0465d257a7b83064b4ec889a29a120d1ff83950ea8bd32db76f1a.

Root cause supported by local pinned Flutter 3.41.5 SDK:
- packages/flutter_tools/lib/src/commands/build_web.dart: JS compiler plus optional WasmCompilerConfig(dryRun: true).
- packages/flutter_tools/lib/src/build_system/targets/web.dart: Dart2WasmTarget.buildConfig returns {} in dry-run; WebReleaseBundle collects all buildConfig maps and writes them into the compiled bootstrap.
- Previous preparation rejected every descriptor without compileTarget=dart2js. The exact deployed operator bootstrap was not provided; the error and SDK behavior identify the expected failure.

Corrective change: require precisely one valid dart2js main.dart.js entry, optionally one exact empty object; reject non-object, unknown, multiple executable, actual Wasm and malformed configurations. Remove the empty entry from the final compiled bootstrap, preserving other config properties. Hash actual normalized bootstrap bytes before writing release marker. Already valid JS bootstrap bytes remain untouched. Re-preparation is deterministic and idempotent. No source bootstrap, Dart, isolated bridge, cryptographic, database, economic contract, Nginx or key/storage change. The existing successfully compiled build can be reused.

Validation: Python six tests covering SDK-shaped configurations, both descriptor orderings, idempotency, main JS unchanged, CRLF, bad and real Wasm rejected without file mutation, incomplete builds and release content changes. Node bootstrap/worker and both CAPTCHA suites pass internally. Real Windows build comes from operator evidence; real browser migration remains pending. Earlier historical manifests remain unchanged.

Apply incremental on top of 26.2.5. Run .agent/commands.md 26.2.5.1 commands, stopping at each failed command. No rebuild needed if build/web is intact. Use the newly prepared archive and inspect effective HTTPS cache policy before deploying using existing helper. Never clear browser or site storage.
