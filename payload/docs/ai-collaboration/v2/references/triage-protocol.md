# EngRelay v2 Reference: Triage Protocol & Failure Recovery

Load this reference when handling `[~] blocked` states, `failure_class: product|design|harness`, or `triage` mode.

## 1. Hard 2-Round Cap & `failure_class`

- **Round 2 scope**: Checks Round 1 `BLOCKER`s plus any real `BLOCKER` (new P0/P1, safety, contract, or build failure) in the fix's blast radius. Promoting `NOTE`s to `BLOCKER` is forbidden.
- **Failure classes**:
  - `product`: Clear contract, local implementation defect, or closable proposal defect.
  - `design`: OpenSpec contradiction, non-finitely-verifiable rule (e.g., unbounded free-text/blacklist regexes), wrong WP boundary, or 2-round non-convergence.
  - `harness`: Environment, encoding, sandbox, or toolchain failure.
- **Immediate block triggers**:
  - Round-1 unclosed/unverifiable contract (even mixed with `product` items) → `[~] blocked`, `failure_class: design`.
  - Unresolved Round 2 → `[~] blocked` with matching `failure_class`.
  - Two consecutive identical failure signatures → `[~] blocked`.
- Block only dependents. On `design`, emit a 2–4 line root-cause triage. On `product` or `harness`, emit 3 owner options.

## 2. Cumulative History

Verdict count and failure signatures bind to the **unfinished mapped acceptance** in `board.md` `Progress Ledger`. They are never reset by:
- re-`plan` or `triage`
- splitting or renaming WP IDs
- switching platforms or models
- moving between WP, `finish`, and change-level reviews

## 3. Class-Matched Recovery (Non-Substitutable)

- **`harness`**: Resumes only after verified environment readiness holds.
- **`product` / ceiling**: Requires explicit owner choice:
  - `(a)` Finite bounded extra fix + review cycle (retaining history).
  - `(b)` Explicit deferral keeping `tasks.md` unchecked.
  - `(c)` Distinct owner-limited acceptance (never recorded as a technical verification pass).
- **`design`**: Recovers only via `triage` Phase-2 owner sign-off matching the latest unconsumed `Triage-ID`, granting **at most 1 controlled fix + 1 independent re-review** combined across all lanes for that mapped acceptance (proposal-level routes directly to `review proposal`, consuming the 1 re-review). Once consumed, lane switches or confirmation replays fail closed with zero writes.
- Plain `(a)` applies only to `product`/ceiling blocks; it never substitutes for `design` `triage` sign-off or `harness` recovery verification.
- Review lanes stay read-only after `(a)` and stop. Execution lanes (`do`, `finish`, `fix proposal|change`) receiving valid explicit in-session `product` `(a)` record `(a)` retaining cumulative count and run that bounded repair immediately.

## 4. `triage [<change-id>] [target: proposal|change|<WP-XX>]`

### Target Disambiguation
- The `target:` prefix is mandatory (no bare `WP-`/`proposal`/`change` shorthand).
- Fixed report mapping: `proposal` → `review-proposal.md`, `change` → `review-change.md`, `<WP-XX>` → `wp-XX.md`.
- If `target:` is omitted, scan open triageable targets:
  - `1` match → auto-select and echo `Target:`.
  - `0` matches → zero-write refuse (no open blocker/stall) and route normal command or `Wait`.
  - `>= 2` matches → zero-write refuse (including `CURRENT`), list numbered `target:` commands, and emit `Command: Wait`.

### Phase 1 (Read-Only Diagnosis & Options)
1. Read OpenSpec, review reports, runtime state, and failing code.
2. Append `## Triage` to the single target file only, recording:
   - `Target` and incrementing `Triage-ID` (e.g., `proposal-T1`, `change-T1`, `WP-01-T2`; a new Phase 1 supersedes prior proposals).
   - Base round/inputs and root cause.
   - **Option A (recommended)**: exact change list.
   - **Option B**: alternate, deferral, or limited acceptance.
3. Make zero edits to OpenSpec, `board.md`, or product/test code.
4. List 1–3 numbered confirmation options naming the target and latest `Triage-ID`, then emit `Command: Wait`.

### Phase 2 (Confirmed Contract Revision & Single-Use Budget)
1. Re-read the target report from disk before writing.
2. Admit only when:
   - target is unique;
   - confirmation matches the latest unconsumed/unsuperseded `Triage-ID` and valid option (same-session reply binds just-emitted `Triage-ID` re-checked on disk; cross-session resume must state latest `Triage-ID`);
   - base round/contract inputs have no unreviewed drift.
   Otherwise fail closed with zero writes (including `CURRENT`), list latest `Triage-ID` options, and emit `Command: Wait`.
3. Append `## Recovery / Owner disposition` (confirmed `Triage-ID`, mapped acceptance, single-use budget marker; keep all prior counts/signatures).
4. Revise only `openspec/changes/<change-id>/*` (update existing `board.md` keeping `100%` weight; never create `board.md` for direct `finish`; never edit product source or tests). Run `openspec validate <change-id> --strict` if available.
5. Deferral / limited acceptance updates the report only and keeps `tasks.md` unchecked.
6. Route to `do <change-id> <WP-XX>`, `fix change <change-id>`, `finish <change-id>`, or `review proposal <change-id>` (never self-review or self-close gated `tasks.md`).
