---
name: engrelay
description: >
  Use only when the current task explicitly selects EngRelay (v2). Supports
  plan (OpenSpec orchestrator), do (WP execution/checkpoint), finish
  (whole-change closeout & direct no-plan execution), review (independent M/H
  review/verification), and change-level review/fix. Never self-activates.
---

# EngRelay v2

Apply only when EngRelay v2 is selected for this task under `AGENTS.md` and `docs/engrelay/RULES.md`. Read `docs/engrelay/RULES.md`, optional `docs/engrelay.config.md`, and `.ai/relay/<change-id>/board.md` (plus `wp-XX.md` or `finish.md` when active). `.ai/relay/` including `CURRENT` never activates this workflow.

## Target lock
Explicit `<change-id>` wins and stays locked for the whole call. Otherwise a valid `.ai/relay/CURRENT` (one trimmed line matching `^[A-Za-z0-9][A-Za-z0-9._-]*$`, no `..` or separators) resolves shorthand even when several anchors exist. Anchor: `board.md` for WP commands; an active `openspec/changes/<id>/` (not `archive/`) for `proposal` commands; for `finish` and `change` commands, that directory or an existing `board.md`. Reports never filter candidates. Only a missing or stale pointer falls back: one candidate may be chosen; zero or two-plus list candidates and stop. Echo `Change: <change-id>` first. Write `CURRENT` (explicit id or fallback) only after identity and admission pass; a refused call leaves it byte-identical or absent. Every cross-session command keeps `<change-id>`.

## Mode: `plan <change-id>`
1. Read `openspec/changes/<change-id>/` (`proposal.md`, `design.md`, `specs/`, `tasks.md`) and run one `docs/solutions/` check.
2. Target **2–5 coarse milestone WPs** (`WP-01..N`, generally `<= 6`) split ONLY by independent delivery, repo, or risk boundaries; keep tightly coupled single-repo `M`/`H` layers as one `L / 可断点` milestone using `Checkpoint` (never serial local-`H` fragments, and never relabel `> L` cross-repo/multi-phase monoliths as `L`); add downstream integration WP only when cross-WP verification needs it.
3. Assign orthogonal `Risk (S|M|H)`, `Difficulty (C1–C5)`, `Shape`, `Size (XS|S|M|L)`, `Rhythm (可断点|建议连续)`, integer `Weight` (5% steps recommended, summing strictly to `100%`), and explicit review gate (`S` + no explicit review = none; `M` = independent review; `H` = independent review + post-repair verification).
4. Write `.ai/relay/<change-id>/board.md` with top `Progress` (`已完成 0%`), `Global Constraints`, `Weight` column (rebalanced to `100%` on replan), compact `mermaid flowchart LR` with quoted labels when WP ≥ 3 or deps exist (table `Status` + `Weight` authoritative), `Repo & Diff Scope`, `Interfaces`, `Deferred / Handoff`, and `Done & Verify`. Preserve existing cumulative verdicts/failure signatures if re-planning unfinished acceptance. Then write `.ai/relay/CURRENT`.
5. End with the five-line Next Step body (`Primary`, `Command`, `Axes`, `Gate`, `Alternate`). If `>= 2` WPs remain, `Command` is one ready `do <change-id> <WP-XX>` (`Alternate` ready WP or `none`); if only 1 ready WP remains, `Command: finish <change-id>` and `Alternate: do <change-id> <WP-XX>`. Do not start `do`.

## Mode: `do <change-id> <WP-XX>`
Shorthand `do <WP-XX>` uses Target lock. Read latest `BLOCKER`s and `(a)` scope. Unauthorized `[~] blocked` (or inherited RULES §7.3 block) stops zero-write (`Command: Wait`); if the user explicitly grants `(a)` in this execution session, record `(a)` retaining cumulative count and run that bounded repair immediately.
1. Check `board.md` (and `wp-XX.md` checkpoint if resuming). Mirror any newer change-level verdict for these acceptance items into the ledger row, WP table status, affected graph node, and top `Progress` % first (RULES §7.3). Work continuously within WP scope and `Global Constraints`; run required checks and simplify diff.
2. If risk escalates (e.g., `S` → `M`/`H`), update risk and refresh the review gate immediately; never self-close via `DONE_WITH_CONCERNS`.
3. If quota/context runs low, append a ≤15-line `Checkpoint` to `wp-XX.md` and stop cleanly without triggering review.
4. On exit, write a ≤60-line summary (`DONE|DONE_WITH_CONCERNS|NEEDS_CONTEXT|BLOCKED`, actual repo/diff scope, commands & input match). Mark `[x] done` ONLY if the applicable review/verification gate is empty and checks pass; whenever closing, refresh table `Status`, affected graph node line, and top `Progress` % (`[x] done` sum) together.
5. Emit that same five-line Next Step body. Checkpoint `Command` is `do <change-id> <WP-XX>` (no review). Gated completion `Command` is `review <change-id> <WP-XX>`. If blocked by an out-of-scope upstream `WP-YY` defect, refuse cross-WP edits and NEVER output `Command: do <change-id> <WP-XX>`; emit in-budget `do <change-id> <WP-YY>` (`Alternate: finish <change-id>`) or `Wait` if `WP-YY` is blocked. Empty-gate close: if `>= 2` WPs remain → `Command: do <change-id> <WP-YY>`; if only 1 ready WP `<WP-ZZ>` remains → `Command: finish <change-id>`, `Alternate: do <change-id> <WP-ZZ>`.

