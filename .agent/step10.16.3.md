# Phase 10 — impl16.3: precise campaign budget on Windows

- Base: impl16.2 full ZIP.
- Scoped bugfix: Go `BudgetWei` numeric JSON is already persisted but Wallet edit was blank due to string-only parser.
- Accept exact native JSON integers; protect Web from JS precision truncation. Never use double for wei.
- Verify with `tool/verify_phase10_impl16_3_contract.py` and focused Flutter tests. Do not send transactions or update an existing campaign while testing.
- Recheck actual campaign ID `sctest1-pilot-1`, no assumption of `sctest1-pilot-01`.
- Keep Faucet modifications independent.
