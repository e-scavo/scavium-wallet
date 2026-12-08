# Step 10.8.0 — Complete local on-chain contract inventory and owner handoff

1. Preserve all implemented Phase 10 claim, proof, registration and campaign flows.
2. Save read-only inspected ERC-20 metadata separately for each wallet account and chain, with versioned local schema. Reject malformed or stale inspections. Never persist signatures.
3. Add a visible owner contract inventory; re-inspect before asset import. Require explicit acknowledgement on metadata/bytecode change.
4. Provide only a guarded handoff to registration (fresh inspection and signature required) and a campaign draft for matching active Faucet catalog tokens.
5. Keep Faucet backend unchanged and preserve admin/curation boundaries.
6. Add focused tests and independently inspect delivery hashes. Flutter build and live Testnet validation remain operator tasks.
