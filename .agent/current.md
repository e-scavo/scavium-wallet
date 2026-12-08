# SCAVIUM Wallet — Current work: Phase 10 impl9 owner ERC-20 on-chain intake

Source of truth is the **full operator ZIP** `scavium-wallet-10.impl8.zip` (the prior impl8 partial is already applied in that tree). Independent read-only Faucet reference: Impl26 PhaseX DEV 6558. Never merge repositories or add global Faucet admin abilities to Wallet.

The operator reported `flutter analyze` no issues and full `flutter test` 116/116 PASS on impl8. This does **not** establish live Testnet owner-operation acceptance.

Impl9 groups several connected features: chain-ID/code/strict metadata inspection before registration, advisory owner() hint, max-five-minute inspection and exact metadata gate before signing, local Wallet token import from real read results, and read-only public-catalog confirmed handoff into a campaign draft. No contract is deployed and no Faucet backend source is changed. See `.agent/step10.7.0.md`, `docs/phase10_impl9_handoff.md` and `tool/verify_phase10_impl9_contract.py`.

Status: Wallet source implementation is consolidated for scoped Flutter/operator validation. No Flutter or Dart SDK exists in the assistant runtime, so structural verification cannot be claimed as compilation or device acceptance. Continue with the full updated ZIP after application; separate Faucet 6559+ needs owner status/history, POST owner listing, exact 256-bit amounts, and provisional discovery. Contract deployment requires audited artifacts and explicit Testnet write approval.
