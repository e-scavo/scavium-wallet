# Agent Rules — SCAVIUM Wallet

## Execution Mode

- Code-only execution.
- Do not create, edit, rewrite, summarize, or reformat documentation.
- Do not modify `README.md`, `docs/**`, or any Markdown unless explicitly allowed.
- Work only from the real VSCode working tree.
- Do not assume files, APIs, or structures that are not present.
- Do not implement outside the active `.agent/current*.md` task.
- Prefer the smallest safe change.
- Preserve architecture, naming, routing, state management, and UI patterns.

## Command Execution Rules

- Do not execute build, validation, formatting, test, git write, install, package, or destructive shell commands.
- Do not run `dart format`, `flutter analyze`, `flutter test`, `fvm`, `pub get`, `git add`, `git commit`, `git merge`, `git checkout`, `git reset`, `git clean`, or any command that modifies files or project state.
- Read-only inspection commands are allowed only for files explicitly listed in the active `.agent/current*.md`.
- Allowed read-only commands include:
  - `Get-Content <allowed-file>`
  - `type <allowed-file>`
  - `cat <allowed-file>`
  - `git diff -- <allowed-file>`
  - `git status --short`
- Do not use broad discovery commands unless the active task requires them.
- Do not run project-wide scans.
- Only report validation/build/test/git commands for the user to run manually.
- The user will run validation commands in the VSCode terminal.

## Formatting Rules

- Do not run `dart format .`.
- If needed, suggest:
  `dart format <modified-dart-files>`
- Do not format unrelated files.

## Validation Rules

- Suggest primary validation commands defined in `.agent/commands.md`.
- Suggest scoped tests only if defined in the current task.
- Do not suggest full test suite unless explicitly requested.
- If a failure is unrelated, report it without modifying unrelated code.

## Git Rules

- Use a single accumulative branch per phase.
- Current branch: `phase-9.6-settings-about-ux-alignment`
- Commit per subphase.
- Merge only after full phase completion.

## Before Editing

Report:

1. Files read
2. Files to modify
3. Short plan
4. Commands to run manually

Wait for approval.

## After Editing

Report:

1. Modified files
2. Diff summary
3. Suggested commands
4. Blockers if any

## Context Discipline

- Do not scan entire repo unless needed.
- Read only necessary files.
- Prioritize paths in `.agent/current*.md`.
- Reading explicitly allowed source/test files is permitted; executing project commands is not.

## Delivery verification — Phase 10 impl20 onward

- For an explicitly authorized incremental offline development/validation task, the operator's separate validation authorization applies to that task; it does not grant the VSCode agent general shell, deployment, or network-write permission.
- Preserve the exact operator ZIP as source of truth. Never regenerate historical hashes to force a pass.
- Generate UTF-8 text in LF where `.gitattributes` requires LF; preserve explicit CRLF and binary rules. Do not mass-normalize unaffected files.
- New delivery manifests declare `kind` (`text` or `binary`), exact `sha256` and `size`, and for declared text `normalized_sha256`/`normalized_size` of UTF-8 bytes after CRLF-to-LF only.
- Accept local text files as `PASS EXACT` or `PASS EOL`, never normalize binary or whitespace/content. A content change, missing file, or invalid encoding must fail. The original ZIP must pass strict exact verification and its external SHA256.
- Use `tool/verify_delivery_manifest.py` for portable checks; test LF, CRLF, mixed EOL, real content changes, binary changes and invalid text. Historic impl19 may use this tool's specific UTF-8 compatibility mode on its original snapshot; retain its original manifest and verifier.
- Deliver only new/modified source and explicitly authorized documentation; exclude generated tooling, cache, builds, private keys, signed proof data, and logs. Keep evidence separately.

## Phase 10 impl21.1 onward — formatting and optional features

- The normal build includes supported funding functionality without mandatory
  Dart defines. All three funding switches default true; explicit false
  overrides remain available. Availability is never permission to spend.
  Guided funding broadcast remains Testnet-only and requires separate operator
  authorization, human review, current policy and durable pre-broadcast journal.
- For explicitly authorized offline incremental development, format only new
  and modified Dart files using the pinned SDK before final hashes; check
  `dart format --output=none --set-exit-if-changed <files>` on the same set.
  If the pinned SDK cannot be verified, do not claim formatting or compilation;
  document the blocker and use the operator's actual formatted ZIP as the next
  base. Do not force a whole-tree formatter or adjust historic hashes.
- Structural verifiers must tolerate legitimate formatting, e.g. multiline
  calls and optional trailing commas, while retaining argument and ordering
  checks. Add positive and negative regression fixtures. Static checks do not
  certify Dart syntax or runtime behavior. Never relax the exact/EOL SHA256
  verifier to ignore arbitrary whitespace, punctuation or semantic changes.

## Feature-default transitions

When changing a feature switch default, search existing tests and UI text
assertions for the old state; update the affected regressions to check
both default and explicit override. Run the affected focal suite with
the new default and the affected override tests before declaring acceptance.
A clean analyzer or structural verifier does not replace widget tests.
Do not change production behavior to satisfy obsolete test text.

