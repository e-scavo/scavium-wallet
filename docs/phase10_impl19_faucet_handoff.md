# Faucet dependency handoff — Wallet Phase 10 impl19 / Faucet DEV 6563.1

This is a proposal for the independent Faucet implementation line, not an implemented API or an authorization to move funds. Current public `/api/v1/config`, `/api/v1/tokens`, `/api/v1/address/{address}/status` and owner funding endpoints were inspected in the 6563.1 source. Funding snapshot contains shared balances, not a trusted receiver address. Public catalog does not identify a campaign's eligibility or token relationship. Wallet does not query admin.

## 1. Owner-scoped funding policy

Extend a real authenticated owner read contract (prefer the existing signed funding GET or a separately documented signed read). Return backend-authoritative chain ID, campaign ID, token ID, token contract, recipient for ERC20 and native gas, minimum canonical confirmations, whether each asset can currently be credited, and policy revision/expiry or equivalent rotation handling. Specify exact JSON types and error behavior. Bind identity and policy to the same campaign and verified owner; never accept an arbitrary client receiver. Distinguish shared distribution address from campaign credit. Document whether direct transfers only, zero value rejection, accepted address rotation and old-deposit recovery semantics. Do not expose keys or privileged configuration. Challenge must be fresh. Wrong owner must return 404 without private metadata.

Wallet must compare returned chain and token to active network/catalog, validate address and on-chain state, use fresh policy before transfer review and registration, compute transfer fee separately from future claim gas credit, and keep both assets separate. No broadcast until explicitly authorized. Faucet must independently verify canonical deposit, signer, contract, destination, amount, confirmation threshold, uniqueness and ledger. A read-only policy is not proof of funds or permission to broadcast.

## 2. Public-safe campaign compatibility

Provide a documented public read or preflight for an explicit token/campaign pair, with network, public eligibility, enabled/active window, exact amount and whether explicit campaign is mandatory. Do not return private owner data, invitation secrets, balances or internal budgets. Unknown, private and incompatible pairs must not be usable for public claim; specify distinctions consistent with privacy policy. Eligibility can still change; POST remains authoritative. Consider binding explicit token/native-default identity atomically to the claim intent to avoid default-policy rotation races. Wallet currently requires an explicit ID for all ERC20, validates its syntax, and relies on backend for semantic compatibility. No guessed route or fields are used.

## 3. Acceptance requested in Faucet DEV

Focused positive and negative tests for owner proof, wrong owner, missing/disabled/stale policy, receiver rotation, wrong chain/token, ERC20/SCV distinction, direct transfer receipts, finality, duplicate global hash, 201 snapshot pending and no credit replay; public campaign mismatch, disabled/private/unknown campaign, invalid token and default rotation. Provide API contract and concrete example shapes, test logs and DEV cut; separately identify deployed TESTNET version. No changes to Faucet are included in this Wallet ZIP. Real transfer, credit, activation and claim remain separately authorized.
