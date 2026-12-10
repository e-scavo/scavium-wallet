# Phase 10 — impl21.2

Repair the obsolete panel test expectation introduced by the default-on
change in impl21.1. Assert mode-specific notice, manually enabled refresh,
disabled quotes without policy, absent send review without a quote,
disabled deposit registration, and no automatic HTTP or signature.

Do not change any production Dart, dependencies, historical manifests,
sender, journal or policy. Preserve all three default-on optional flags.
Verify the changed test under the default and explicit false using mocks.
Run focused Faucet tests, analyze and format where available.
Keep operational funding unauthorized until separately approved.
