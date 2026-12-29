# Changelog

[Simplified Chinese](CHANGELOG.zh-CN.md)

## Unreleased

## 2.8.0 — 2026-12-28

- Fixes EngRelay v2 Stop Hook turn-bounded current-intent extraction (`common.ps1` `Resolve-EngRelayTurnContext`): skips host-injected envelopes (e.g., `<skill>`, `<environment_context>`) within the active turn boundary, prioritizes current-turn transcript user events over stale inline `user_prompt`, and fails open on `turn_mismatch` and `<turn_aborted>`.
- Shares five-line card/command parsing across `relay-ctl.ps1` and `stop-hook.ps1` so `Command: Wait` requires 1–3 numbered options consistently, and treats `do <id> <WP-XX> <-> finish <id>` renaming as a self-loop only when `board.md` proves `<WP-XX>` is the sole remaining unfinished (`todo`/`in_progress`) WP.
- Adds read-only `relay-ctl.ps1 -Action check-exit` exit-readiness assessment (pause/hard-limit → local blocker → remaining/stale mapped acceptance → restart wait → review/close → unknown), three-layer `doctor.ps1` hook/Skill discovery (`managed` / `discovered_custom` / `observed_loading=unknown` without executing or echoing custom commands), and read-only `manage.ps1 -Action Install|Upgrade -WorkflowProfile v2 -Preview`.
- Updates `RULES.md` (`do` syncs `[~] in_progress` on first substantive edit; check exit readiness before handoff), `SKILL.md`, `references/edge-cases.md`, bilingual READMEs, `openspec/specs/engrelay-v2-relay/spec.md`, and P0/P1 regression suites (`RULES.md` + `SKILL.md` = `13,949/14,336` B, max line `96/300` chars).
- Verification: clean-package packaging, integrity, syntax, BOM, and `test-public-package.ps1` checks recorded in [release verification](docs/reviews/v2.8.0/release.md).

## 2.7.1 — 2026-12-28

- Refines EngRelay v2 last-WP `finish` vs `do` routing: when `>= 2` unfinished WPs remain (serial chains included), or when the single remaining ready WP is unstarted (`[ ] todo`) and sized `M`/`L` or carries an `M`/`H`/explicit review gate, `Next Step` recommends `do <change-id> <WP-XX>` (`Alternate: finish <change-id>` for a single remaining WP); `finish <change-id>` is primary only when that single remaining ready WP is already `[~] in_progress` or a small empty-gate `S` (`XS`/`S`) closeout.
- Enforces continuous local-first execution in `do`/`finish` (including same-session follow-up turns): complete all local code, builds, and isolated tests before live-server or manual-restart runtime smoke checks (e.g., IIS Express), never stop after status checks or partial config edits, never use `DONE_WITH_CONCERNS` for partial unfinished local work, and always end with the 5-line `Next Step` card.
- Persists in-session `product` `(a)` owner dispositions from review sessions to `.ai/relay/<change-id>/` and `board.md` `Progress Ledger` (without editing product code or creating a new `board.md`, and warning explicitly if a read-only sandbox blocks writes) while keeping `design` (`triage`), `harness` (`Wait`), and ordinary confirmations strictly isolated.
- Synchronizes `openspec/specs/engrelay-v2-relay/spec.md`, bilingual `README` / v2 docs / `templates/wp.md`, and adds deterministic routing and persisted `(a)` isolation assertions to `scripts/test-v2-workflow.ps1` while staying within the core protocol byte/line budget (`RULES.md` + `SKILL.md` = `13,822/14,336` B, max line `92/300` chars).
- Verification: clean-package packaging, integrity, BOM, and `test-public-package.ps1` checks recorded in [release verification](docs/reviews/v2.7.1/release.md).

## 2.7.0 — 2026-12-25

- Layered EngRelay v2 protocol (`slim-v2-protocol-and-add-relay-ctl`): splits low-frequency rules into on-demand `docs/engrelay/references/{triage-protocol.md,change-review-and-archive.md,edge-cases.md}` and replaces the 150-line budget with a dual budget (`RULES.md` + `SKILL.md` `<= 14,336` bytes and prose lines `<= 300` chars; `12,391/14,336` B, `92/300` chars) while preserving all `v2.6.0` behavioral contracts.
- Adds zero-dependency `docs/engrelay/scripts/relay-ctl.ps1` (`resolve`, `sync-board`, `checkpoint`, `validate-card`), shared `docs/engrelay/scripts/common.ps1`, and read-only `stop-hook.ps1 -Explain` diagnostics (with `common.ps1` missing/corrupt fail-open).
- Extends the v2 deployment set to 15 managed files and supports seamless `Upgrade` / `Status` / `Uninstall` from legacy 9-file (`v2.0–v2.4.1`) and 10-file (`v2.5.0–v2.6.0`, with or without `-StopHookTarget`) layouts while rejecting tampered fingerprints.
- Refactors root `README.md` / `README.zh-CN.md` top fold to a 3-step minimal loop and synchronizes bilingual v2/development docs.
- Verification: independent H review passed (Round 2 + task 3.2 real-host E2E evidence review); Windows PowerShell 5.1 and PowerShell 7.5.13 passed `test-v2-relay-ctl.ps1` (39 assertions), `test-v2-workflow.ps1` (507 checks), `test-workflow-profiles.ps1` (32 checks), and real `v2.6.0` (`9923836`) upgrade matrices; desensitized E2E-01–05 records covered four real AI coding hosts (Grok CLI, Cursor, Agy CLI, Codex CLI). Final clean-package commands, hashes and limits are recorded in [release verification](docs/reviews/slim-v2-protocol-and-add-relay-ctl/release.md).

## 2.6.0 — 2026-12-22

