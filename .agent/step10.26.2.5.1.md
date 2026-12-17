# Phase 10 impl26.2.5.1 — Web dry-run descriptor compatibility

Base: 26.2.5. Fix preparation only; no Dart, economic contract, storage, Faucet, bridge or Nginx changes.
- Flutter 3.41.5 emits an empty build descriptor for optional Wasm dry-run. Accept exactly one executable dart2js descriptor and at most one empty descriptor; remove the empty descriptor before computing the release hash. Reject actual Wasm, malformed and ambiguous descriptors.
- Preserve the existing successful JS release build. Run the new manifest verifier and Python tests, prepare existing build/web again and recreate the archive only on success.
- Node tests are optional on Windows if Node is unavailable; internal validated results do not replace browser acceptance.
- See docs/phase10_impl26_2_5_1_web_release.md. Inspect server headers before deployment; no browser storage deletion.
