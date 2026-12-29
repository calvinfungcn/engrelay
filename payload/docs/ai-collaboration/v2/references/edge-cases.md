# EngRelay v2 Reference: Edge Cases & Routing Details

Load this reference when dealing with `CURRENT` resolution conflicts, `scope:` focus, `Reopen-on-Edit`, read-only `PASS` mirroring, upstream defects, or unrecoverable tool failures.

## 1. Two-Phase `CURRENT` Lock & Mandatory Prefixes

- `.ai/relay/CURRENT` is one trimmed line matching `^[A-Za-z0-9][A-Za-z0-9._-]*$` with no `..`, path separator, or `:`.
- **Phase (a) — Read-only identity**:
  - An explicit `<change-id>` or valid `CURRENT` locks the target for the entire call (later edits never retarget it) and is echoed first as `Change: <change-id>`.
  - Anchor: `board.md` for WP commands; an active `openspec/changes/<change-id>/` (not `archive/`) for proposal commands; either one for `finish`, `triage`, and change commands. Reports never filter candidates.
  - Only a missing or stale `CURRENT` falls back: `1` candidate → select; `0` or `>= 2` → list candidates and stop (`Command: Wait`, `Gate` naming ids).
- **Phase (b) — Admission**:
  - Only after Phase (a) and mode admission checks pass may a call write `CURRENT` or any file. Refused calls leave `CURRENT` byte-identical or absent.
  - `doctor.ps1` only reads `CURRENT`.
- **Phase (c) — Mandatory prefixes**:
  - `finish [<change-id>] [scope: <selector>]` and `triage [<change-id>] [target: proposal|change|<WP-XX>]` require `scope:` / `target:` prefixes (bare `WP-`/`proposal`/`change` shorthand is forbidden).
  - Every bare single identifier (including `WP-01`, `WP-99`, or a typo) resolves only as `<change-id>` with active anchors first.
  - Unknown bare ids or two bare args fail closed with zero writes and `Command: Wait`, never falling back to `CURRENT` or read as a selector/target.

## 2. Optional `finish` Focus (`scope: <selector>`)

- While focused work stays unclosed, any quota `Checkpoint` card (and any read-only fallback pending-mirror card) must keep `Command: finish <change-id> scope: <selector>` verbatim (do not narrow the selector).
- Stay strictly inside `<selector>`: never touch out-of-scope locally implementable sections, never force `board.md` to `100%`, and never tick out-of-scope or `⚠️` `tasks.md` items.
- In-scope blocked inheritance and `Reopen-on-Edit` still apply. `CURRENT` stays the one-line `<change-id>`; the selector lives in `finish.md`.
- Once `<selector>` closes, emit the remainder card: `finish <change-id>` (or a ready `do <change-id> <WP-YY>`) while local work remains, `Wait` when only external/authorization items remain, or `none` only when every acceptance is closed.

## 3. `Reopen-on-Edit`

When `finish` repairs or changes an already `[x] done` upstream production behavior or agreed acceptance (including newly mirrored items), **before** any `Checkpoint` or `review change` handoff, reopen only the affected items:
- Set `board.md` `Status` → `[~] in_progress` and update the Mermaid node line.
- Deduct its `Weight` from top `Progress`.
- Mark the stale prior `PASS` superseded in `Progress Ledger`, retaining cumulative counts and signatures.
- Uncheck only the affected `tasks.md` items. Unaffected WPs stay closed.
- Subsequent `review change` must cover both reopened repairs and remaining tasks.

## 4. Same-Repo Contract Fixtures vs Upstream Defects

- **Same-repo fixture adaptation**: If this WP's OpenSpec contract change makes existing same-repo test fixtures or assertions stale without changing upstream production logic or agreed behavior, update those fixtures in the current `do`, keep the rest of the upstream diff, list the files and full-test evidence in `wp-XX.md`, and do **not** reopen an already `[x] done` upstream WP.
- **True upstream production defect or cross-repo edit**: Refuse those edits, record evidence, and never emit self-referential `Command: do <change-id> <WP-XX>`. Route:
  - unclosed in-budget `WP-YY` → `do <change-id> <WP-YY>` (`Alternate: finish <change-id>`);
  - already `[x] done` `WP-YY` → `finish <change-id>` (`Gate: Reopen-on-Edit: <WP-YY>`);
  - unauthorized or unverified `[~] blocked` `WP-YY` → `Command: Wait`.

## 5. Read-Only Sandbox `PASS` Mirror Fallback

