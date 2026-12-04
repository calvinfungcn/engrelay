# EngRelay v2

[简体中文](README.zh-CN.md) · [Rules](RULES.md) · [Skill](skills/engrelay/SKILL.md)

EngRelay v2 is the lean cross-platform relay profile for OpenSpec changes, designed for small-quota multi-platform subscriptions. It replaces heavyweight role chains and per-handoff validation with Risk-driven gates (`S|M|H`), orthogonal Difficulty × Workload × Weight (`C1–C5` × `XS|S|M|L` × `100%`), lightweight checkpoints, and a hard two-round review circuit breaker.

## Install

Run from an extracted trusted package outside the target project:

```powershell
& ./scripts/manage.ps1 -Action Install -ProjectRoot $project
# Optional host skill discovery copy:
& ./scripts/manage.ps1 -Action Install -ProjectRoot $project -WorkflowProfile v2 -SkillTarget cursor
```

New installs default to `WorkflowProfile=v2`, `WorkflowMode=optional`, and `SkillTarget=none`. Existing `full` and `lite` installations retain their recorded profile on `Upgrade` and `SetMode`.

## Command Quick Reference

Use `/engrelay ...` in Antigravity / Cursor / Claude or `$engrelay ...` in Codex CLI. Omit `<change-id>` to reuse `.ai/relay/CURRENT` once locked:

| Command | Mode | Typical Use |
| --- | --- | --- |
| `review proposal [<change-id>]` | Proposal review | Independent pre-`plan` review → `.ai/relay/<id>/review-proposal.md` |
| `fix proposal [<change-id>]` | Proposal revise | Revise `openspec/changes/<id>/*` only + append feedback |
| `plan <change-id>` | Orchestrate | Read OpenSpec + `docs/solutions/`, emit 2–5 coarse WPs (`100%` weight + graph) |
| `do [<change-id>] <WP-XX>` | Implement / Fix | Continuous execution, `<= 15`-line checkpoints, or fix recorded `BLOCKER`s |
| `review [<change-id>] <WP-XX>` | WP review | Independent `M`/`H` review (plus post-repair `H` verification); read-only on code |
| `review change [<change-id>]` | Whole-change review | Independent pre-archive / end-to-end review → `.ai/relay/<id>/review-change.md` |
| `fix change [<change-id>]` | Change fix | Fix confirmed findings, run targeted checks, append feedback (no auto-commit/archive) |

## Command-Chain Flow

```mermaid
flowchart TD
    S1["1. review proposal - Independent proposal review"]
    F1["fix proposal - Edit OpenSpec only"]
    S2["2. plan - 2-5 milestone WPs + board.md + CURRENT"]
    S3["3. do WP-XX - Continuous work + self-checks"]
    S4["4. review WP-XX - M or H independent review up to 2 rounds"]
    S5["5. review change - Optional or whole-change review"]
    F2["fix change - Fix confirmed defects"]
    BLK["blocked - Owner choice (a), (b), or (c)"]
    OWNER(["Owner decides archive, commit, and release"])

    S1 -->|"PASS"| S2
    S1 -.->|"FIX REQUIRED"| F1
    F1 -.->|"Re-review"| S1
    S1 -.->|"2 rounds failed"| BLK

    S2 --> S3
    S3 -.->|"Low quota: Checkpoint and switch platform (no review)"| S3
    S3 -->|"Risk S empty gate: next ready WP"| S3
    S3 -->|"M or H gate"| S4
    S3 -->|"Continuous work, pending M/H gates"| S5
    S3 -->|"Optional pre-archive check"| S5
    S3 -->|"All WPs done & gates met"| OWNER
    S4 -.->|"FIX REQUIRED (back to fixer session)"| S3
    S4 -.->|"2 rounds failed"| BLK
    S4 -->|"PASS: next ready WP"| S3
    S4 -->|"Optional pre-archive check"| S5
    S4 -->|"PASS & all WPs done"| OWNER

    S5 -.->|"FIX REQUIRED"| F2
    F2 -.->|"Re-review"| S5
    S5 -.->|"2 rounds failed"| BLK
    S5 -->|"PASS (open gates): mirror via WP do (7.3)"| S3
    S5 -->|"PASS (pre-archive check)"| OWNER
```

