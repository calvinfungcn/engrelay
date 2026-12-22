# Proposal review — harden-v2-anti-early-stop-and-host-hooks

## Round 1

Verdict: FIX REQUIRED
Reviewer: Codex (GPT-6), independent session. No prior report, board or finish record.
Inputs: proposal, design, both spec deltas, tasks, baseline specs and canonical payload v2 RULES.md.
Check: openspec validate harden-v2-anti-early-stop-and-host-hooks --strict passed (structure only).

- BLOCKER B1 (2.1–2.2, checkpoint-freshness, count 1). design.md:46 and engrelay-v2-relay delta:80 accept an existing checkpoint. After a pause, a later turn can resume the same WP, do nothing and repeat its command indefinitely. Require evidence tying the checkpoint to this turn and target. Test a stale checkpoint with a new loop versus a fresh pause and fail open on unverifiable input.
- BLOCKER B2 (2.1–2.2, finish-scope-routing, count 1). design.md:50 treats same-change finish as a loop. After section 3 closes, finish A scope: section 3 can legitimately hand off to finish A for remaining work (baseline engrelay-v2-relay:434,464–466). Compare resolved command and scope. Test that transition alongside a genuine same-scope loop.
- BLOCKER B3 (1.1, pause-precedence, count 1). Delta engrelay-v2-relay:5 and design.md:34 forbid zero-edit checkpoints even when the user pauses or the host stops before the first edit. The quota scenario requires one. Exempt genuine pauses and hard stops and test both against ordinary discovery.
- NOTE Preserve the explicit summary path, status, review gate and numbered Wait obligations in baseline engrelay-v2-relay:97. Distinguish recovered tool failures from unresolved blockers.
- NOTE Separate independent H review and post-repair verification from fixture results. Assess formal records if required, substantive revisions and optional live-host evidence separately. Keep composite tasks open until all parts pass.
- ⚠️ Cannot verify host loading, trust or runtime behavior from proposal artifacts.

Primary: Separate proposal revision session
Command: fix proposal harden-v2-anti-early-stop-and-host-hooks
Axes: unknown
Gate: Resolve B1–B3 before planning
Alternate: none


## Revision Feedback (Round 1)

- **B1 (`2.1–2.2, checkpoint-freshness`) — Fixed**: Updated `proposal.md`, `design.md` (Decision 2 & Risks), `specs/engrelay-v2-relay/spec.md` (added dedicated stale-vs-fresh-vs-unverifiable checkpoint scenario & tightened Requirement), and `tasks.md` (`2.1`, `2.2`) so `Checkpoint` exemptions require both target binding (`.ai/relay/<change-id>/wp-XX.md` or `finish.md`) and current-turn freshness evidence (current-turn transcript write event, `LastWriteTimeUtc >= T_turn_start`, or matching `turn_id`). Confirmed stale checkpoints do not excuse a new self-referential loop (block once); fresh pauses pass; unverifiable freshness/input strictly fails open.
- **B2 (`2.1–2.2, finish-scope-routing`) — Fixed**: Updated `proposal.md`, `design.md` (Decision 2), `specs/engrelay-v2-relay/spec.md` (added scoped-to-unscoped handoff vs same-scope loop scenario), and `tasks.md` (`2.1`, `2.2`) to normalize and compare resolved `(mode, resolvedChangeId, targetOrScope)`. Legitimate scope-change handoffs such as `finish A scope: section 3` → `Command: finish A` (or another scope) pass; genuine same-scope loops (`finish A scope: section 3` → `finish A scope: section 3`, or unscoped `finish A` → `finish A`) block once.
- **B3 (`1.1, pause-precedence`) — Fixed**: Updated `proposal.md`, `design.md` (Decision 1), `specs/engrelay-v2-relay/spec.md` (Requirement text, quota scenario, and added explicit zero-edit pause-precedence contrast scenario), and `tasks.md` (`1.1`, `2.2`) to explicitly exempt genuine user pauses and verifiable host hard-limit/termination signals even before the first product edit (recording the trigger/signal in a ≤15-line `Checkpoint` without review), contrasting against ordinary zero-edit discovery loops.
- **NOTE 1 (baseline obligations & tool-failure distinction) — Fixed**: Restored all baseline `engrelay-v2-relay:97` obligations in `specs/engrelay-v2-relay/spec.md`, `design.md`, and `tasks.md` (`1.1`) (`.ai/relay/<change-id>/wp-XX.md` summary path, status reporting, risk-escalation gate refresh, forbid `DONE_WITH_CONCERNS` self-close, and 1–3 numbered options on every `Wait` path); distinguished unresolved blocking tool/policy failures (`Command: Wait`) from recovered transient tool errors (continue local work; removed loose prose-error bypass from `design.md` Decision 2).
- **NOTE 2 (duty separation & composite tasks) — Fixed**: Separated disposable fixture/staging checks (`2.2`, `4.1`, `4.3`), substantive bilingual documentation revision (`4.2`), independent `H` code review & post-repair verification (`5.1`, explicitly clarifying formal `docs/reviews/<change-id>/` archive is not required unless explicitly requested by the owner), and optional live-host evidence (`Workflow follow-up`), while reiterating composite tasks remain unchecked until all parts and gates pass.
- **Checks**: `openspec validate harden-v2-anti-early-stop-and-host-hooks --strict` passed (exit 0, structure only). Scope limited strictly to `openspec/changes/harden-v2-anti-early-stop-and-host-hooks/*` and `.ai/relay/harden-v2-anti-early-stop-and-host-hooks/review-proposal.md`; zero product code edited.