Normally `review change PASS` directly closes its satisfied `tasks.md` and `board.md` items. Use `finish` mirroring only when an unsynced independent `review-change.md` `PASS` remains (e.g., reviewer ran in a read-only sandbox):
- Check current inputs match reviewed inputs. Post-`PASS` drift → refuse mirroring (`Command: review change <change-id>`).
- Mirror only `PASS`-covered items (tick covered `tasks.md`; refresh `board.md` by actual closed weight — never force `100%` on partial `PASS`).
- Pure mirror-close (no code edits, `Command: none`) applies only when every acceptance is closed.
- Inherit `PASS` only for a diff proven to be faithful transcription, index maintenance, task ticks, progress, or an existing evidence reference — never by file extension, path, or commit id alone.
- Product behavior, config, test logic, an acceptance-semantic change, or an unprovable input match reopens only the affected items (input-matched unaffected items keep their `PASS`).
- A substantive document revision self-closes only on an empty `S` gate (no explicit review, no open `M`/`H` WP gate, and not §1 `H`) after checks and every sub-item pass; otherwise keep it unchecked and emit `Command: review change <change-id>`.

## 6. Unrecoverable Local Tool / Policy Failures

Distinguish between:
- **Recovered transient tool errors**: Continue local work in the current session.
- **Unrecoverable session blockers** (write-tool, patch script, read-only/Plan mode, sandbox, permission, or execution-policy restriction): Report the failing tool/command and verbatim error summary, list 1–3 numbered unblock options, and emit `Command: Wait`. Never mask the blocker with a self-referential `do`/`finish` or a fake `Checkpoint`.

## 7. Exit-Readiness Priority & Stop-Hook Turn Boundaries

Use read-only `docs/engrelay/scripts/relay-ctl.ps1 -Action check-exit` before emitting a handoff card when helpful (it never writes files, ticks tasks, or starts review). Priority order:

1. Explicit user pause or verifiable hard-limit signal → `allow_checkpoint` (`checkpoint`).
2. Local blocker (`-LocalBlocker`) → `allow_wait_blocked` (`wait`, requiring 1–3 numbered options).
3. Unsatisfied mapped acceptance, missing-digest probe, or stale probe (`inputDigest != expectedInputDigest`) → `continue_local` (report `remainingTaskIds` and `firstGap`).
4. Local acceptance satisfied and user requested a restart wait (`-UserRequestedRestartWait`) → `allow_wait_restart` (`wait`).
5. Local acceptance satisfied → `allow_review_handoff` (`review`) for `M`/`H`, explicit review gates (including `Risk=S` with explicit review; only blank, `-`, `none`, `无`, or exact `无（自测关闭）` count as empty), or no-board `finish` (§1 `H` floor); multi-WP `finish` uses the highest risk/review gate across remaining WPs; `allow_close` (`close`) only for empty-gate `S`.
6. No usable `board.md`, `tasks.md`, mapped task IDs, or probe data (`candidateIds == 0`), or any mapped task ID lacking both `tasks.md` evidence and a passing probe → `unknown` (`inspect`; never fabricate pass).

Stop-hook (`stop-hook.ps1`) and `validate-card` share the same five-line card parser:
- `Command: Wait` allows exit only with 1–3 numbered options immediately preceding the card.
- Current user intent is extracted within the active turn boundary (`task_started` / `turn_id`), skipping known host-injected envelopes (e.g., `<skill>`, `<environment_context>`, `# AGENTS.md instructions ... <INSTRUCTIONS>...</INSTRUCTIONS>`). Transcript current-turn user events override stale inline `user_prompt`; injection-only turns, cross-turn mismatches, and `<turn_aborted>` fail open without falling back to stale inline prompts.
- Renaming `do <id> <WP-XX> <-> finish <id>` is treated as a self-loop only when `board.md` proves `<WP-XX>` is the sole remaining unfinished (`todo`/`in_progress`) WP and the card does not carry a closed structured `Gate: Reopen-on-Edit: <WP-YY>` marker where `<WP-YY>` is an already `[x] done` WP distinct from `<WP-XX>` (free-text mentions or negations never exempt). Genuine cross-scope handoffs, `>= 2` unfinished WPs, and finished WPs keep allowing exit.
- `doctor.ps1` reports three separate hook layers (`managed`, `discovered_custom`, `observed_loading=unknown`) and unmanaged Skill copies (`hash=match|drifted`) without executing or printing custom command lines.
- `manage.ps1 -Action Install|Upgrade -WorkflowProfile v2 -Preview` previews planned writes and discovered custom Stop hooks read-only without modifying files or auto-deleting user hooks.
