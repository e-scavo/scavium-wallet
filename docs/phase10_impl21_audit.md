# impl21 audit — candidate, Dart/Flutter validation blocked

- Exact input Wallet hash: `62a6a95e4015f23758d284eb24f572d80677c48174dfaa6408b75856626347f5`; independent Faucet hash:
  `65091cb367b50153fd6ac158e4045c7096bf7c44cc4f165c059fc76a71f18b67`. Neither archive changed.
- Original impl20 portable verifier and Python EOL tests rerun on an intact
  extracted copy, not the changed tree. The operator's 123/123 Flutter tests
  and clean Analyze refer to impl20 only.
- SDK source fragments, expected sizes 367001600 and 358230635 bytes, were
  initially 318210048 and 292257792 bytes, later 325484544 and 319422464.
  Repeated original manifest validation failed both parts; cache passed.
  Main container access returned ClientError. Exact Project raw materialization
  attempts were not authorized/available. Python environment was used for
  archive inspection and candidate edits; no partial SDK was extracted.
- New source manually cross-checked with web3dart 2.7.3 package source from
  the verified cache (signTransaction, sendRawTransaction, estimateGas,
  call and getTransactionCount), current Wallet repository, secure-storage
  adapter, deployment journal, owner proof and 6564 policy models.
- New tests cover separate recipients, expiry/rotation, exact amount,
  signed hash persistence, restart blocking, corrupt storage, scope and
  nonce mismatch, duplicate vs committed credit, mocked coordinator write
  failure/timeout/rotation/shortfall, and real RPC method through MockClient
  under explicit test opt-in. Existing deposit widget test now uses memory
  transfer storage. Existing policy/quote widget test rejects literal
  escaped newlines. None of these new Dart tests was executed here.
- New structural verification is an order/presence audit, not Dart compiler
  or runtime proof. Only Python EOL and integrity results may be reported
  as executable validation in this session.
- Conservative decisions: exact current shortfall only; one unresolved
  guided transfer per owner/chain, external pending deposit blocks funding
  for that campaign, no repeat of uncertain hash even after restart, no
  automatic resolution of missing receipts or global duplicate credit.
  Signed record without broadcast or a crash between local and secure
  credit acknowledgements can require manual review. Loading the editable
  recovery journal cannot release the secure transfer barrier. Broadcast gate defaults off
  and checks Testnet chain. Full operation remains unaccepted.
- No SDK/dependency updates, real network calls, production deployment,
  transfers, deposit registrations, claims, activation, Mainnet, or Faucet
  source edits were performed. No suite integral pesada.
