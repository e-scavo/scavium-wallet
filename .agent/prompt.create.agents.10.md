# Prompt — Create SCAVIUM Wallet Phase 10 Agent Steps

Create small, auditable Copilot/Codex steps for SCAVIUM Wallet Phase 10.

Rules:
- ZIP is the only source of truth.
- Flutter/FVM project, not Go tooling.
- First document the complete phase contract.
- Then implement the full phase in one iteration.
- Do not reconstruct Faucet challenge messages client-side.
- Sign exactly the returned `message` field.
- Use the real Faucet JSON contract from `scavium-netgen/cmd/scavium-faucet`.
- Deliver only partial ZIP files with changed/new files.
