# SCAVIUM Wallet Phase 10 — impl17 campaign funding 6562

- Source of truth: Wallet full ZIP impl16.3.
- Cross-project reference: Faucet Impl26 DEV 6562.1 funding contract (read only).
- Implement strict BigInt-only funding DTO, fresh-signed owner GET and future confirmed-deposit POST.
- Wire a campaign-specific read-only financial panel and guarded preparation UI into `My campaigns`.
- Keep funding GET gated until Faucet TESTNET 6562 deployed; keep deposit POST independently blocked until authorization. No transfer, campaign activation, or claim.
- Run Flutter focused tests and analyze on user Windows; no heavy general suite.
- Run static checks and verify incremental SHA256. See `docs/phase10_impl17_funding_panel_handoff.md`.
