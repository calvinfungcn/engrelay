# EngRelay v2

[简体中文](README.zh-CN.md) · [Rules](RULES.md) · [Skill](skills/engrelay/SKILL.md)

EngRelay v2 is the lean cross-platform relay profile for OpenSpec changes, designed for small-quota multi-platform subscriptions. It replaces heavyweight role chains and per-handoff validation with Risk-driven gates (`S|M|H`), orthogonal Difficulty × Workload × Weight (`C1–C5` × `XS|S|M|L` × `100%`), lightweight checkpoints, and a hard two-round review circuit breaker.

## Install

Run from an extracted trusted package outside the target project:

```powershell
& ./scripts/manage.ps1 -Action Install -ProjectRoot $project
# Optional host skill discovery copy:
& ./scripts/manage.ps1 -Action Install -ProjectRoot $project -WorkflowProfile v2 -SkillTarget cursor
# Optional portable Stop Hook guardrails (none | codex | agy | grok | all):
& ./scripts/manage.ps1 -Action Install -ProjectRoot $project -WorkflowProfile v2 -StopHookTarget codex,agy
```

New installs default to `WorkflowProfile=v2`, `WorkflowMode=optional`, and `SkillTarget=none`. Existing `full` and `lite` installations retain their recorded profile on `Upgrade` and `SetMode`.

## Command Quick Reference

Use `/engrelay ...` in Antigravity / Cursor / Claude or `$engrelay ...` in Codex CLI. Omit `<change-id>` to reuse `.ai/relay/CURRENT` once locked:

| Command | Mode | Typical Use |
| --- | --- | --- |
| `review proposal [<change-id>]` | Proposal review | Independent pre-`plan` review (incl. finite-verifiability check) → `.ai/relay/<id>/review-proposal.md` |
| `fix proposal [<change-id>]` | Proposal revise | Revise `openspec/changes/<id>/*` only + append feedback |
| `plan <change-id>` | Orchestrate | Read OpenSpec + `docs/solutions/`, emit 2–5 coarse WPs (`100%` weight + graph) |
| `triage [<change-id>] [target: proposal\|change\|<WP-XX>]` | Exception takeover | Two-phase Orchestrator triage on `design` / non-convergent blocks (`target:` mandatory; Phase 1 read-only `## Triage` with `Triage-ID` + Options A/B; Phase 2 confirmed OpenSpec/board revision, single-use cross-lane budget, no product edits) |
| `do [<change-id>] <WP-XX>` | WP implement / fix | Continuous execution, `<= 15`-line checkpoints, or fix recorded `BLOCKER`s |
| `finish [<change-id>] [scope: <selector>]` | Finish / no-`plan` | Close remaining tasks + cross-WP fixes, or run direct without `board.md` → `.ai/relay/<id>/finish.md`; `scope:` is mandatory (no bare `WP-` shorthand), and focused checkpoint (plus read-only fallback) cards keep `scope: <selector>` verbatim |
| `review [<change-id>] <WP-XX>` | WP review | Independent `M`/`H` review (plus post-repair `H` verification); finite `BLOCKER` criteria & `product\|design\|harness` triage; read-only on code |
| `review change [<change-id>]` | Whole-change review | Independent `finish`/continuous/pre-archive review → `.ai/relay/<id>/review-change.md`; on `PASS`, syncs a required `docs/reviews/<id>/` record, ticks satisfied `tasks.md`, and refreshes `board.md`, then routes `none`, `Wait`, or scoped `finish` (no product edits) |
| `fix change [<change-id>]` | Change fix | Fix confirmed findings, run targeted checks, append feedback (no auto-commit/archive) |

## Command-Chain Flow

