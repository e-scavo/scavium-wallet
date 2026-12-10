# Impl21.3 candidate audit

- Inherited signing, raw RPC sender, default flags, canonical inspection and
  secure storage implementation remain unchanged.
- New typed reconciliation response and signed GET, exact identity and amount.
- Separate manual reconciliation action and local persistence with CAS,
  global-in-process hash gate and state-preserving history.
- 422 remains blocked; only authoritative absence plus fresh inspection,
  consent and another GET can prepare a new registration.
- Positive exact-scope credit may repair both journals without a POST.
- New mock test source covers ERC20/SCV identities, malformed/error responses,
  legacy v1 records, stale CAS, failed storage, 422, already credited,
  concurrent credit and UI no-auto-write behavior.
- Flutter SDK fragments do not match provided SHA256; Dart Format/Analyze and
  Flutter tests were not run. No claim of production acceptance.
- The GET contract is a proposed 6566 interface pending backend confirmation.
- No operations against live RPC/Faucet or changes to the backend.
