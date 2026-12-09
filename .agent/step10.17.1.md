# .agent/step10.17.1.md — Wallet funding API read-only defaults on

Base: Wallet impl17 cumulative. Do not mix Faucet Go source with Wallet ZIP.

1. Change only `FAUCET_FUNDING_API_6562_ENABLED` read-only flag to optional
   with `defaultValue: true`.
2. Preserve distinct `FAUCET_FUNDING_DEPOSIT_REGISTRATION_ENABLED` default false.
3. Refresh remains explicit and proof-bearing; expanding the panel must never
   issue a request. Preserve owner scope, PIN UX, 404 semantics and no auto retry.
4. Update widget tests and historical structural verifier to the new default;
   add strict impl17.1 verifier. Keep prior checks on signers, deposits, money.
5. Update old handoff and commands where the old default is discussed.
6. Verify incremental archive SHA256 and focused Flutter tests (local Windows).
7. No live deposit, transfer, campaign activation, claim, or faucet deployment.