## Deposit reconciliation invariant
Never infer per-hash absence from campaign totals or a failed lookup. Keep legacy `submittedUnknown` blocked until exact-scope authoritative reconciliation and new consent; verify again before POST. A matching durable credit can resolve journals without POST. Retain v1 history; never clear or retransmit a saved hash. Backend atomic global uniqueness is mandatory. Never report Dart/Flutter runtime validation without running it on a verified SDK.

### Journal queues and formatting — impl21.3.1
- Keep global in-process journal serialization and hash exclusion; release
  only the current completed queue tail, on success and error, without clearing
  newer pending work. Test across distinct journal instances.
- Override storage providers in widget tests exercising journal reads; do not
  depend on desktop plugin channels in mock-only tests.
- Run pinned Dart Format before hashing every changed Dart source. If formatting
  fails, do not certify delivery; disclose runtime limitations and keep prior
  manifests immutable. Audit operator modifications individually, never treat
  punctuation or logic changes as EOL equivalence.

## Phase 10 impl22 — claim admission 6567
- No inferir modalidad firmada por plataforma, firma sola, CAPTCHA ausente ni fallo de config. Exigir contrato conocido y capacidad verdadera; Web conserva CAPTCHA y no usa signed API. No retirar Origin/Sec-Fetch ni afirmar atestación.
- Toda intención UI de claim se registra con clave persistente verificada antes del POST. Ante respuesta incierta, conservar misma clave y contexto; no generar nueva automáticamente. Recuperación únicamente manual, con revisión y controles vigentes; un rechazo de recuperación no despeja una incertidumbre anterior.
- El journal de claims es independiente de los dos journals de financiación. No guardar proof, CAPTCHA, invitación, fingerprint ni URL en claro. No borrar históricos financieros ni modificar hashes anteriores. HTTP 202 no certifica pago.

## Phase 10 impl23 — read-only claim recovery 6568

- Supersede only the impl22 same-key POST recovery rule. Recovery is an explicit GET, preferably by durable claim ID, otherwise by original key in the `Idempotency-Key` header and exact original economic scope. No POST, challenge, signature, transaction or new key for recovery, including HTTP 404/500/503, timeout or malformed response.
- Keep the existing secure-storage journal key; v2 is additive and reads v1. A v1 key/digest is migrated only after exact original review reconstruction verifies the digest. Preserve known claim ID/hash/correlation and history. No downgrade or journal deletion to unblock an operation.
- New journals keep the immutable recovery context including original invitation when required by 6568, exclusively in secure storage (never logs, URL or diagnostics). Do not retain CAPTCHA, challenge, wallet signature or raw fingerprint. The idempotency key is not a request correlation ID.
- A nonterminal/uncertain result remains protected. Failed/paused remain under explicit reconciliation; accepted/queued/sent are not payment. A confirmed Faucet status does not establish financial settlement. Only Faucet operations may repair accounting, never Wallet.
- The 6568 recovery endpoint is additive to the 6567 admission API. Require original account, configured network/endpoint and current unlocked context; do not require current eligibility, CAPTCHA or signed admission for read-only lookup. Preserve all funding contracts and flags.


## Coordinación documental 26.5.2 — entrada vigente
Leer obligatoriamente `docs/scavium_coordination_register.md` antes de seleccionar cualquier tarea. Registro revisión 1 compartido Wallet 26.5.2 / Faucet 6575; los procedimientos y restricciones de seguridad históricos se conservan. En caso de estados históricos incompatibles prevalece evidencia más reciente únicamente en el alcance acreditado; nunca convertir diferidos en PASS. IDs permanentes, etapas, dependencias, criterios de retorno y protocolo de continuidad allí definidos. No reabrir Phase 10, no repetir SCPROV1/SCTEST1, no tags/deploy/publicación/operaciones económicas por este corte. Verificar el incremental documental con `python -B tool/verify_delivery_26_5_2.py`. Antes de modificar runtime identificar ID y autorización, actualizar estado con evidencia y reconciliar contraparte antes de acta conjunta. Las tareas anteriores son historia, no nuevas órdenes de ejecución.


## Entrada vigente — corte 26.5.3: puerta de salida TESTNET
Leer `docs/scavium_coordination_register.md` (revisión 2 idéntica en ambos repos) y `docs/scavium_testnet_community_gate.md` (runbook/acta F-11). Prioridad acordada punto 4 externo TESTNET; punto 5 preparación Mainnet durante piloto autorizado. Formato de entrega coordinada: un ZIP con dos raíces sólo cuando corresponde, validación independiente. No reabrir Phase 10, no repetir SCPROV1/SCTEST1, no tags/publicación/deploy ni acciones económicas sin autorización. Verificar con `python -B tool/verify_delivery_26_5_3.py`; estados históricos no son órdenes actuales. No declarar PASS de tareas diferidas o no ejecutadas.
