# EngRelay v2 Reference: Change-Level Review & Formal Archive

Load this reference when running `review proposal`, `fix proposal`, `review change`, `fix change`, or syncing `docs/reviews/<change-id>/`.

## 1. Append-Only Reports

- `review|fix proposal` → `.ai/relay/<change-id>/review-proposal.md`
- `review|fix change` → `.ai/relay/<change-id>/review-change.md`
- Use section headings `## Round N`, `## Revision Feedback (Round N)`, and `## Recovery / Owner disposition`.
- Never rewrite earlier verdicts, cumulative counts, or failure signatures.
- Change-level `Axes` take the highest WP risk in `board.md`, the `finish.md` assessment when no board exists, or `unknown`.

## Review Inputs and Verdict

- Both review modes: Read `openspec/changes/<change-id>/` and its `proposal.md`, `design.md`, `specs/`, and `tasks.md`, plus related code or specs read-only.
- For `review change`, inspect the complete change diff (including untracked, staged, and committed scope), OpenSpec compliance, docs, and evidence. Read `board.md` and `finish.md` when present for inherited same-acceptance history; verify reused evidence matches current inputs.
- Each round has at most 50 lines: verdict (`PASS|FIX REQUIRED`), `BLOCKER`s with finite, objectively verifiable pass criteria, `NOTE`s, and `⚠️ Cannot verify`. Append the verdict as `## Round N`; apply the Round 2 and blocked-state rules in `triage-protocol.md`.

## 2. Write Allowlist

- **`review proposal`**:
  - Check finite verifiability of automated rules (unbounded free-text/blacklist regexes → Round-1 `[~] blocked`, `failure_class: design`, unique `triage <change-id> target: proposal`, suggesting closed structured enums/fields or manual review).
  - Prompt splitting of independently acceptable duties (verification, formal record, substantive revision, external evidence) without rewriting approved tasks, splitting Weight, or ticking composite tasks early.
  - `review proposal` writes only `review-proposal.md` and allowed `CURRENT`, plus appending a single `Progress Ledger` disposition line to an existing `board.md` strictly when recording an explicit in-session `product` `(a)`/`(b)`/`(c)` disposition (never creating `board.md` or modifying product source, config, tests, OpenSpec, or `docs/reviews/<change-id>/`).
  - On `review proposal PASS`, set `Command: plan <change-id>` and `Alternate: finish <change-id>`.
- **`review change`**:
  - Writes `review-change.md` and allowed `CURRENT`.
  - On `PASS` only, directly ticks fully satisfied `tasks.md` items and refreshes `board.md` (`Progress Ledger`, WP table `Status`, affected Mermaid node line, and actual top `Progress` % — never forcing `100%` or ticking `⚠️`/out-of-scope items).
  - On `PASS` only, if the active change explicitly requires a formal record under `docs/reviews/<change-id>/`, sync it using Section 3 below first, close only satisfied items, and route by remainder (this overrides the last-ready-WP default; unclosed focus keeps `finish <change-id> scope: <selector>` verbatim — do not narrow).
- **Neither review mode** may ever edit product source, config, tests, or `proposal`/`design`/`specs`, including after `FIX REQUIRED`, `[~] blocked`, or in-session `(a)`. Only on explicit in-session `product` `(a)` for a `product`/ceiling block (never ordinary confirmation, direct-edit requests, or plain `(a)` on `design`/`harness` blocks), review modes stay strictly read-only on product/config/tests/OpenSpec/`docs/reviews/<change-id>/`, **MUST append** an unconsumed `## Recovery / Owner disposition` to `review-proposal.md` / `review-change.md` (plus appending a matching `Progress Ledger` line to `board.md` if it already exists, for both `review proposal` and `review change` — never creating `board.md`) retaining cumulative history, and route `Command: fix proposal <change-id>` / `Command: fix change <change-id>` (or warn explicitly if a read-only sandbox blocked persistence so the owner re-states `(a)` in the fixer session).
- **`fix proposal`**: Revises only `openspec/changes/<change-id>/*` and appends feedback; never edits product code. Hand off to the original independent proposal review session with `Command: review proposal <change-id>` and `Alternate: none`; recheck blockers and conflicts introduced by revisions.
- **`fix change`**: Fixes only confirmed defects in product, test, or config files, runs targeted checks, updates affected docs and `tasks.md` only when mapped acceptance is satisfied, and appends feedback. Never writes `board.md`, commits, archives, or releases. Hand off to independent change review with `Command: review change <change-id>` and `Alternate: none` for fresh review of the fixes and regression surface.

## 3. Formal Review Archive Safety (`docs/reviews/<change-id>/`)

Only `review change PASS` may write this archive, and only when the active change explicitly requires it rooted at that change's primary repo root. Other review modes, `fix` authorization, and non-`PASS` verdicts never write this archive; if the change does not require it, do not create it.

- **Allowed content**: scope, reviewed inputs, verdict, verification summary, evidence references, and open items. Preserve human content and history; do not copy private logs.
- **Refuse archive write** (touching no product, test, config, architecture, incident report, or requirement design file) when the path:
  - crosses directories or causes link escape (symlink/junction);
  - mixes purposes;
  - conflicts with an existing same-round record.
- **Write order**:
  1. Save `.ai/relay/<change-id>/review-change.md`.
  2. Write the round file.
  3. Update the index file.
  4. Read both back.
  5. Only then tick satisfied `tasks.md` and refresh an existing `board.md`.
- **Partial write failure**: Record what was written and what is missing (append to report when writable, otherwise state it in the reply), keep the record task unchecked, and hand off a scoped `finish`.
- **Idempotent resume**: Match change, round, and inputs; fill only missing content. It must not duplicate a record, overwrite history, or consume a review round. Conflicting inputs or conflicting same-round verdicts are never overwritten.

## 4. Same-Acceptance Inheritance

- Change-level reviews, `finish`, and WP `do`/`review` share one cumulative count, `failure_class`, and blocked state per unfinished mapped acceptance (OpenSpec item + failure signature).
- A change review of an acceptance already blocked by two rounds (or WP `[~] blocked`) reports it and inherits the block (`design` → `triage`; otherwise `Wait`). A change-level block likewise stops WP `do` and `finish` on that acceptance.
- Different acceptance items and proposal-stage rounds are counted separately; a shared `<change-id>` never merges them.

## 5. Fix Admission (Read-Only Before Any Write)

- Missing report → stop and name the corresponding `review` command.
- Last round `PASS` without open items → stop (`plan` for proposal; `none` or remaining local `finish` for change).
- Block admission must match `failure_class`:
  - `product` needs `(a)` (accepts an unconsumed persisted `product` `(a)` in `review-*.md` / `board.md` newer than the latest consumed verdict directly without re-asking the owner, or an explicit in-session `product` `(a)`).
  - `harness` needs verified environment recovery.
  - `design` needs unconsumed `triage` Phase-2 `## Recovery / Owner disposition` (plain `(a)` refused; consumed `triage` budget never replays).
- A refused fix writes zero bytes (including `CURRENT`).