## Mode: `finish [<change-id>]`
1. Echo `Change: <change-id>` after Target lock (works with `board.md` or directly without `plan` via `openspec/changes/<id>/`). Inherit cumulative history and `[~] blocked` across `board.md`, `wp-XX.md`, and `review-change.md` before any write: unauthorized or unverified `harness` blocks stop zero-write (`Command: Wait`); explicit in-session `(a)` records `(a)` retaining cumulative count and runs that bounded fix directly.
2. If an independent `review-change.md` `PASS` exists (including `H` post-repair verification when `H`), check current inputs match reviewed inputs: if post-`PASS` drift exists, refuse mirroring (`Command: review change <change-id>`); otherwise mirror only `PASS`-covered items (tick covered `tasks.md`; refresh `board.md` per §7.3 if present, never forcing `100%` on partial `PASS`). Pure mirror-close without code edits or re-review (`Command: none`) applies ONLY when all acceptance is closed; if uncovered items remain unimplemented, proceed to Step 3 (if already implemented and merely awaiting review, stop at `Command: review change <change-id>`).
3. For any remaining unimplemented OpenSpec tasks or cross-WP integration fixes (including uncovered work after a partial `PASS` mirror in Step 2), implement and run checks in place (one `docs/solutions/` check when no `board.md` exists). Without `board.md`, evaluate `Risk (S|M|H)` + explicit gates keeping §1's `H` floor (auth/security/money/data/contracts/migrations/release = `H`) and `> L` / cross-repo `plan` guidance. Whenever edits affect any already `[x] done` acceptance (including newly mirrored items), reopen ONLY affected items BEFORE Checkpoint or `review change` (board `Status` → `[~] in_progress`, node, deduct weight, stale `PASS` in ledger retaining counts, uncheck affected `tasks.md`).
4. On low quota, append a ≤15-line `Checkpoint` to `.ai/relay/<change-id>/finish.md` (`Command: finish <change-id>`, no review).
5. On completion, write a ≤60-line summary to `finish.md`. Direct-close (`tasks.md` + `board.md` to `100%` if present, `Command: none`) ONLY if all applicable gates are empty (`S`, no explicit review) and checks pass; else emit `Command: review change <change-id>` (`H` self-checks never close or mirror).

## Mode: `review <change-id> <WP-XX>`
Shorthand `review <WP-XX>` uses Target lock. Update `CURRENT` only for an explicit id or the unique-board fallback. Write only `.ai/relay/<change-id>/`, that allowed `CURRENT` line, and `tasks.md` when mapped acceptance is fully satisfied. Never edit product source, config, or tests.
1. Confirm session independence from implementer and fixer (prefer heterogeneous family; same-family independent session allowed when unavailable, recording actual tool/model).
2. Inspect `board.md` WP entry, `wp-XX.md`, complete WP change scope (untracked/staged/committed across declared repos, isolating sibling WPs), and targeted OpenSpec/module guides/source as needed. Verify reused test evidence matches current inputs.
3. Output ≤50 lines: verdict (`PASS|FIX REQUIRED`), `BLOCKER`s, `NOTE`s, and `⚠️ Cannot verify from diff`.
   - `PASS` with `⚠️` is allowed ONLY if `⚠️` does not block this WP's required acceptance and names a downstream WP; sync `tasks.md` ONLY when mapped acceptance is complete. On close (`[x] done`), refresh table `Status`, affected graph node line, and top `Progress` % together.
   - Round 2 checks Round 1 `BLOCKER`s plus any real P0/P1/safety/contract/build regression in fix scope (never escalate `NOTE`s).
   - Unresolved Round 2 or 2 consecutive identical failure signatures → mark `[~] blocked` (`failure_class: product|harness`), block dependents only, and present the 3 owner options.
