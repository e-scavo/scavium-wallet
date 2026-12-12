# SCAVIUM Wallet Phase 10 — step 10.24.1.1

## Source of truth

- Applied operator ZIP: `scavium-wallet-impl24.1.implementado.zip`.
- SHA256: `0b09647b0da2bb73887860deb5d3cec705b29dfcff61d6df1746799f15d2bed8`.
- Faucet 6569.2 is unchanged. No backend or Testnet action.

## Blocker: Windows My Faucet resources cannot be used

A new fourth tab was added in impl24 (`My tokens`) without increasing
`DefaultTabController(length: 3)`. Flutter throws repeated scheduler assertions
that the TabBar has four tabs and TabBarView has four children. This error can
be triggered by normal navigation and resizing even though `flutter analyze`
passes. Stop live owner acceptance until corrected and locally verified.

## Exact corrective scope

1. Derive controller length and the TabBar label list from one `const` list;
   keep the four TabBarView children in the corresponding order.
2. Restore the selected tab safely in range 0..3, including the fourth tab.
3. Constrain the owner summary/recovery header to a scrollable region so a
   shorter desktop window keeps the TabBar and tab body accessible. Do not
   hide or discard the owner-mutation recovery controls.
4. Add an actual Flutter widget regression: prove it fails on the unmodified
   ZIP, then passes at multiple desktop sizes and all four tab selections;
   assert that resizing does not invoke HTTP or wallet signing. Test also
   access to pending owner mutation recovery controls at short heights.
5. Keep existing API, journals, financial amounts, claim protection and
   Flutter dependencies untouched. Add docs and a new incremental verifier.

## Acceptance

- Flutter analyze: zero issues.
- Owner responsive/widget test and owner catalog/integration regressions PASS.
- Claim/policy and funding disabled focal regressions PASS.
- Full Faucet suite on operator Windows (the old Windows suite was 200 cases).
- Manual navigation/resizing on Windows does not reproduce any assertion.
- Incremental ZIP only files modified/created, tested reconstruction against
  authoritative ZIP, original 24.1 audit and manifests unchanged.
- No new claim, deposit, token deployment or owner mutation without separate
  authorization.