- Hardens the v2 relay against zero-edit early-stop loops and requires unrecoverable local tool or execution-policy blocks to be surfaced as actionable waits.
- Adds an optional PowerShell Stop Hook for Codex CLI, Agy and Grok CLI, with structured `Trigger:` validation, protected install/upgrade/uninstall ownership, and read-only Hook diagnostics.
- Adds Orchestrator triage with two stages and three finding classes (`product`, `design`, `harness`), bounded repair and independent re-verification for eligible passes, and a single authorized cross-lane recovery.
- Verification: independent H review passed; matching-input PowerShell 5.1 / PowerShell 7 workflow evidence and fictional protocol drills were rechecked. Final clean-package commands, results and limits are recorded in the [release verification](https://github.com/calvinfungcn/engrelay/blob/v2.6.0/docs/reviews/add-v2-orchestrator-triage-and-design-failure-class/release.md). Real host loading and universal model adherence remain unverified.

## 2.5.0 — 2026-12-18

- EngRelay v2 post-review closeout (`streamline-post-review-closeout`):
  - After an independent `review change PASS`, the reviewer may write only the explicitly required formal review archive under `docs/reviews/<change-id>/`. The original report remains authoritative; destination checks, matching change/round/input identity, readback, and idempotent resume protect existing history and human-authored content.
  - Close only acceptance supported by the matching review. Route remaining work using its actual gate: `none` when complete, `Wait` for external evidence/authorization or unsafe archive targets, and `finish` with the existing focus preserved for local work. Proposal review and planning now map independent responsibilities and evidence without rewriting approved tasks or weights.
  - Verification: the disposable v2 workflow fixture passed 64 calls and 242 outcome checks on PowerShell 7.7.1 in the implementation-stage Round 3 evidence. Review rounds 1 and 2 found and tracked blockers; an owner-authorized bounded repair was independently re-verified in round 3. Strict OpenSpec validation passed. Windows PowerShell 5.1 coverage and real host loading are unverified; fixture drills do not establish universal model adherence.
  - See the [implementation review](https://github.com/calvinfungcn/engrelay/blob/v2.5.0/docs/reviews/streamline-post-review-closeout/implementation-review.md) and [proposal review](https://github.com/calvinfungcn/engrelay/blob/v2.5.0/docs/reviews/streamline-post-review-closeout/proposal-review.md) for round history, evidence correspondence and limits.

## 2.4.1 — 2026-12-15

- EngRelay v2 checkpoint, same-repo fixture, and actionable `Wait` (`refine-v2-checkpoint-cross-wp-and-wait-ux`):
  - `Checkpoint` in `do` and `finish` is only an explicit user pause or a verifiable host hard-limit/termination signal that the checkpoint records. Modern hosts auto-compact, so a subjective context or quota estimate after partial edits is not a stop.
  - `Repo & Diff Scope` is a primary boundary. When the current WP's OpenSpec contract change stales same-repo test fixtures without changing upstream production logic, `do` updates those fixtures, lists them with full-test evidence, and does not reopen an already `[x] done` upstream WP.
  - A true upstream production or cross-repo defect still refuses the cross-WP edit and never emits a self-referential `do`. An unclosed in-budget upstream routes to `do <change-id> <WP-YY>`; an already `[x] done` upstream routes to `finish <change-id>`; only an unauthorized or unverified `[~] blocked` upstream uses `Command: Wait`.
  - Every `Command: Wait` lists 1–3 numbered actionable options immediately before the five-line card, and `Gate` names the single blocker.
  - Core rules and Skill stay within the 150-line budget (`RULES.md` 67 + `SKILL.md` 65 = 132). `agent-rules.md` stays 10/18. The v2 install projection stays 10 files. During implementation, root `snapshot.json` was unchanged; release metadata is generated separately.
  - Disposable staging suite results: [v2-workflow-test.md](https://github.com/calvinfungcn/engrelay/blob/v2.4.1/docs/reviews/refine-v2-checkpoint-cross-wp-and-wait-ux/v2-workflow-test.md). Fictional-fixture drills: [behavior-drills.md](https://github.com/calvinfungcn/engrelay/blob/v2.4.1/docs/reviews/refine-v2-checkpoint-cross-wp-and-wait-ux/behavior-drills.md). These checks do not establish external host loading.

## 2.4.0 — 2026-12-13

- EngRelay v2 `finish` continuous execution & optional focus (`harden-v2-finish-continuous-execution`):
  - Anti-premature exit: a `do`/`finish` call authorizes completing every locally implementable task plus isolated/targeted tests in the same session. A `Checkpoint` after read-only research or scratch notes with zero product edits plus a self-referential `Command` is forbidden, and unrelated external/on-site environment gaps must be recorded as `⚠️` (their `tasks.md` stays unchecked) instead of blocking local code. Without `board.md`, `> L` / cross-repo `plan` guidance is an upfront recommendation only, never a mid-implementation excuse to stop.
  - `Checkpoint` vs `Wait`: `Checkpoint` is only for an explicit user pause or real quota/context exhaustion (resume with `do`/`finish`, no review); a true `NEEDS_CONTEXT` (a business/contract conflict not derivable from local source, DDL, OpenSpec, or tests) or a missing critical prerequisite lists 1–3 concrete owner-decision options and emits `Command: Wait` instead of a looping `finish`/`do`.
  - Optional focus `finish [<change-id>] [scope: <selector>]`: the `scope:` prefix is mandatory (bare `WP-` shorthand forbidden). Focused runs close only in-scope acceptance (never forcing `100%`, never ticking out-of-scope/`⚠️` items), in-scope blocked inheritance and Reopen-on-Edit still apply, `CURRENT` stays the one-line `<change-id>`, and quota checkpoint cards (plus any read-only fallback pending-mirror cards) keep `Command: finish <change-id> scope: <selector>` verbatim; once closed, a separate card recommends the remainder (`finish <change-id>`, `Wait` when only external/authorization items remain, `none` when the whole change is closed).
  - Fail-closed argument parsing: every bare single identifier (including `WP-04`, `WP-99`, or a typo) resolves only as `<change-id>` with active anchors first, so an unknown bare identifier stops with zero writes (`CURRENT` included) and `Command: Wait`, never silently falling back to `CURRENT` or read as `<selector>`.
  - Bilingual docs: `payload/docs/ai-collaboration/v2/README*.md` and root `README*.md` gain the `scope:` syntax, Playbook F (continuous local progress, focused `scope:`, `Checkpoint` vs `Wait`), the fail-closed parsing note, and the `finish` quick-reference row.
  - Round 1 independent change review (`FIX REQUIRED`) fix: the generic (non-focused) `finish` closeout branch now direct-closes ONLY the acceptance actually satisfied when its gate is empty (`S`, no explicit review) and checks pass — ticking only those `tasks.md` items, refreshing `board.md` by the actual closed weight, and reaching `100%` / `Command: none` ONLY when every acceptance is closed; unrun on-site/external checks are never counted as passed, so while no local result awaits review and only external/authorization items remain they stay unchecked and the card emits `Command: Wait` with `Gate` naming the missing item (`RULES.md` §3b.5/§6.1, `SKILL.md` `finish` step 5).
- EngRelay v2 `review change PASS` direct acceptance closeout:
  - Direct closeout on `PASS`: independent `review change [<change-id>]` now directly ticks fully satisfied `tasks.md` checkboxes and refreshes `board.md` (`Progress Ledger`, WP `Status`, Mermaid node, and actual closed `Progress` %, never forcing `100%` or ticking `⚠️`/out-of-scope items) when outputting `PASS`, aligning with WP-level `review` without modifying product source, config, tests, `proposal`, `design`, or `specs` (and still staying strictly non-coding after `FIX REQUIRED`, `[~] blocked`, or `(a)`). `Next Step` emits `Command: none` when all acceptance is closed, `Command: finish <change-id>` when local work remains outside the reviewed scope, `Command: Wait` when only external/authorization items remain, or `Command: finish <change-id> [scope: <selector>]` ONLY as a read-only sandbox fallback (`RULES.md` §3b.5–6/§6.1/§7.2–3, `SKILL.md`, `openspec/specs/engrelay-v2-relay/spec.md`, bilingual `v2/README*.md`, and root `README*.md`).
- The core rules and Skill use 132 of 150 lines. The v2 installation still contains 10 files.
- See the [release record](https://github.com/calvinfungcn/engrelay/blob/v2.4.0/docs/reviews/harden-v2-finish-continuous-execution/release.md) for package checks, independent drills and verification limits.

## 2.3.0 — 2026-12-12

- Final clean-package verification, release inventory, and limits are recorded in the [2.3.0 release preparation](https://github.com/calvinfungcn/engrelay/blob/v2.3.0/docs/reviews/add-v2-finish-closeout-command/release-preparation.md).

- EngRelay v2 `finish [<change-id>]` closeout & direct no-`plan` execution (`add-v2-finish-closeout-command`):
  - Adds `finish [<change-id>]` inside the unified `engrelay` Skill (`RULES.md` §3b & `skills/engrelay/SKILL.md`), writing `<= 60`-line execution summaries and optional `<= 15`-line quota `Checkpoint`s to `.ai/relay/<change-id>/finish.md`.
  - Supports both post-`plan` whole-change closeout (completing remaining tasks and fixing cross-WP integration defects in place) and direct no-`plan` execution without `board.md` while strictly keeping §1's `H` classification floor (auth, security, money, data integrity, cross-system contracts, migrations, and release gates MUST be `H`, never downgraded) and `> L` / cross-repo `plan` guidance.
  - Adds **Reopen-on-Edit**: when `finish` fixes an already `[x] done` upstream acceptance, BEFORE pausing at a `Checkpoint` or entering `review change`, it reopens ONLY affected items (`board.md` `Status` → `[~] in_progress`, Mermaid node, weight deducted from top `Progress`, prior `PASS` superseded in `Progress Ledger` retaining cumulative counts/signatures, affected `tasks.md` unchecked) and requires `review change` to cover both reopened fixes and remaining tasks.
  - Enforces verified `PASS` mirroring & continuation rules: pure mirror-close (`no code edits`, `Command: none`) applies ONLY when all acceptance is closed by a matching-input independent `review change PASS`; on a matching partial `PASS`, `finish` mirrors only the covered subset (never forcing `100%`) and continues implementing any uncovered unimplemented tasks while re-evaluating affected evidence/reopen and review gates (post-`PASS` drift refuses mirroring; `H` self-checks never close).
- Relay ergonomics & routing:
  - Last-WP recommendation: when `board.md` has exactly 1 remaining ready WP, `Next Step` emits `Command: finish <change-id>` as primary and `Alternate: do <change-id> <WP-XX>`; `review proposal PASS` adds `Alternate: finish <change-id>`.
  - Execution-lane one-step `(a)` vs review-lane read-only stop: review sessions stay read-only after `(a)` and stop, whereas `do`/`finish`/`fix` sessions receiving explicit owner `(a)` in-session record `(a)` retaining cumulative count and run that bounded fix immediately. Unauthorized `[~] blocked` calls still fail closed zero-write (`CURRENT` preserved) with `Command: Wait`.
  - Non-self-referential `do`: when `do <change-id> <WP-XX>` refuses out-of-scope upstream `WP-YY` edits, it routes to `do <change-id> <WP-YY>` (`Alternate: finish <change-id>`) or `Command: Wait` — never `Command: do <change-id> <WP-XX>`.
- Read-only `doctor.ps1` & tests: scans `.ai/relay/*/finish.md` via `Safe-Path` (`Finish closeout records found=...`), recognizes valid no-`plan` `CURRENT` pointers (`Active relay change=<id> (valid: direct finish, no board)`), and rejects reparse points/junctions/symlinks zero-write. Syncs bilingual `v2/README*.md` (8-command quick reference, updated Mermaid command-chain flowchart, and playbooks) and root `README*.md`.
- Size budget: `RULES.md` 66 lines plus `engrelay/SKILL.md` 65 lines = `131/150` logical lines; `agent-rules.md` stays `10/18`; fixed 10-file v2 projection unchanged.
- Pre-release working-tree evidence: after final `payload/` doc/code edits, `test-v2-workflow.ps1` passed on Windows PowerShell `5.1.26100.9818` (`62 v2 calls; 48 outcome checks.`, non-admin file symlinks skipped) and PowerShell `7.6.10` (`64 v2 calls; 48 outcome checks.`); `test-workflow-profiles.ps1` passed on both hosts (`83 profile calls; 32 outcome checks.` each) on disposable `git archive` + working-tree staging packages (`Update-Snapshot` run in staging only; root `snapshot.json` untouched). Independent subagent drills in `%TEMP%` fictional fixtures are recorded in [2026-12-09-drill.md](https://github.com/calvinfungcn/engrelay/blob/v2.3.0/docs/reviews/add-v2-finish-closeout-command/2026-12-09-drill.md). External Codex/Cursor/Claude host loading remains unverified locally.

## 2.2.0 — 2026-12-04

- EngRelay v2 `plan` granularity & board visibility: clarifies `L` as the ceiling for one cohesive, independently reviewable single-repo milestone (`可断点` allows spanning quota windows via `<= 15`-line `Checkpoint` instead of slicing into serial local-`H` layers), targets 2–5 coarse milestone WPs, keeps mandatory `> L` splits for cross-repo/multi-phase/mixed-`S`/mega scopes (no relabeling to `L`), and explicitly recognizes continuous single-repo delivery closed via independent `review change` and §7.3 mirroring.
- Board `Weight` & topology graph: `templates/board.md` and `RULES.md`/`SKILL.md` add an integer `Weight` (`占比`) column summing to `100%` (5%-step convention; top `Progress` sums `[x] done` WPs only; rebalanced to `100%` on replan without altering gates) and a compact `mermaid flowchart LR` dependency/status graph when WP ≥ 3 or dependencies exist (table `Status` and `Weight` remain sole authority; three-way sync on close or §7.3 mirror).
- Bilingual guide overhaul (`payload/docs/ai-collaboration/v2/README*.md` and root `README*.md`): adds the 7-command `/engrelay` / `$engrelay` quick-reference table, corrected Mermaid command-chain flowchart (including Checkpoint self-loop, Risk `S` empty-gate loop, `[~] blocked` owner disposition, and optional `review change`), and practical playbooks (Risk `S` fast close, quota Checkpoint pause, coarse slicing vs `review change`, ad-hoc `docs/solutions/` capture).
- Size budget: `RULES.md` 56 lines plus `engrelay/SKILL.md` 58 lines = `114/150` logical lines; `agent-rules.md` remains `10/18`. During implementation, the fixed 10-file v2 projection and behavior of `manage.ps1`, the inventory behavior of `update-snapshot.ps1`, and `doctor.ps1`, Full, Lite, and the tracked `snapshot.json` remained unchanged. Release preparation updates version metadata and generates a matching snapshot; it does not change the inventory mechanism.
- Pre-release working-tree evidence: after aligning the `v2/README*.md` flowcharts, `test-v2-workflow.ps1` passed on Windows PowerShell `5.1.26100.9818` (56 calls / 46 checks; non-admin file-symlink skipped) and PowerShell `7.6.10` (57 calls / 46 checks) using a disposable `git archive` + working-tree staging package (`2.1.0`), alongside fictional `%TEMP%` drills with independent subagent sessions covering coarse slicing, §7.3 continuous close, and actual split+merge replanning (`docs/reviews/refine-v2-plan-granularity-and-guide/2026-12-04-drill.md`). Profile/Full/Lite suites were not re-run (unchanged manager/profile payloads); external Codex/Cursor/Claude host loading remains unverified locally.

- Final clean-package verification, release inventory, and limits are recorded in the [2.2.0 release preparation](https://github.com/calvinfungcn/engrelay/blob/v2.2.0/docs/reviews/refine-v2-plan-granularity-and-guide/release-preparation.md).

## 2.1.0 — 2026-11-27

- EngRelay v2 change-level relay: the unified `engrelay` Skill adds `review proposal [<change-id>]`, `fix proposal [<change-id>]`, `review change [<change-id>]`, and `fix change [<change-id>]`. Reports are append-only at `.ai/relay/<change-id>/review-proposal.md` and `review-change.md`, keeping round history and failure signatures across rounds.
- Write limits: a change-level review writes only its report and the allowed `.ai/relay/CURRENT` pointer; it never edits `tasks.md`, `board.md`, OpenSpec, or product files. `fix proposal` changes only `openspec/changes/<change-id>/*`. `fix change` fixes confirmed defects, may update `tasks.md` when mapped acceptance is fully satisfied, never writes `board.md`, and never commits, archives, or releases. The next WP session mirrors the latest report verdict into the board ledger and WP status; a PASS whose scope names the same mapped acceptance satisfies its independent gate, and the WP closes that acceptance without another review.
- Same-acceptance inheritance: a change-level `[~] blocked` on an acceptance carries into WP `do`, and a WP-level block carries into change-level review, with one cumulative count. Unrelated acceptance is not merged.
- Two-phase target resolution: read-only identity first, then admission (report exists, last round is not `PASS`, no unauthorized or inherited block, harness verified) before any write. A refused call leaves `CURRENT` byte-identical or absent and writes nothing.
- Each `Next Step` card keeps the five-line body. Fix refusals end with the matching `review ...` command or `Command: Wait`.
- `doctor.ps1` stays read-only and recognizes a change review pointer before `board.md` exists (`Active relay change=<id> (valid: change review, no board yet)`). Other missing-board pointers report `Active relay pointer stale`. Reparse points and path escapes are rejected.
- Bilingual README and v2 docs describe the four subcommands, fixed report paths, write limits, and zero-write refusals.
- Size budget: `RULES.md` 55 lines plus `engrelay/SKILL.md` 58 lines (113 raw, 88 non-blank), within the ≤ 150 limit; `agent-rules.md` 10/18.
- Pre-release working-tree evidence: `test-v2-workflow.ps1` on Windows PowerShell 5.1.26100.9818 (56 calls / 46 checks; file-symlink case skipped because it needs elevation, directory-junction case ran) and PowerShell 7.6.10 (57 calls / 46 checks). `test-workflow-profiles.ps1` on both hosts (83 calls / 32 checks each). Each host ran on a disposable package built from `git archive` plus working-tree files. A fictional `%TEMP%` drill with independent subagent sessions covered proposal and change loops, anchor resolution, same-acceptance inheritance and isolation, admission refusals, and candidate stops; see [drill evidence](https://github.com/calvinfungcn/engrelay/blob/v2.1.0/docs/reviews/add-v2-change-review-relay/2026-11-27-drill.md). These are pre-release working-tree results, not final clean-package results. Final clean-package verification and limits are recorded in [release preparation](https://github.com/calvinfungcn/engrelay/blob/v2.1.0/docs/reviews/add-v2-change-review-relay/release-preparation.md). External Codex, Cursor, and Claude host loading remain unverified.

## 2.0.1 — 2026-11-25

- EngRelay v2 relay ergonomics: a review session may write only the change relay directory, allowed `.ai/relay/CURRENT` metadata, and `tasks.md` when acceptance is fully satisfied. `FIX REQUIRED` and a recorded `(a)` stay in that session as notes; the fixer session runs `do <change-id> <WP-XX>`, so the same review session can verify the next round.
- `plan`, `do`, and `review` end with a Next Step card. Its body is always five lines (`Primary`, `Command` or `Wait`, `Axes`, `Gate` or recovery, `Alternate` or `none`), so a missing alternate does not shorten it. One action is primary, copied commands keep the change id, and an unauthorized product/ceiling block or an unverified harness block uses `Command: Wait` for that work package.
- The Rules command field now explicitly permits `none` for a completed route with no next command, alongside executable commands and `Wait`.
- `doctor.ps1` validates the one-line `CURRENT` pointer without creating, repairing, or deleting it. The test fixture removes its junction with non-recursive `[IO.Directory]::Delete` cleanup.
- `.ai/relay/CURRENT` is a one-line active-change pointer. Explicit ids lock the call and are echoed as `Change: <change-id>`. Shorthand follows a valid pointer; a missing or stale pointer lists candidates when several boards exist. The file does not activate the workflow. `doctor.ps1` reads it without creating, repairing, or deleting it.
- Combined `RULES.md` + `engrelay` Skill: 89/150 lines. `agent-rules.md` remains 10/18.
- Pre-release implementation checks, before the final clean-package run: Windows PowerShell 5.1.26100.9818 and PowerShell 7.6.10 each ran `test-v2-workflow.ps1` (47 calls / 44 checks) and `test-workflow-profiles.ps1` (83 calls / 32 checks) on separate disposable working-tree packages built from the prior archive plus the then-current package files. The packages were not shared, because that profile test temporarily removes one unselected source file. A fictional `%TEMP%` drill covered two-session review reuse, Next Step cards, and `CURRENT` resolution. These were implementation checks, not checks of the final release package.
- Final clean-package verification and its limits are recorded in the [2.0.1 release preparation](https://github.com/calvinfungcn/engrelay/blob/v2.0.1/docs/reviews/refine-v2-relay-ergonomics/release-preparation.md).

## 2.0.0 — 2026-11-24

- **EngRelay v2 (`WorkflowProfile=v2`)**: Added a lean OpenSpec cross-platform relay profile (`payload/docs/ai-collaboration/v2/` -> `docs/engrelay/`) designed for small-quota multi-platform subscriptions:
  - Combined `RULES.md` + unified `engrelay` Skill hard-capped at ≤ 150 lines (actual `74/150`; `agent-rules.md` `10/18`), 100% original MIT-licensed text.
  - Three modes (`plan`, `do`, `review`): orthogonal Risk (`S|M|H`) + explicit review gates (no `C1–C5` review escalation), Difficulty (`C1–C5`) × Workload (`XS|S|M|L` × `可断点|建议连续`) sizing, ≤15-line cross-platform checkpoints, scoped diff/authority reads, `review PASS` vs acceptance completion with named downstream `⚠️` handoff, hard 2-round review cap catching fix-introduced P0/P1 regressions, and cumulative unfinished-acceptance history across splits/replans.
  - **BREAKING (fresh-install default)**: `scripts/manage.ps1` now defaults to `WorkflowProfile=v2` for uninstalled projects (preserving `WorkflowMode=optional` and `SkillTarget=none`), supports single-target `engrelay` Skill copies for `v2`, protects project-owned `docs/engrelay.config.md` and `.ai/relay/`, and preserves existing `full`/`lite` profiles without implicit switching.
  - Added read-only `payload/docs/ai-collaboration/v2/scripts/doctor.ps1`, Full doctor forwarding for `v2`, `update-snapshot.ps1` fixed `v2` projection check, and `scripts/test-v2-workflow.ps1`.
  - Verification scope/limits: tested across Windows PowerShell `5.1.26100.9818` and PowerShell `7.6.10` using disposable complete working-tree packages (`test-v2-workflow.ps1` 37 calls / 34 checks, `test-workflow-profiles.ps1` 83 calls / 32 checks without `-OriginalRoot`, `test-human-doc-lifecycle.ps1` 5 cases, `test-public-package.ps1` 2 pass / `frozen-161` skipped; plus `test-lite-state.ps1` 121 cases on PS 5.1) alongside fictional `v2` drills with an independent read-only subagent review and an independent writable second-session `do` continuation from a `<= 15`-line checkpoint; external Codex/Cursor/Claude host loading and real cross-platform quota switching remain unverified locally.

## 1.11.3 — 2026-11-23

- Full adds outcome readiness and tiered checks: responsible roles work continuously towards agreed observable outcomes within authorized scope, running directly relevant development checks and grouping fixes before review nodes. Distinguishes development checks, controlled trials, and final acceptance. Controlled trials describe supported capabilities and unverified items without auto-passing or adding an owner approval gate; hazardous paths touching real devices, money, production data, or external deployments must first be fixed, disabled, or isolated under authorized sandbox conditions; risk H required independent review and post-repair independent verification cannot be bypassed.
- Full adds aggregated regrouping after repeated loops: two consecutive repair-and-independent-review loops for the same unfinished mapped acceptance trigger a brief synthesis of confirmed improvements, remaining blockers, and a minimal aggregated repair/evidence plan in existing records when another formal repair or review cycle is planned, without re-triggering until two new actual loops occur. Regrouping is not a verdict, does not increment Review round, does not alter cumulative review history, and does not add a default review cap or auto-stop; merges with existing stall analysis when applicable; finite owner extension ceilings and manual relay are preserved.
- Finding triage and evidence invalidation: real risks (security, identity, concurrency, data, money, contracts) cannot be downgraded or auto-passed; project-required mechanical formatting fixes lacking explicit advance-review requirements combine with related fixes and subsequent checks without a dedicated formal round; changes that affect inputs or covered behavior invalidate prior evidence, while matching unchanged evidence continues to be reusable.
- Entries and goal-driven requests: start vs continue distinction is preserved; goal-driven requests authorize achieving outcomes within scope without waiving explicit review requests, rule-mandated independent reviews, or manual relay; specifying a single role completes authorized work and stops without executing the next role, preparing a successor handoff and transfer notice only when dispatching another role, preserving clean close and owner waits.
- Lite synchronizes outcome readiness, controlled trials, and two-loop regrouping within its existing Executor/Reviewer roles, queue, lite-1 fields, and manual relay.
- Bilingual documentation (root README, operator guides, and changelogs) synchronized with matching fictional examples. Verification limit: structural, static, and scenario checks using fictional disposable fixtures; these do not prove host adherence, runtime token savings, or business acceptance.

## 1.11.2 — 2026-11-17

- Full clarifies manual agent relay: prepare and save the successor handoff, then stop without executing that role.
  Generated commands must not forbid dispatch preparation while requesting a handoff. Actual Task Owner waits
  align `awaiting-owner-decision`, `Human Action Required: awaiting-decision`, and the Owner Decision Brief;
  manual relay remains `none` because it needs no business decision or environment preparation. No new field,
  validator or runtime behavior is added. Verification limit: contract and documentation checks do not prove
  host adherence.
- Full adds a shared task-scope evidence rule: Task Intake and material scope updates keep the smallest confirmed
  request, decision or specification reference that separates the overall goal, the current role's responsibility
  and the actual authority, with inference marked. A design-only instruction does not cancel an existing
  implementation authorization, and an absent command is neither a prohibition nor a grant. Source or mapping
  conflicts go to Chief Designer for a minimal check without a new Design Review. Canonical start/continue Skills,
  role prompts, templates, handoff schema, agent rules and operator guides reference this one rule; no field,
  ledger, approval, validator or runtime logic is added. Verification limit: fictional structural and static
  checks only; they do not prove host adherence or business acceptance.

## 1.11.1 — 2026-11-17

- Full clarifies the design-to-implementation relay: a design role's end does not by itself close an Execution
  Batch. Authorized implementation still mapped in the same batch dispatches the implementer; an evidenced
  independent design deliverable may close with the remaining parent work and one copyable follow-up request;
  a design-only mapping that omits authorized implementation returns to Chief Designer for a minimal check
  without a new Design Review or approval. Closed-batch guidance, Task Intake, role cards, templates and the
  operator guides follow one shared rule; no field, state, approval or runtime logic is added.
- Verification limit: fictional routing, structural, anchor and focused evidence-correspondence checks; these do not
  prove consistent host adherence, host loading or business acceptance. Lite and validator behavior are unchanged.

## 1.11.0 — 2026-11-15

- Review budget no longer blocks normal routes by count alone (BREAKING for the former default
  three-verdict stop). A `Review round` of 3 or higher does not block agent dispatch or executable continue
  by itself. A valid structured `review-budget-extension` line for the batch limits those routes to
  `from <= Review round < through`; a malformed, cross-batch, below-`from` or at-`through` line blocks them.
  Existing field names, owner-decision waits and historical counts are unchanged. A handoff that relied on
  the old default stop may route differently after a complete upgrade of both the validator and the managed
  entry; mixed old/new packages can conflict and must be resolved by the project.
- Adds a same-finding no-progress rule: two consecutive repair-and-review loops without newly verified
  evidence that narrows the root cause or removes the blocker, and no independently verified material improvement for that finding, pause that finding's repeated loop for one
  technical analysis; an executable disposition within existing authorization proceeds normally, and decisions are routed to the Task Owner only for authorization, business, risk or
  material cost; no numeric cap, field or state is added.
- Lite rejects a damaged or expired structured `review-budget-extension` whose value sits on the next non-empty
  line of its `Task Owner decision` field, for both dispatch and executable continue; ordinary prose, fenced
  examples and the next field grant and limit nothing.
- Full technical-disposition guidance no longer forces a fixed single fix loop into `REVISE`, `STOP` or `SPLIT`:
  an in-scope executable disposition returns to the responsible role under existing authorization, `REVISE` is
  for a material design revision, and finite ceilings and confirmed stalls keep their limits.
- Clarifies closed-batch guidance for a standing parent-proposal authorization under manual relay.
- Environment and evidence: an unavailable environment or unverified entrypoint is recorded as a gap with its Resume condition; authorized work that does not depend on it continues; an unchanged, already-recorded blocked dependent check is not redispatched; simulated results never prove a real authenticated or data entrypoint.
- Context and capability advice: handoffs carry the minimal Routing and gap, and each role reads only the sections its actual action triggers; an environment gap is never a low rating for the implementer; older handoffs without the capability line stay valid, and the user chooses the tool, model and reasoning strength.
- Verification limit: validator and fixture checks cover structure only, using fictional disposable
  directories. They do not prove host adherence, reviewer independence, business acceptance or token savings.

## 1.10.4 — 2026-11-07

- Full tasks default to manual relay across platforms on formal agent dispatch for new tasks:
  saves, reads back, and validates handoff with expected state, adds top human transfer notice blockquote,
  provides advisory capability tier (C1–C5) and copy-ready Operator Command, and ends turn for the operator
  to relay it; autonomous launch via subagents, external CLIs, or APIs is prohibited. Explicit automated
  progression applies only when authorized in Constraints and supported by the host. In-role micro-steps
  and user-launched executable `continue` proceed directly without pausing at each tool call.
- Lite supports opt-in manual relay via task constraints or project configuration preferences, while
  preserving default sequential queue execution for active agents; retains 11 lite-1 fields and existing enums intact.
- Clarifies that `Human Action Required: none` summarizes no business decision or immediate environment block
  rather than an absence of manual operator transfer; honestly discloses legacy machine consumer misinterpretation.
  Provides bounded portable guidance for shared vs. non-shared / read-only workspaces, noting that tool separation
  does not establish review independence.
- These specification and guidance updates do not guarantee all-host agent compliance or token savings.

## 1.10.3 — 2026-11-06

- Closed-batch replies explain the evidenced result, remaining or unknown scope,
  no next role and an applicable next step. Clear authorized follow-ups enter existing
  Task Intake in-session while preserving closure, review counts and finite limits.
- Full entries and shared rules read references by actual route, retaining project
  instructions, new-agent refresh, source recovery and boundary validation. The
  Operator Command skeleton has six parts. Lite retains its approved queue and gives
  status and a Lite next step when no item is executable.
- These guidance changes do not establish all-host Agent adherence or token savings.

## 1.10.2 — 2026-11-03

- Clarifies review closure, evidence quality, and post-closure boundaries across Full and Lite:
  preserves complete independent review before archive covering all authorized acceptance,
  final diff, compatibility, evidence correspondence, documentation, and delivery privacy in
  one aggregated round without skipping on prior PASS; continuing unfinished acceptance under
  a new name preserves cumulative counts without capacity reset; an authorized single review
  at capacity or post-closure evaluates only that bounded scope without granting three new fix
  cycles.
- Enforces evidence correspondence between claimed entrypoint, input, environment, and observed
  result (old upload success cannot prove FileId success; unverified if lacking).
- Bounded rechecks reuse matching evidence for unchanged inputs, while shared contract changes
  or invalidated evidence expand checks along the blast radius.
- Enforces delivery privacy for review artifacts and staged copies using fictional aliases,
  dated errata for count mismatches, and minimal redaction without exposing private values in diffs.
- Bounded archive checks scale to spec synchronization and completeness, ending on pass, with
  unrelated global check failures reported separately.
- Advisory delivery quality rating adds rework attribution (implementation, fix, evidence
  interpretation, review artifact, or unknown) when evidence allows, without blaming the
  implementer for unexplained gaps or review artifact disclosures.
- Actual agent observations are recorded in source review history for five bounded fictional
  scenarios: wrong evidence,
  a local redaction recheck, a shared-contract blast-radius change, a post-closure or
  capacity-limited review, and bounded archive verification. These observations do not
  claim business behavior, package installation, a new Lite session-isolation result,
  all-host adherence, or fixed token savings.
- Adds a source-only first-handoff sample with bilingual guidance and a fixed
  OpenSpec exercise. Two repaired internal A/B runs reached local S closure on
  Windows PowerShell 5.1 and PowerShell 7; earlier partial runs and the failed
  attempt remain recorded. The affected sample behavior received independent
  review, with the cumulative review history preserved. This does not establish
  external G0, a ten-minute completion, host loading, or all-host adherence; external
  G0 remains incomplete. The sample is source-only.

## 1.10.1 — 2026-10-30

- Hardens Lite validation so executable `continue` and dispatch both respect the
  cumulative review allowance, while valid waits, closes and finite owner grants
  retain their existing behavior.
- Reads source metadata only outside fences and requires one complete, closed
  `text` command in its actual action section. It rejects longer task-ID prefixes,
  commands borrowed across real H1 headings, and keeps `text` info-string matching
  case-insensitive for compatibility. Correctly formed existing commands remain
  valid; malformed handoffs previously accepted may now be rejected.
- Corrects the Lite release guidance and synchronizes the paired human guides.
- The focused Lite suite passed 97/97 on Windows PowerShell 5.1 and 97/97 on
  PowerShell 7. An independent review also passed 24 additional command-boundary
  calls. These checks cover the stated inputs; they do not prove real-agent
  adherence, host loading, business acceptance or deployment.

## 1.10.0 — 2026-10-25

- Aligns Full start/continue, Common Preflight and Lite reading guidance: reuse of known-unchanged
  references within a session, reread on a new agent, missing context, changed inputs or a rule
  question. Mandatory module instructions and triggered Skills still apply.
- Adds optional Lite project preferences for tools, models, reasoning, existing review launch,
  limits and isolation. Blank or unavailable entries never block work or grant permission, and
  existing project instances are not overwritten.
- Adds by default an advisory 1–5 delivery rating (or `not scored`) to existing Code Reviewer and
  fix verification conclusions, briefly repeated in the final response; no new review, field or file.
- Adds bounded evidence examples to the operator guide (externalized output, one minimal capture,
  count erratum, fully read-only return) and Lite queue completion and organization guidance,
  without automatic moves.
- Evidence examples use fictional samples. The earlier bounded Phase 3 S/M/H and queue
  exercises have invocation evidence. Separately, this context/feedback improvement
  received independent review on one S continuation and one normal M implementation;
  fixed-input evidence used text only. This does not establish all-host adherence,
  token savings, business acceptance or causal improvement.

- Adds fixed Lite/Full profiles in the shared protected manager, manifest v2,
  trusted v1.9.6 Full Upgrade conversion and retained Lite project configuration.
- Adds Lite short rules, templates and read-only state/diagnostic tools with
  isolated runtime, independent reviews, cumulative limits and explicit sources.
- Keeps Full as the new-install default, preserves existing profiles and rejects
  implicit switches, private Lite adoption and unsupported discovery targets.
- Manifest v2 is refused by the original v1.9.6 manager. Keep matching managers
  and recovery material; Upgrade, repeated Install and SetMode do not switch profiles.
  Lite supports only SkillTarget none and provides no process wake-up or automatic
  migration of unfinished tasks.
- Adds focused PowerShell 5.1/7 subprocess fixtures and completes bounded actual-agent
  S/M/H, handoff and queue exercises. Independent implementation verification and
  final review passed. Sixteen lifecycle processes covered
  Full/Lite Install, CheckVersion, Status and Uninstall across both PowerShell hosts;
  diagnostics made no changes and uninstall preserved project-owned content.
- Reuses earlier upgrade/refusal and protection evidence only for matching inputs.
  Fictional samples on observed hosts do not establish all-host/model adherence,
  business acceptance, zero omissions, token/latency savings or causal improvement.
  The 86.3% comparison concerns static AGENTS.md bytes only. A committed clean export
  and matching snapshot are required for a complete package; this entry does not
  certify host loading, proposal archival or publication.

## 1.9.6 — 2026-10-21

- Adds single-line anchor references to the shared `README.md#optional-sizing-and-effort`
  definition from Chief Designer Focus and Implementation Engineer's material effort
  change sentence, enabling estimation-aware roles to reach the shared guidance without
  expanding required reading or copying interval tables.
- Aligns `ai-collab-start` step 4 wording to use `Initial role` instead of `the first role`.
- Conducts an empirical pilot across lean-rule and sizing reachability scenarios (S1–S7)
  to record agent observations, required-reading context, and tool invocations for P2 and
  context-consolidation decision inputs.
- The independent review passed at round 7; the cumulative review history remains
  7/7 and was not reset. P2 process statistics and context consolidation remain pending
  decisions. Primary-host S5–S7 samples were unavailable and Codex substitutes were
  used; both baseline and candidate located the existing sizing guidance. The limited
  sample does not establish performance improvement or causal effect.

## 1.9.5 — 2026-10-20

- Makes the advisory capability line a required output for a new agent dispatch: the
  first `Current Status` line states the `Cn` tier and the final reply echoes it. The
  value is a suggestion, not a gate; older handoffs without the line stay valid and are
  not backfilled. Entry skills, Common Preflight, operator guides and both README
  editions now say so.
- Adds optional rough sizing (L1–L5 for product source) and human-effort guidance to
  Process Metrics, and states that progress is judged by new evidence rather than by a
  handoff count. Sizing never gates routing.
- Removes the optional-line ambiguity from the README and operator-guide capability
  wording.
- Confirms the `improve-lean-progress-and-capability-handoff` change in OpenSpec
  navigation. Automatic process statistics remain deferred.
- Independent review passed; CR-01 was verified. The runtime validator and manager
  bytes are unchanged, and historical suites were not rerun for this change.

## 1.9.4 — 2026-10-19

- Narrows source-matched recovery. Candidates are only review records named by the
  review index and result or response files that the live handoff (including Next
  output files) or current task names by path; directories are never scanned. A new
  container without a real prior SHA256 is reported as missing evidence, never restored
  as pending. Only legacy index-linked review records and legacy response handoffs keep
  the no-fingerprint branch. A batch restores at most one pending transfer and restores
  none when any same-batch candidate is in conflict or lacks evidence.
- Adds a planned session end and long-check checkpoint rule to the canonical role
  rules: a same-role session end is a handoff boundary, and a long check may keep one
  checkpoint with its external log, stated as not yet passed.
- The project adoption guides explain project-owned historical statements outside the
  managed block: the project coordinates them, and package changes do not rewrite them.
- The applied check compares the Routing section and the action section of the
  transfer's Next action (Operator Command, Current Status including any
  Continuation Command, Owner Decision Brief, or Review Or Task State Impact), after
  line-ending normalization and with fence-aware section reading. Same-revision
  differences are conflicts, and two or more pending candidates are a conflict.
- Taking over an executable continue records the actual Current agent and increments
  `State revision`, so a superseded transfer compares as advanced and is not replayed.
- A read-only subagent result is published directly by the active permitted writer,
  or saved first as a recovery container in a batch-scoped result path. Existing
  result files are never overwritten, and the writer's reply states the findings.
- Recovery containers use an outer fence longer than any backtick run inside them.
- `agent-rules.md` and the generated managed heading now describe the selected
  ai-collaboration workflow instead of legacy execution. The managed-block
  replacement algorithm is unchanged; existing managed blocks keep their current
  heading until an official upgrade regenerates them.
- On each of Windows PowerShell 5.1 and PowerShell 7, recovery fixture rehearsals
  passed 47 cases and the final independent follow-up passed 17 focused cases.
  The runtime validator is unchanged from v1.9.3; its historical full suite was
  not repeated for these protocol changes. Fixture checks do not establish
  real-agent or host adherence.

## 1.9.3 — 2026-10-19

- Makes handoff persistence explicit: formal dispatches name writable handoff
  outputs and add no unsourced `.ai/` write ban; real boundaries are saved, read
  back and validated; a read-only subagent result is persisted by the active
  permitted writer, or kept as a complete response handoff when none remains.
- Adds source-matched recovery for a same-batch review or response handoff that
  the live file predates, by fingerprint and revision, without recounting or
  replaying a verdict.
- Adds optional `validate-runtime-state.ps1` expectation parameters
  (`ExpectedBatchId`, `ExpectedNextAction`, `ExpectedNextRole`,
  `ExpectedReviewRound`, `ExpectedStateRevision`). Existing calls without them keep
  their behavior; updated boundaries must pass the decided values.
- These changes add structure and stated-value checks and documented procedures.
  They do not wake processes, authenticate logs, prove host compliance, or certify
  business acceptance.
- On each of Windows PowerShell 5.1 and PowerShell 7, the full validator suite
  passed 262 cases, expected-state checks passed 33 cases, and recovery protocol
  rehearsals passed 43 cases. The legacy no-fingerprint recovery branch received
  static review only; these checks do not establish real-agent or host adherence.

## 1.9.2 — 2026-10-18

- Fixes autonomous continuation handoffs: later environment notices are neutral
  previews without a current human-action requirement; `Human Action Required`
  summarizes immediate action; executable `continue` includes a self-contained
  Continuation Command; and an active capable agent chooses its local CLI/IDE host
  within existing authorization. Real waits, independent review, and review limits
  remain enforced.
- Updates canonical entry guidance, templates, validators, and structural
  regression coverage. The affected validator suite passed 229 cases on both
  Windows PowerShell 5.1 and PowerShell 7 (39 new scenarios and 190 existing
  cases); OpenSpec strict validation, whitespace checks, and the scoped local-link
  check also passed. Independent follow-up review verified the identified
  must-fix findings and the response-handoff template consistency correction.
- These checks cover protocol structure and compatibility. They do not certify
  natural-language authorization, real CLI/IDE adherence, automatic process
  wake-up, real-project deployment, or business acceptance.

## 1.9.1 — 2026-10-18

- Documents evidence-backed ordinary `accepted` closure: finalize handoff inputs,
  run the existing structure validator on those inputs, and record command,
  exit code, diagnostics, and input correspondence in external evidence without
  writing validation output back into the validated handoff. Adds paired
  English/Chinese follow-up navigation under source OpenSpec READMEs. These
  rules are agent duties only; they do not change validator algorithms or add
  machine fields. The independent round-three review verified the technical
  fixes, and the batch converged to ordinary `accepted` closure with matching
  external evidence and a successful final structure check. These checks do not
  certify log authenticity, agent or host adherence, or business acceptance.

## 1.9.0 — 2026-10-18

- Adds advisory C1–C5 capability tier guidance on agent dispatch: one line under
  handoff `Current Status`, fixed next-role defaults, and concise bilingual
  operator/README entry points. Tiers are manual model-selection hints only; they
  do not add machine fields, qualification gates, or host loading proof.
- Clarifies dotted OpenSpec task references and file-only handoff evidence in
  canonical templates and the handoff schema; check commands, outputs and exit
  codes belong in result files.
- Adds paired first-trial Quickstarts and README links covering a Git baseline,
  PowerShell 7, explicit activation, A/B handoffs, two Windows troubleshooting
  cases, and trusted offline package checks. Host troubleshooting and the
  complete-package inventory/hash walkthrough remain untested; these documents
  do not establish host loading or business acceptance.
- Adds a capability overview and a short task-flow example to both README editions.
- Clarifies the distinction between selectively adapted Compound Engineering
  Skills and unbundled Superpowers references, with a pinned Superpowers license
  reference and redistribution notice guidance.

## 1.8.0 — 2026-10-16

- Makes `ai-collab-start` the recommended entry while keeping
  `ai-collab-requirements`; start reuses the conditional Requirements Analyst
  contract in the same session when business ambiguity requires it.
- Selectively adopts applicable Compound Engineering review and debug rules
  (PR 1791/1792/1852) without importing upstream lifecycle, taxonomy, or
  transport features.
- Adds paired human documentation for operators, adoption, hosts, contributing,
  development, changelog, licensing, OpenSpec navigation, and review index;
  deploys four new managed human guides under `docs/ai-collaboration/`.
- Registers exact layout transitions for public v1.7.0/v1.7.1 packages and adds
  a focused protected lifecycle fixture for the new human guides.

The reviewed 63-file candidate passed the focused lifecycle scenarios on Windows
PowerShell 5.1 and PowerShell 7, including upgrade, preservation, refusal, and
uninstall cases. OpenSpec strict validation and whitespace checks passed. These
checks do not establish live Agent behavior, host loading, real-project
deployment, or business acceptance. C1–C5 handoff capability guidance remains
outside this release.

## 1.7.1 — 2026-10-15

- Adds first-install guidance showing the selected SkillTarget, the target project's
  canonical Skill path, and the discovery directory when applicable.
- Clarifies that the default `none` installation supports direct canonical Skill
  reading; new Codex installations can explicitly choose `agents`, with `codex`
  retained for compatibility.
- Keeps the original PowerShell success stream and exit behavior; additional
  guidance uses the information stream and can be suppressed with `6>$null`.
- Updates both README editions, adds an English maintainer starting prompt, and
  archives the completed OpenSpec change and three Review rounds in the source.
- Verifies focused guidance, lifecycle protection, and v1.7.0 upgrades on Windows
  PowerShell 5.1 and PowerShell 7 using disposable fixtures.

Host loading, real-project deployment, and business acceptance remain separate
checks. C1–C5 handoff capability guidance is not included in this version.

## 1.7.0 — 2026-10-14

- Introduces the public EngRelay name and English/Simplified Chinese README editions.
- Preserves ai-collaboration installation identifiers and existing managed upgrades.
- Removes private project snapshots, runtime evidence, workstation setup, and old
  Git history from the proposed public distribution.
- Applies the MIT License to original material and retains third-party notices.
- Provides a complete package inventory and focused Windows PowerShell 5.1/7 evidence.

This is the first EngRelay public release, derived from the local 1.6.1 package.
Earlier local packages are not represented as historical GitHub releases.
Package fixtures do not establish real-project deployment, host loading, or
business acceptance.
