---
name: engrelay
description: >
  Use only when the current task explicitly selects EngRelay (v2). Supports
  plan (OpenSpec orchestrator), triage (2-phase exception takeover), do (WP
  execution/checkpoint), finish (whole-change closeout & direct no-plan),
  review (independent M/H review/verification), and change-level review/fix.
  Never self-activates.
---

# EngRelay v2 Skill Router

Apply **only** when EngRelay v2 is selected for this task.
Read `docs/engrelay/RULES.md` first, plus optional `docs/engrelay.config.md`
and `.ai/relay/<change-id>/board.md` when active.

## Target Lock Check
1. Explicit `<change-id>` wins and stays locked.
   Otherwise read one-line `.ai/relay/CURRENT`.
2. Echo `Change: <change-id>` first.
3. Require `scope:` for `finish` focus and `target:` for `triage`
   (bare identifiers resolve only as `<change-id>`).
   If ambiguous or missing, read `docs/engrelay/references/edge-cases.md`
   and fail closed with zero writes (`Command: Wait`).

## Mode Dispatch Checklist

- **`plan <change-id>`**: Read active OpenSpec + one `docs/solutions/` check →
  slice 2–5 coarse WPs (`Weight` = `100%`, Mermaid when WP ≥ 3 or deps exist) →
  write `.ai/relay/<change-id>/board.md` and `CURRENT` → emit 5-line card.
  Do not start `do`.
- **`do <change-id> <WP-XX>`**: Check `board.md`, checkpoint, unconsumed persisted auth
  (no re-ask for `(a)`) → implement & test continuously →
  update `wp-XX.md` (≤60 lines) → empty gate (`S`) closes WP and refreshes
  `Status` + Mermaid + `Progress` % → emit 5-line card.
- **`finish [<change-id>] [scope: <selector>]`**: Implement & test all local
  work continuously (no status/smoke/partial-edit stop; §1 `H` floor) → `finish.md`
  (≤60 lines) → precheck required docs/archive before `review change` →
  direct-close only satisfied empty-gate (`S`) items → emit 5-line card.
  On upstream edits, `scope:`, or read-only `PASS` mirror,
  read `docs/engrelay/references/edge-cases.md`.
- **`review <change-id> <WP-XX>`**: Confirm independence → inspect `board.md`,
  `wp-XX.md`, and full WP diff scope → write ≤50-line verdict
  (`PASS|FIX REQUIRED`, `BLOCKER` with finite criteria, `NOTE`, `⚠️`) →
  on `product` `(a)`, persist unconsumed `## Recovery / Owner disposition`
  to `.ai/relay/<change-id>/` + `Progress Ledger`, route `do <change-id> <WP-XX>` →
  never edit product/config/tests → emit 5-line card.
- **`review|fix proposal|change [<change-id>]`**:
  Read `docs/engrelay/references/change-review-and-archive.md` before writing.
- **`triage [<change-id>] [target: proposal|change|<WP-XX>]`**:
  Read `docs/engrelay/references/triage-protocol.md` before writing.

## Always-On Guardrails

1. **Checkpoint trigger**: Only on explicit user pause or verifiable host
   hard-limit signal, with `Trigger: user_pause` or
   `Trigger: host_hard_limit: <signal>` (≤15 lines).
2. **Wait format**: Every `Command: Wait` lists 1–3 numbered actionable options
   immediately before the 5-line card and names the single blocker in `Gate`.
3. **Reference loading**: Load `docs/engrelay/references/*.md` on demand only
   when the corresponding scenario triggers.
4. **Optional helper**: `docs/engrelay/scripts/relay-ctl.ps1`
   (`resolve|sync-board|checkpoint|validate-card|check-exit`).

MIT License: Copyright (c) 2026 calvinfungcn and EngRelay contributors
(see `docs/engrelay/LICENSE`).
