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
| `do [<change-id>] <WP-XX>` | WP implement / fix | Continuous execution, `<= 15`-line checkpoints, or fix recorded `BLOCKER`s |
| `finish [<change-id>]` | Finish / no-`plan` | Close remaining tasks + cross-WP fixes, or run direct without `board.md` → `.ai/relay/<id>/finish.md` |
| `review [<change-id>] <WP-XX>` | WP review | Independent `M`/`H` review (plus post-repair `H` verification); read-only on code |
| `review change [<change-id>]` | Whole-change review | Independent `finish`/continuous/pre-archive review → `.ai/relay/<id>/review-change.md` |
| `fix change [<change-id>]` | Change fix | Fix confirmed findings, run targeted checks, append feedback (no auto-commit/archive) |

## Command-Chain Flow

```mermaid
flowchart TD
    S1["1. review proposal - Independent proposal review"]
    F1["fix proposal - Edit OpenSpec only"]
    S2["2. plan - 2-5 milestone WPs + board.md + CURRENT"]
    S3["3. do WP-XX - Continuous work + self-checks"]
    FIN["finish - Whole-change closeout or no-plan direct run"]
    S4["4. review WP-XX - M or H independent review up to 2 rounds"]
    S5["5. review change - Whole-change or pre-archive review"]
    F2["fix change - Fix confirmed defects"]
    BLK["blocked - Owner choice (a), (b), or (c)"]
    OWNER(["Owner decides archive, commit, and release"])

    S1 -->|"PASS (normal slicing)"| S2
    S1 -->|"PASS (low-complexity direct finish)"| FIN
    S1 -.->|"FIX REQUIRED"| F1
    F1 -.->|"Re-review"| S1
    F1 -.->|"2 rounds failed"| BLK

    S2 --> S3
    S2 -->|"Only 1 WP or closeout switch"| FIN
    S3 -.->|"Low quota: Checkpoint and switch platform (no review)"| S3
    S3 -->|"Risk S empty gate: next ready WP"| S3
    S3 -->|"Only 1 WP left (primary)"| FIN
    S3 -->|"Upstream defect: non-self-ref do WP-YY"| S3
    S3 -->|"M or H gate"| S4
    S3 -->|"All WPs done & gates met"| OWNER
    S4 -.->|"FIX REQUIRED (back to fixer session)"| S3
    S4 -.->|"2 rounds failed"| BLK
    S4 -->|"PASS: 2+ unfinished WPs"| S3
    S4 -->|"PASS: only 1 ready WP left (primary)"| FIN
    S4 -->|"PASS & all WPs done"| OWNER

    FIN -.->|"Low quota: finish.md checkpoint resume"| FIN
    FIN -->|"Empty gate Risk S self-checks pass"| OWNER
    FIN -->|"M, H, or explicit gate"| S5
    FIN -.->|"2 rounds failed / inherited block"| BLK

    S5 -.->|"FIX REQUIRED"| F2
    F2 -.->|"Re-review"| S5
    S5 -.->|"2 rounds failed"| BLK
    S5 -->|"PASS (open board or tasks): mirror via finish or WP (7.3)"| FIN
    S5 -->|"PASS (all acceptance closed)"| OWNER
```

## Daily Workflow & Practical Playbooks