## Daily Workflow & Practical Playbooks

1. **Coarse Milestone Planning (`plan <change-id>`)**: Read OpenSpec and run one `docs/solutions/` lookup. Target **2–5 milestone WPs** split only along independent delivery, repo, or risk boundaries. Keep tightly coupled single-repo `M`/`H` layers as one `L / 可断点` milestone using `Checkpoint` rather than serial local-`H` fragments; mandatory splits (`> L`) still apply to cross-repo, multi-phase, mixed-`S`, or unreviewable mega-scopes. `board.md` tracks integer `Weight` totaling `100%` (top `Progress` counts `[x] done` only) and a compact `mermaid flowchart LR` graph when WP ≥ 3 or dependencies exist (WP table remains sole authority).
2. **Playbook A — Low-risk Empty Gate (`Risk=S`, no explicit review)**: Regardless of `C1–C5` difficulty, execute `do` in one cost-effective session. When self-checks pass, it marks `[x] done` directly (refreshing table status, graph node, and progress %) without cross-platform review.
3. **Playbook B — Mid-WP Quota Pause (Checkpoint without review)**: When quota runs low mid-`WP-02`, simply tell the agent `"Low on quota, save WP-02 checkpoint"`. It appends a ≤15-line `Checkpoint` to `wp-02.md` without triggering review. Switch platforms and send `/engrelay do <change-id> WP-02` (or `$engrelay ...`) to resume cleanly.
4. **Playbook C — Coarse Milestone vs Continuous `review change`**: Prefer one `L / 可断点` milestone with `Checkpoint` relays over 5+ serial `H` layers. If you complete cohesive single-repo implementation continuously without per-WP reviews, run `review change <change-id>` in an independent session; the next WP session mirrors its `PASS` into `board.md` per §7.3 and closes acceptance without another review.
5. **Playbook D — Optional Lesson Capture (`docs/solutions/`)**: v2 intentionally omits a separate compound Skill command to preserve the 150-line budget. After solving a reusable pitfall, ask in plain language: `"Record this pitfall and verified fix in docs/solutions/<topic>.md"`. Future `plan` runs discover it automatically.

## Relay ergonomics

- A review session writes only `.ai/relay/<change-id>/`, allowed `.ai/relay/CURRENT` metadata, and qualifying `tasks.md`; it never edits product source, config, or tests (even after `FIX REQUIRED` or `(a)`).
- Every mode ends with a five-line `Next Step` card (`Primary`, `Command` or `Wait`/`none`, `Axes`, `Gate`, `Alternate`) with pinned `<change-id>`. Unauthorized `product`/ceiling blocks and unverified `harness` blocks emit `Command: Wait`.
- `.ai/relay/CURRENT` resolves shorthand commands without auto-activating EngRelay; when missing or stale with multiple anchors, the session lists candidates and stops.
- Change-level `review|fix proposal|change` share cumulative acceptance history with WP `do`/`review` under §7.3 without resetting the two-round cap, and refused fixes write zero bytes (`CURRENT` included).

## Diagnostics & Ownership

- Read-only check: `& ./docs/engrelay/scripts/doctor.ps1 -WorkspaceRoot $PWD.Path`
- Project-owned config: `docs/engrelay.config.md` (preserved across `Upgrade` and `Uninstall`)
- Runtime state: `.ai/relay/<change-id>/` (excluded from Git; isolated from legacy `.ai/` state). `.ai/relay/CURRENT` is the one-line active-change pointer read-only inspected by `doctor.ps1`.
