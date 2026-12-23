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
  - already `[x] done` `WP-YY` → `finish <change-id>` (`Reopen-on-Edit`);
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