1. **Coarse Milestone Planning (`plan <change-id>`) vs Direct `finish`**: Read OpenSpec and run one `docs/solutions/` lookup. Target **2–5 milestone WPs** split only along independent delivery, repo, or risk boundaries, keeping tightly coupled single-repo `M`/`H` layers as one `L / 可断点` milestone with `Checkpoint`s. When a change is single-repo, cohesive, `<= L`, and does not need multi-WP slicing, skip `plan` and run `finish <change-id>` directly (no-board runs still keep §1's `H` floor: auth, security, money, data integrity, cross-system contracts, migrations, and release gates MUST be `H`); **cross-repo, multi-phase, mixed-`S`, or `> L` scopes MUST still use `plan`** (no relabeling as `L`). `board.md` tracks integer `Weight` totaling `100%` and a `mermaid flowchart LR` topology graph when WP ≥ 3 or dependencies exist (WP table remains sole authority).
2. **Playbook A — Low-risk Empty Gate (`Risk=S`, no explicit review)**: Regardless of `C1–C5` difficulty, execute `do` (or direct `finish` without `plan`) in one cost-effective session. When self-checks pass, it closes directly (`[x] done` + three-way board refresh, or `tasks.md` ticked) without cross-platform review.
3. **Playbook B — Mid-Execution Quota Pause (Checkpoint without review)**: When quota runs low, tell the agent `"Low on quota, save checkpoint"`. It appends a ≤15-line `Checkpoint` to `wp-XX.md` or `finish.md` without triggering review. Switch platforms and send `/engrelay do <change-id> WP-XX` or `/engrelay finish <change-id>` (or `$engrelay ...`) to resume cleanly.
4. **Playbook C — Last-WP `finish`, Reopen-on-Edit, and Verified `PASS` Mirroring**: When only 1 ready WP remains, `Next Step` recommends `Command: finish <change-id>` as primary (`do <change-id> <WP-XX>` as `Alternate`). If `finish` repairs an upstream integration defect affecting already `[x] done` WPs, it immediately reopens **only affected acceptance** before pausing or entering `review change` (`board.md` status/node/deducted weight + superseded prior `PASS` in `Progress Ledger` retaining history + affected `tasks.md` unchecked), requiring `review change` to cover both reopened fixes and remaining tasks. Once independent `review change PASS` matches current inputs, `finish <change-id>` mirrors only the covered items: when all items are covered, it closes at `100%` without re-review; on a partial `PASS`, it closes only the covered subset (never forcing `100%`) and continues implementing any remaining unimplemented tasks while re-evaluating affected evidence/reopen and review gates (post-`PASS` drift refuses mirroring).
5. **Playbook D — One-Step `(a)` in Execution Lanes & Non-Self-Referential `do`**: Review sessions receiving `(a)` record it retaining history and stay read-only; execution lanes (`do` / `finish` / `fix`) receiving explicit `(a)` in-session record it and execute the bounded repair immediately. When `do` refuses out-of-scope upstream `WP-YY` edits, it routes to `do <id> <WP-YY>`, `finish <id>`, or `Wait` — never self-referential `do <id> <WP-XX>`.
6. **Playbook E — Optional Lesson Capture (`docs/solutions/`)**: v2 intentionally omits a separate compound Skill command to preserve the 150-line budget. After solving a reusable pitfall, ask in plain language: `"Record this pitfall and verified fix in docs/solutions/<topic>.md"`. Future `plan` and no-board `finish` runs discover it automatically.

## Relay ergonomics

- A review session writes only `.ai/relay/<change-id>/`, allowed `.ai/relay/CURRENT` metadata, and qualifying `tasks.md`; it never edits product source, config, or tests (even after `FIX REQUIRED` or `(a)`).
- Every mode ends with a five-line `Next Step` card (`Primary`, `Command` or `Wait`/`none`, `Axes`, `Gate`, `Alternate`) with pinned `<change-id>`. Unauthorized `product`/ceiling blocks and unverified `harness` blocks emit `Command: Wait`.
- `.ai/relay/CURRENT` resolves shorthand commands without auto-activating EngRelay (`finish` and change-level commands accept active `openspec/changes/<id>/` or `board.md`); when missing or stale with multiple anchors, the session lists candidates and stops.
- `finish`, change-level `review|fix proposal|change`, and WP `do`/`review` share cumulative acceptance history under §7.3 without resetting the two-round cap, and refused calls write zero bytes (`CURRENT` included).

## Diagnostics & Ownership

- Read-only check: `& ./docs/engrelay/scripts/doctor.ps1 -WorkspaceRoot $PWD.Path`
- Project-owned config: `docs/engrelay.config.md` (preserved across `Upgrade` and `Uninstall`)
- Runtime state: `.ai/relay/<change-id>/` (`board.md`, `wp-XX.md`, `finish.md`, `review-*.md`; excluded from Git and isolated from legacy `.ai/` state). `.ai/relay/CURRENT` is the one-line active-change pointer read-only inspected by `doctor.ps1`.