## Round 2

Verdict: FIX REQUIRED
Status: [~] blocked (B1 only, tasks 2.1–2.2 and dependent acceptance)
failure_class: product
Reviewer: Codex (GPT-6), original independent review session, no revision authorship.
Inputs: Round 1 feedback, revised proposal, design, both spec deltas and tasks. Scope limited to B1–B3 and revision regressions.

- BLOCKER B1 (checkpoint-freshness, cumulative count 2). design.md:47–48 permits opposite decisions for the same input. A turn T2 edit to the heading of wp-01.md updates its timestamp and creates a write event, while the last checkpoint still carries T1. Line 47 permits the loop, but line 48 and engrelay-v2-relay delta:85–86 require one interception. Give verified checkpoint identity precedence over unrelated file edits. Add this mixed-evidence case to 2.2 alongside a new T2 pause and unverifiable evidence (fail open).
- B2 resolved (finish-scope-routing, historical count 1). Design lines 42, 53, 58 and delta lines 90–91 distinguish a scope change from the same-scope loop.
- B3 resolved (pause-precedence, historical count 1). Design line 35 and delta lines 9–15 permit a genuine pause or hard stop before edits.
- NOTE Tasks 1.1 and 5.1 preserve baseline obligations and separate H review and verification from fixtures, substantive docs and optional host evidence.
- Check: openspec validate harden-v2-anti-early-stop-and-host-hooks --strict passed (structure only).
- ⚠️ Cannot verify actual host loading or hook behavior at proposal stage.

1. (a) Authorize one bounded B1 revision and recheck, retaining counts.
2. (b) Defer B1 and keep affected acceptance unchecked.
3. (c) Record owner-limited acceptance with the residual risk, without technical PASS.

Primary: Owner
Command: Wait
Axes: unknown
Gate: Owner disposition required for B1 after Round 2
Alternate: none

## Recovery / Owner disposition

Owner explicitly authorized (a) after Round 2 for B1 only: 授权仅针对 B1 追加一次修订与复审，保留累计记录。
Scope: checkpoint-freshness (tasks 2.1–2.2), precedence of checkpoint identity over unrelated file writes and the mixed-evidence fixture.
History retained: failure_class: product, cumulative count 2, latest verdict FIX REQUIRED. B2 and B3 remain resolved.
Remaining authorization: one proposal revision in a separate session and one independent Round 3 recheck of B1 and revision regressions. Neither has been consumed. No additional cycles authorized.

Primary: Separate proposal revision session
Command: fix proposal harden-v2-anti-early-stop-and-host-hooks
Axes: unknown
Gate: B1 evidence precedence and mixed-evidence regression coverage
Alternate: none


## Revision Feedback (Round 2)

