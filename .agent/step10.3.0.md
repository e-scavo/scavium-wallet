# Agent Step 10.3.0 — Wire Faucet UX, Dashboard Entry, and Routing

Scope:
- Add Faucet route.
- Expose Faucet from Dashboard quick actions as a user-facing wallet function.
- Do not keep Faucet as the primary Settings entry point.
- Add Faucet screen for active account claim flow.
- Add dynamic token selector/dropdown and empty/unavailable catalog fallbacks.
- Keep optional claim metadata bounded and explicit.

Validation:
- Route classification includes Faucet as an action route.
- Dashboard renders Faucet alongside Send, Receive, Assets, Accounts, History, Copy, and Explorer.
- Settings no longer owns the primary Faucet entry point.
- Faucet screen handles catalog loading, empty catalog, catalog error, claim loading, success, and safe errors.
