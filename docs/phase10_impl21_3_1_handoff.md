# Wallet Phase 10 impl21.3.1
Base: `scavium-wallet-impl21.3.implementado.zip` SHA256 `3d464d9b9e4365c4d161910e16cce6aa845617fce61eb607058c6e8eebbf8b1f`.

Apply incremental over that exact applied base. No deletions. Existing
journal storage keys and contents remain compatible. No sender or API change.
Historical 21.3 manifest is not rewritten; verify with
`python tool/verify_phase10_impl21_3_1_contract.py --check-delivery`.
Current delta and retained 21.3 files have separate manifests. Run the
commands in `.agent/commands.md`.

Faucet 6566 definitive API comparison and operational acceptance remain open.
Do not delete the existing journal, send more funds, submit a deposit, activate
the campaign or claim as part of local testing.