- **Authorization & History**: Executed bounded owner-authorized `(a)` proposal revision for **B1 only** (retaining `failure_class: product`, cumulative count 2; B2 and B3 remain resolved and untouched). Consumes the authorized revision step; one independent Round 3 recheck remains.
- **B1 (`2.1–2.2, checkpoint-freshness`, evidence precedence & mixed-evidence coverage) — Fixed**:
  - Replaced the unordered `OR` freshness conditions in `design.md` (Decision 2 & Risks) with a strict, mutually-exclusive 4-tier ordered hierarchy (first applicable tier decides; higher tiers strictly override lower tiers):
    1. **Tier 1 (Verified checkpoint identity — highest precedence)**: (1a) latest `Checkpoint` `turn_id` vs current `turn_id` (match → fresh/allow; mismatch → stale/block once, strictly overriding unrelated file writes and updated `mtime`); (1b) when 1a does not apply, latest `Checkpoint` parseable UTC/ISO timestamp `T_ckpt` vs `T_turn_start` (`>=` → fresh/allow; `<` → stale/block once, likewise overriding unrelated edits and `mtime`).
    2. **Tier 2 (Inspectable current-turn checkpoint-content write — only if Tier 1 did not decide)**: if current-turn transcript write/edit payloads for that exact target file are inspectable, any write adding/updating a `Checkpoint` block → fresh/allow; if all inspectable writes only touch non-`Checkpoint` content (e.g., heading/note edits) → stale/block once; opaque/truncated payloads fall through to Tier 3.
    3. **Tier 3 (File `LastWriteTimeUtc` fallback — only if Tiers 1 & 2 did not decide)**: `< T_turn_start` → stale/block once; `>= T_turn_start` → fresh/allow.
    4. **Tier 4 (Unverifiable freshness)**: when Tiers 1–3 cannot decide → strict **fail-open** (allow).
  - Updated `specs/engrelay-v2-relay/spec.md` (`Portable host stop-hook guardrail for explicit execution turns` Requirement and `Stale checkpoint from earlier pause blocks a new loop while fresh pause and unverifiable freshness pass` scenario), `tasks.md` (`2.1`, `2.2`), and `proposal.md` to enforce this strict precedence and require the **mixed-evidence fixture** (`T2` heading/unrelated edit to `wp-01.md` updating `mtime` & emitting a `T2` write event while latest `Checkpoint` still carries `T1` identity or inspectable `T2` writes do not touch `Checkpoint` → blocks once) alongside a pure stale checkpoint, a genuine fresh `T2` pause/hard stop, and unverifiable evidence (fail-open).
- **Checks**: `openspec validate harden-v2-anti-early-stop-and-host-hooks --strict` passed (exit 0, structure only). Edits strictly limited to `openspec/changes/harden-v2-anti-early-stop-and-host-hooks/*` and `.ai/relay/harden-v2-anti-early-stop-and-host-hooks/review-proposal.md`; zero product code edited.

## Round 3

Verdict: PASS
Reviewer: Codex (GPT-6), original independent review session, no revision authorship.
Scope: owner-authorized (a) recheck of B1 and revision regressions only. The additional revision and recheck are consumed. B1 resolved, historical failure count 2 retained. B2 and B3 remain resolved.
Inputs: Round 2 feedback, proposal.md:13, design.md:44–62,97, engrelay-v2-relay delta:66,85–86, tasks.md:9–10 and workflow-profiles delta.

- BLOCKER: none. Verified checkpoint identity takes priority over unrelated edits. A T1 checkpoint with a T2 heading edit still triggers one interception for a new same-target loop. A genuine T2 pause passes. Unverifiable freshness fails open.
- NOTE: Task 2.2 explicitly requires the mixed-evidence fixture. Keep fixture results, substantive documentation, independent H review and post-repair verification separate from optional live-host evidence. No formal archive required by default.
- Check: openspec validate harden-v2-anti-early-stop-and-host-hooks --strict passed (structure only).
- ⚠️ Cannot verify hook execution, host trust or loading at proposal stage. No implementation tasks closed.

Primary: EngRelay planning session
Command: plan harden-v2-anti-early-stop-and-host-hooks
Axes: unknown
Gate: Proposal passed. Retain H review and post-repair verification for implementation.
Alternate: finish harden-v2-anti-early-stop-and-host-hooks