```mermaid
flowchart TD
    S1["1. review proposal - Independent proposal review + finite verifiability"]
    F1["fix proposal - Edit OpenSpec only"]
    S2["2. plan - 2-5 milestone WPs + board.md + CURRENT"]
    TRG["triage - 2-phase Orchestrator takeover (target: proposal|change|WP-XX)"]
    S3["3. do WP-XX - Continuous work + self-checks"]
    FIN["finish - Whole-change closeout or no-plan direct run"]
    S4["4. review WP-XX - M or H independent review up to 2 rounds"]
    S5["5. review change - Whole-change or pre-archive review"]
    F2["fix change - Fix confirmed defects"]
    BLK["blocked (product/harness) - Owner (a)/(b)/(c) or env verify"]
    OWNER(["Owner decides archive, commit, and release"])

    S1 -->|"PASS (normal slicing)"| S2
    S1 -->|"PASS (low-complexity direct finish)"| FIN
    S1 -.->|"product FIX REQUIRED"| F1
    S1 -.->|"design / unverifiable (R1 or R2)"| TRG
    F1 -.->|"Re-review"| S1
    F1 -.->|"2 rounds failed (product/harness)"| BLK

    S2 --> S3
    S2 -->|"Only 1 WP or closeout switch"| FIN
    S3 -.->|"User pause / host hard limit: Checkpoint (no review)"| S3
    S3 -->|"Risk S empty gate: next ready WP"| S3
    S3 -->|"Only 1 WP left (primary)"| FIN
    S3 -->|"Unclosed upstream defect: non-self-ref do WP-YY"| S3
    S3 -->|"Done upstream defect: finish"| FIN
    S3 -->|"Unauthorized / unverified blocked upstream: Wait"| BLK
    S3 -->|"M or H gate"| S4
    S3 -->|"All WPs done & gates met"| OWNER
    S4 -.->|"product FIX REQUIRED (back to fixer session)"| S3
    S4 -.->|"design / unverifiable (R1 or R2)"| TRG
    S4 -.->|"2 rounds failed (product/harness)"| BLK
    S4 -->|"PASS: 2+ unfinished WPs, or unstarted M/L or gated last WP"| S3
    S4 -->|"PASS: last ready WP (in_progress or small empty-gate S)"| FIN
    S4 -->|"PASS & all WPs done"| OWNER

    FIN -.->|"User pause / host hard limit: finish.md checkpoint"| FIN
    FIN -->|"Empty gate Risk S self-checks pass"| OWNER
    FIN -->|"M, H, or explicit gate"| S5
    FIN -.->|"2 rounds failed / inherited block"| BLK

    S5 -.->|"product FIX REQUIRED"| F2
    S5 -.->|"design / unverifiable (R1 or R2)"| TRG
    F2 -.->|"Re-review"| S5
    S5 -.->|"2 rounds failed (product/harness)"| BLK
    S5 -->|"PASS (remaining local work or read-only fallback): finish"| FIN
    S5 -->|"PASS (all acceptance closed directly)"| OWNER

    TRG -.->|"Phase 1: Triage-ID Options A/B (Wait)"| TRG
    TRG -->|"Phase 2 confirmed (proposal): re-review"| S1
    TRG -->|"Phase 2 confirmed (WP): 1 fix + re-review"| S3
    TRG -->|"Phase 2 confirmed (change/no-board): 1 fix + re-review"| F2
    TRG -->|"Phase 2 confirmed (finish): 1 fix + re-review"| FIN
```

## Daily Workflow & Practical Playbooks