4. On `FIX REQUIRED` or an in-session `(a)`, record the verdict or authorization, keep the cumulative count, and stop without editing product files. Emit the same five-line Next Step body. In-budget `FIX REQUIRED` or a recorded confirmed `(a)` sets `Command` to `do <change-id> <WP-XX>` (do not ask again or grant quota). An unauthorized `product`/ceiling `[~] blocked`, or a `harness` block whose recovery is not verified, sets `Command` to `Wait` and names the unmet check in `Gate`; do not put a repair or same-input rerun in `Command`. On `PASS`: `>= 2` WPs left → `Command: do <change-id> <WP-YY>`; 1 ready WP `<WP-ZZ>` left → `Command: finish <change-id>`, `Alternate: do <change-id> <WP-ZZ>`; all closed → `none`.

## Mode: `review proposal [<change-id>]` / `review change [<change-id>]`
1. Echo `Change: <change-id>` after Target lock. Read `openspec/changes/<id>/` (`proposal.md`, `design.md`, `specs/`, `tasks.md`) and related code or specs read-only. For `change`, also review the complete change diff, OpenSpec compliance, docs, and evidence. Read `board.md`/`finish.md` for inherited same-acceptance history (RULES §7.3).
2. Output ≤50 lines per round: verdict (`PASS|FIX REQUIRED`), `BLOCKER`s, `NOTE`s, and `⚠️ Cannot verify`. Append as `## Round N` to `review-proposal.md` or `review-change.md`. Round 2 checks Round 1 `BLOCKER`s plus fix-scope regressions; an unresolved Round 2, or two identical failure signatures, → `[~] blocked` (`failure_class: product|harness`).
3. Write only the report and CURRENT per Target lock. Never edit `board.md`, OpenSpec, product, config, or tests, even after `FIX REQUIRED` or an in-session `(a)`; record it and stop.
4. Five-line card: in-budget `FIX REQUIRED` or recorded `(a)` → `Command: fix proposal <change-id>` (`fix change` for `review change`); unauthorized or inherited `[~] blocked` → `Command: Wait`; `PASS` → proposal: `Command: plan <change-id>`, `Alternate: finish <change-id>`; change: `Command: finish <change-id>` if `board.md` or `tasks.md` awaits §7.3 closure, else `Command: none` (owner decides archive, commit, release), `Alternate: none`.

## Mode: `fix proposal [<change-id>]`
1. Echo `Change: <change-id>` after Target lock. The anchor is the active change directory; `review-proposal.md` is not required to resolve it. Apply RULES §7.4 admission before any write (explicit in-session `(a)` records `(a)` retaining cumulative count and proceeds directly). A refusal's card names `review proposal <change-id>`, or `plan <change-id>` after `PASS`, or uses `Wait` for a block.
2. Only after admission, write CURRENT (explicit id or fallback selection; skip only when it already holds this id). Revise only confirmed items under `openspec/changes/<change-id>/*` (never product code). Append `## Revision Feedback (Round N)` to `review-proposal.md`, mapping each finding to a fix or a reasoned rejection.
3. Five-line card: `Primary` is the same unpolluted proposal review session; `Command: review proposal <change-id>`; `Gate` is recheck of blockers and conflicts introduced by revisions; `Alternate` is `none`.

## Mode: `fix change [<change-id>]`
1. Echo `Change: <change-id>` after Target lock. Resolve the anchor and apply RULES §7.4 admission before any write (explicit in-session `(a)` records `(a)` retaining cumulative count and executes that bounded repair directly). A refusal's card names `review change <change-id>` when missing, `finish <change-id>` / `none` after `PASS`, or uses `Wait` for a block.
2. Only after admission, write CURRENT (explicit id or fallback selection; skip only when it already holds this id). For each confirmed finding, fix the defect within change scope, run targeted checks, update affected docs and `tasks.md` only when mapped acceptance is fully satisfied. Do not write `board.md`; the next WP or `finish` session mirrors the report verdict. Append `## Revision Feedback (Round N)` with checks and input match. Do not reopen unrelated items, commit, archive, or release.
3. Five-line card: `Primary` is independent change review; `Command: review change <change-id>`; `Gate` is fresh review of fixed defects and regression surface; `Alternate` is `none`.

MIT License: Copyright (c) 2026 calvinfungcn and EngRelay contributors (see `docs/engrelay/LICENSE`).