1. **Coarse Milestone Planning (`plan <change-id>`) vs Direct `finish`**: Read OpenSpec and run one `docs/solutions/` lookup. Target **2–5 milestone WPs** split only along independent delivery, repo, or risk boundaries, keeping tightly coupled single-repo `M`/`H` layers as one `L / 可断点` milestone with `Checkpoint`s. When a change is single-repo, cohesive, `<= L`, and does not need multi-WP slicing, skip `plan` and run `finish <change-id>` directly (no-board runs still keep §1's `H` floor: auth, security, money, data integrity, cross-system contracts, migrations, and release gates MUST be `H`); for cross-repo, multi-phase, mixed-`S`, or `> L` scopes, recommend `plan` upfront. Within `plan`, split these scopes without relabeling them as `L`. Direct `finish` may proceed without a board. `board.md` tracks integer `Weight` totaling `100%` and a `mermaid flowchart LR` topology graph when WP ≥ 3 or dependencies exist (WP table remains sole authority). `Repo & Diff Scope` is a primary boundary, not an exclusive whitelist that blocks same-repo test-fixture adaptation required by that WP's contract change. Map independent verification, formal records, substantive revisions, and external evidence onto existing WPs; tick a composite task only when every part is satisfied, and do not split its weight.
2. **Playbook A — Low-risk Empty Gate (`Risk=S`, no explicit review)**: Regardless of `C1–C5` difficulty, execute `do` (or direct `finish` without `plan`) in one cost-effective session. When self-checks pass, it closes directly (`[x] done` + three-way board refresh, or `tasks.md` ticked) without cross-platform review.
3. **Playbook B — Verified pause only (Checkpoint without review)**: Modern hosts auto-compact. The agent must not self-declare that context or quota is exhausted after partial edits. A ≤15-line `Checkpoint` on `wp-XX.md` or `finish.md` (no review) is written only when you explicitly say `"Save checkpoint"` or the host returns a real hard-limit/termination signal, which the checkpoint must quote. Switch platforms and send `/engrelay do <change-id> WP-XX` or `/engrelay finish <change-id>` (or `$engrelay ...`) to resume cleanly.
4. **Playbook C — Last-WP `finish` vs `do`, Reopen-on-Edit, and Direct `review change PASS` Closeout**: When `>= 2` unfinished WPs remain in `board.md` (even with only 1 currently ready in a serial dependency chain), OR when the single remaining ready WP is still unstarted (`[ ] todo`) and (sized `M`/`L` or `M`/`H`/explicit review gate), `Next Step` recommends `Command: do <change-id> <WP-XX>` (`Alternate: finish <change-id>` for the single remaining WP, or another ready WP/`none` when `2+` remain); when only 1 unfinished ready WP remains and it is already `[~] in_progress` or a small empty-gate `S` (`XS`/`S`) closeout, recommend `Command: finish <change-id>` (`Alternate: do <change-id> <WP-XX>`). If `finish` repairs or changes an already `[x] done` upstream production behavior or agreed acceptance, it immediately reopens **only affected acceptance** before pausing or entering `review change` (`board.md` status/node/deducted weight + superseded prior `PASS` in `Progress Ledger` retaining history + affected `tasks.md` unchecked), requiring `review change` to cover both reopened fixes and remaining tasks. Updating same-repo old test fixtures solely to match a downstream contract does not reopen that WP. When `do` finds a true upstream production defect, an already `[x] done` upstream routes to `finish <change-id>` (not a dead-end `Wait`); only an unauthorized or unverified `[~] blocked` upstream uses `Command: Wait`. On `PASS`, independent `review change` directly ticks fully satisfied `tasks.md` and refreshes `board.md` (without editing product code, forcing `100%`, or ticking `⚠️`/out-of-scope items): emitting `Command: none` when all acceptance is closed, `Command: finish <change-id>` if local work remains outside the reviewed scope, or `Command: Wait` if only external/authorization items remain; `finish` mirroring applies only as fallback when `review change` ran in a read-only sandbox (refusing post-`PASS` input drift). `PASS` is that verdict, not the next command: a required `docs/reviews/<change-id>/` round is synced first, then only satisfied items close. `Command: none` means every acceptance is already closed and nothing remains to execute. `Command: Wait` leaves on-site evidence, external authorization, or an unsafe required archive target unchecked and does not force `100%`. `finish <change-id> scope: <selector>` continues one local remainder, or keeps an unclosed focus verbatim, and does not replace an open `M`/`H` review. The last ready WP does not override this routing. A substantive document revision self-closes only on an empty `S` gate.
5. **Playbook D — One-Step `(a)` in Execution Lanes & Non-Self-Referential `do`**: Review sessions receiving explicit `product` `(a)` for a `product`/ceiling block (never ordinary confirmation, direct-edit requests, or plain `(a)` on `design`/`harness` blocks) never edit product/config/tests/OpenSpec/`docs/reviews/<change-id>/`, but MUST persist an unconsumed `## Recovery / Owner disposition` to `.ai/relay/<change-id>/` (`wp-XX.md`/review report, plus appending a `Progress Ledger` line to an existing `board.md` for WP, `review proposal`, and `review change` — never creating `board.md`, retaining history) and route `Command: do/fix` (or warn if a read-only sandbox blocked persistence); explicit in-session `(b)`/`(c)` dispositions in any review lane likewise persist `## Recovery / Owner disposition` to `.ai/relay/<change-id>/` and append a `Progress Ledger` line to an existing `board.md` (never creating `board.md`, keeping `tasks.md` unchecked, and never marking `(c)` as a technical pass); execution lanes honor that persisted unconsumed `(a)` directly without asking the owner to re-authorize; execution lanes (`do` / `finish` / `fix`) receiving explicit `(a)` in-session record it and execute the bounded repair immediately. When `do` changes a public contract and only same-repo test fixtures go stale, it updates those fixtures in the current WP, lists them with full-test evidence, and does not reopen an `[x] done` upstream WP. When `do` refuses a true upstream production or cross-repo edit, it routes an unclosed in-budget `WP-YY` to `do <id> <WP-YY>`, an already `[x] done` `WP-YY` to `finish <id>`, or `Wait` only if that WP is unauthorized or unverified `[~] blocked` — never self-referential `do <id> <WP-XX>`.
6. **Playbook E — Optional Lesson Capture (`docs/solutions/`)**: v2 keeps its always-loaded core (`RULES.md` + `SKILL.md`) within a `<= 14 KB` byte budget (`<= 300`-char prose lines) and loads low-frequency rules on demand from `docs/engrelay/references/`, intentionally omitting a separate compound lesson-capture command. After solving a reusable pitfall, ask in plain language: `"Record this pitfall and verified fix in docs/solutions/<topic>.md"`. Future `plan` and no-board `finish` runs discover it automatically.
7. **Playbook F — Continuous local progress, focused `scope:`, and `Checkpoint` vs `Wait`**: Calling `do`/`finish` authorizes continuous local implementation plus isolated/targeted tests in the same session — absent an explicit user pause or verifiable host hard-limit signal (which remains exempt even before the first product edit), never stop with a `Checkpoint` after read-only research or scratch notes, or stop after status checks, smoke probes, or partial config edits with a zero-edit verbal "not yet implemented" summary, missing card, or self-referential `Command: do/finish`, and record unrelated external/on-site gaps as `⚠️` (their `tasks.md` stays unchecked) instead of blocking local code. Finish all local code, builds, and isolated tests before running live-server or manual-restart runtime smoke checks (e.g., IIS Express); never use `DONE_WITH_CONCERNS` or an incomplete-progress summary to stop mid-implementation, and keep coding remaining local work (ending with the 5-line `Next Step` card) on same-session follow-up turns. Unrecoverable write-tool, patch-script, read-only/Plan, sandbox, permission, or execution-policy failures (distinct from recovered transient tool errors, which must continue local work) must surface the tool/command and verbatim error summary, list 1–3 numbered unblock options, and emit `Command: Wait`. A `Checkpoint` is only for an explicit user pause or a verifiable host hard-limit signal that the checkpoint records (resume with `do`/`finish`, no review); the agent must not self-declare context or quota exhaustion. A true `NEEDS_CONTEXT` (a business/contract conflict not derivable from local source, DDL, OpenSpec, or tests) or a missing critical prerequisite lists 1–3 numbered actionable options and emits `Command: Wait` — never a self-referential `finish`/`do`. Every `Command: Wait`, in any mode, uses that same numbered-option form immediately before the card, and `Gate` names the single blocker. Use `finish <change-id> scope: <selector>` to work on one sub-range: bare `WP-` shorthand is forbidden, every bare identifier resolves only as `<change-id>` (active anchors first; unknown identifiers fail closed with zero writes and `Command: Wait`), a focused run closes only in-scope acceptance (never forcing `100%`), and the quota checkpoint card (plus any read-only fallback pending-mirror card) keeps `Command: finish <change-id> scope: <selector>` verbatim; normally `review change PASS` closes `<selector>` directly and emits the remainder card (`finish <change-id>`, `Wait` when only external/authorization items remain, `none` when the whole change is closed).
8. **Playbook G — `failure_class: product|design|harness`, finite `BLOCKER` criteria, and two-phase Orchestrator `triage`**: Every `BLOCKER` must state finite, objectively verifiable pass criteria (no round-by-round free-text whack-a-mole). `review proposal` checks finite verifiability upfront: rules relying on unbounded free-text semantics or blacklist regexes are flagged in Round 1 as `[~] blocked` (`failure_class: design`) and routed uniquely to `Command: triage <change-id> target: proposal`. In any review mode (`review`, `review proposal`, `review change`), `design` blocks (Round-1 unclosed/unverifiable contract or Round-2/same-signature `design` break, even mixed with `product` items) take strict routing priority → unique `Command: triage <change-id> target: <WP-XX|proposal|change>`; in-budget closable `product` routes to `do`/`fix`; unauthorized `product` or unverified `harness` stays `Command: Wait`. Run `triage [<change-id>] [target: proposal|change|<WP-XX>]` (`target:` prefix mandatory; bare single identifiers resolve only as `<change-id>`; dual reports, multi-WP ambiguity, unknown bare ids, or stale/superseded `Triage-ID` confirmations fail closed zero-write with `Command: Wait`):
   - **Phase 1 (read-only diagnosis)**: appends `## Triage` to the single existing target report (`review-proposal.md`, `review-change.md`, or `wp-XX.md`) with `Target`, incrementing `Triage-ID`, root cause, **Option A (recommended, exact change list)**, and **Option B (alternate)** — zero edits to OpenSpec, `board.md`, or product code — and ends with numbered confirmation options naming target & latest `Triage-ID` plus `Command: Wait`.
   - **Phase 2 (confirmed contract revision)**: only after unique target + latest unconsumed/unsuperseded `Triage-ID` match (and zero input drift), appends `## Recovery / Owner disposition` (retaining cumulative counts & failure signatures), revises `openspec/changes/<change-id>/*` (updating existing `board.md` at `100%` weight; never creating `board.md` for direct `finish`; never editing product code/tests), and grants **at most 1 controlled fix + 1 independent re-review** combined across all lanes for that same mapped acceptance (`proposal` routes directly to `review proposal <change-id>` consuming the 1 re-review). Once consumed, lane switches or confirmation replays fail closed zero-write; plain `(a)` never substitutes for `design` sign-off or verified `harness` recovery.

## Optional Host Stop-Hook Guardrails (`-StopHookTarget`)

Install with `-StopHookTarget none|codex|agy|grok|all` (default `none`; `full`/`lite` reject non-`none`) to deploy the unified, zero-Python-venv `docs/engrelay/scripts/stop-hook.ps1` guardrail:

| Host | Config path | Notes |
| --- | --- | --- |
| Codex CLI | `.codex/hooks.json` | Safe JSON merge under `hooks.Stop`; confirm TUI hook trust on first run |
| Agy (Antigravity) | `.agents/hooks.json` | Named key `engrelay-stop`; references `../docs/engrelay/scripts/stop-hook.ps1` (Agy runs hooks from `.agents/`) |
| Grok CLI | `.grok/hooks/engrelay-stop.json` | Standalone managed file; confirm `--trust` or `/hooks-trust` on first run |

- `stop-hook.ps1` checks only explicit `$engrelay`/`/engrelay` `do` and `finish` turns, distinguishes cross-scope `finish` handoffs from genuine same-scope loops, requires a structured `Checkpoint` trigger prefix (`Trigger: user_pause` or non-empty `Trigger: host_hard_limit: <signal>`; `:` or `|` separator, rejecting free-text prose/negations/estimates), enforces strict 4-tier checkpoint freshness (verified checkpoint `turn_id`/timestamp > inspectable current-turn `Checkpoint` writes > file `mtime` > fail-open), and blocks at most once per turn. Legitimate exits (including `Command: triage ...`), `triage` turns, non-EngRelay turns, and malformed/unverifiable inputs strictly fail open.
- `Upgrade` and `SetMode` preserve `stopHookTargets` and all user-added hooks; `Uninstall` removes only managed entries; changing targets requires protected `Uninstall`/`Install`.
- Managed `-StopHookTarget` entries pin Windows `powershell` (editing managed entries or `.grok/hooks/engrelay-stop.json` directly causes ownership drift in `manage.ps1` / `doctor.ps1`). On non-Windows hosts, keep `-StopHookTarget none` and configure an unmanaged `pwsh` hook manually (missing interpreters fail open per host spec).
- **Explicit boundaries**: EngRelay never auto-edits `.codex/config.toml`, modifies user/system PowerShell `ExecutionPolicy`, or bundles host-specific `apply_patch.ps1` workarounds.

## Relay ergonomics

- On `PASS`, `review` and `review change` may tick qualifying `tasks.md` (and `review change PASS` refreshes `board.md` without forcing `100%`). Only `review change PASS` may also sync an explicitly required `docs/reviews/<change-id>/` index and round. Review sessions never edit product source, config, tests, or `proposal`/`design`/`specs` (even after `FIX REQUIRED`, `[~] blocked`, or `(a)`, while `review proposal` stays strictly read-only on OpenSpec). Other review modes do not write that archive.
- Every mode ends with a five-line `Next Step` card (`Primary`, `Command` or `Wait`/`none`, `Axes`, `Gate`, `Alternate`) with pinned `<change-id>`. Any `Command: Wait` lists 1–3 numbered actionable options immediately before the card, and `Gate` names the single blocker. Unauthorized `product`/ceiling blocks and unverified `harness` blocks emit `Command: Wait` in that form.
- `.ai/relay/CURRENT` resolves shorthand commands without auto-activating EngRelay (`finish` and change-level commands accept active `openspec/changes/<id>/` or `board.md`); when missing or stale with multiple anchors, the session lists candidates and stops.
- `finish`, change-level `review|fix proposal|change`, and WP `do`/`review` share cumulative acceptance history under §7.3 without resetting the two-round cap, and refused calls write zero bytes (`CURRENT` included).
- `finish` argument parsing is fail-closed: `scope:` is mandatory for a focus, every bare identifier (including `WP-04`, `WP-99`, or a typo) resolves only as `<change-id>` with active anchors first, and an unknown identifier stops with zero writes (`CURRENT` included) and `Command: Wait`.

## Diagnostics & Ownership

- Read-only check: `& ./docs/engrelay/scripts/doctor.ps1 -WorkspaceRoot $PWD.Path` (verifies managed 15-file v2 ownership, `<= 14 KB` / `<= 300`-char core budget, managed hook entries, and three-layer `managed` / `discovered_custom` / `observed_loading=unknown` discovery plus unmanaged Skill copies without executing or printing custom commands; emits neutral non-blocking notices for `SkillTarget=none`, restricted Windows `ExecutionPolicy`, and live host trust/loading)
- On-demand reference docs: `docs/engrelay/references/` (`triage-protocol.md`, `change-review-and-archive.md`, `edge-cases.md`)
- Optional deterministic state helper: `docs/engrelay/scripts/relay-ctl.ps1` (`resolve`, `sync-board`, `checkpoint`, `validate-card`, `check-exit`; zero external dependencies, shares `common.ps1` with `doctor.ps1` and `stop-hook.ps1`)
- Offline Stop Hook diagnostics: pass `-Explain` to `docs/engrelay/scripts/stop-hook.ps1` with a captured stdin JSON payload to inspect decision stage, parsed command, reply exit check, and checkpoint freshness without modifying files (falls back fail-open if `common.ps1` is missing)
- Project-owned config: `docs/engrelay.config.md` (preserved across `Upgrade` and `Uninstall`)
- Runtime state: `.ai/relay/<change-id>/` (`board.md`, `wp-XX.md`, `finish.md`, `review-*.md`; excluded from Git and isolated from legacy `.ai/` state). `.ai/relay/CURRENT` is the one-line active-change pointer read-only inspected by `doctor.ps1`.
