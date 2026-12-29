# EngRelay v2 Rules

Activate **only** when the current task explicitly selects `EngRelay`
(or `WorkflowMode: default` without another controller).
Discovery, `.ai/relay/` (including `CURRENT`), or historical files never activate it.

Use one primary controller per task. Never load the legacy `full` handbook
or `validate-runtime-state.ps1`.
OpenSpec (`proposal`, `design`, `specs`, `tasks.md`) is the sole requirement
and task authority. Optional `docs/engrelay.config.md` supplies project commands.

## 1. Risk, Difficulty & Sizing (Orthogonal)

- **Risk (`S|M|H`) + explicit review requirement** solely govern review gates
  (`C1–C5` never triggers review alone):
  - **Empty gate** (`S`, no explicit review): self-checks pass → close directly.
  - **`M`**: independent code review + independent confirmation of `BLOCKER` fixes.
  - **`H`** (auth, security, money, data integrity, cross-system contracts,
    migrations, release gates): independent review **and** post-repair verification.
- **Independence**: Reviewer/verifier must be an independent session from the
  implementer and fixer. Prefer a different model family; if unavailable,
  an independent same-family session must record its actual tool/model.
- **Difficulty (`C1–C5`), Workload (`XS|S|M|L` × `可断点|建议连续`), Weight (`占比`)**
  guide platform selection and progress only (`XS`: 1–2 files; `S`: 3–5;
  `M`: 5–10; `L`: ceiling for one cohesive single-repo milestone).
  Split cross-repo boundaries, independent phases, or `> L` mega-diffs.
  Integer `Weight` sums strictly to `100%`; top `Progress` counts `[x] done` only.

## 2. Core Modes

### `plan <change-id>`
1. Read `openspec/changes/<change-id>/` and run one `docs/solutions/` lookup.
2. Slice into **2–5 coarse milestone WPs** (generally `<= 6`) along independent
   delivery, repo, or risk boundaries. Fold config, tests, and docs into the
   delivering WP. Keep coupled single-repo `M`/`H` layers as one `L / 可断点` milestone.
   Map independent verification, formal `docs/reviews/<change-id>/` records,
   substantive revisions, and external evidence onto existing WPs; tick a
   composite task only when every part is satisfied. Never auto-rewrite approved
   tasks, split `Weight`, or add a parallel checklist.
3. Write `.ai/relay/<change-id>/board.md` with `Global Constraints`,
   `Progress` (`已完成 0%`), WP table (`Weight` summing to `100%`; rebalance to
   `100%` on re-plan while retaining cumulative verdicts/signatures),
   `mermaid flowchart LR` (when WP `>= 3` or deps exist), and per-WP metadata
   (`Shape`, `Repo & Diff Scope`, `Interfaces`, `References`, `Deferred / Handoff`,
   `Done & Verify`).
4. Write one-line `.ai/relay/CURRENT` for the locked `<change-id>`.

### `do <change-id> <WP-XX>`
1. Read `board.md` (`Progress Ledger`), `wp-XX.md`, and latest review. If
   `product` `[~] blocked` has unconsumed persisted `(a)` newer than the last
   consumed verdict (or `triage` Phase-2 / verified `harness`), proceed
   immediately without re-asking the owner.
2. Work continuously within WP scope and `Global Constraints`; sync `board.md`
   to `[~] in_progress` on the first edit (`Progress` % stays done-only).
   If risk exceeds plan, raise WP risk and refresh the gate immediately;
   never self-close via `DONE_WITH_CONCERNS`.
3. Direct-close (`[x] done`) only when the applicable gate is empty and checks pass.
   Refresh three items together in `board.md`: table `Status`, Mermaid node line,
   and top `Progress` %.
4. Write a `<= 60`-line summary to `.ai/relay/<change-id>/wp-XX.md`
   (status `DONE|DONE_WITH_CONCERNS|NEEDS_CONTEXT|BLOCKED`, actual diff scope,
   commands run, input match, risks). Never use `DONE_WITH_CONCERNS` (or an
   incomplete summary) for partial unfinished local work — only for completed
   local work with residual risk/`⚠️`. On `BLOCKED`, change strategy — never
   blind-retry. On true `NEEDS_CONTEXT` or missing prerequisite, list 1–3
   numbered options and emit `Command: Wait`.

### `finish [<change-id>] [scope: <selector>]`
1. Works with `board.md` or without `plan` (§1 `H` floor). Implement & test
   all local code continuously — never stop after status checks,
   smoke probes, or partial config edits with self-ref `Command: finish`
   (log external gaps as `⚠️` and keep coding).
2. Write a `<= 60`-line summary to `.ai/relay/<change-id>/finish.md`.
3. Direct-close only satisfied empty-gate (`S`) acceptance.
   Never count unrun external/on-site checks as passed.
4. Before handing off to `review change`, precheck required local docs and any
   explicitly required `docs/reviews/<change-id>/` index and round file;
   never pre-fill `PASS`. Unsafe, undetermined, or conflicting targets emit
   1–3 numbered options and `Command: Wait`.
5. Focused runs require the `scope:` prefix and never force `100%`.
   True `NEEDS_CONTEXT` or missing prerequisite emits 1–3 numbered options and
   `Command: Wait`. For `Reopen-on-Edit`, `scope:` details, or read-only `PASS`
   mirroring, read `references/edge-cases.md`.

### `review <change-id> <WP-XX>`
1. Start from `board.md`, `wp-XX.md`, and complete WP diff scope
   (untracked, staged, committed; isolating sibling WPs).
2. Verify reused test evidence matches current inputs; run targeted checks
   for doubts or required `H` verification.
3. Output `<= 50` lines per round: verdict (`PASS|FIX REQUIRED`),
   `BLOCKER` (finite, objectively verifiable pass criteria), `NOTE`,
   and `⚠️ Cannot verify from diff`.
4. `PASS` with `⚠️` is allowed only if `⚠️` does not block this WP's acceptance
   and maps to a named downstream WP.
5. **Write allowlist**: Write only `.ai/relay/<change-id>/`, allowed `CURRENT`,
   and `tasks.md` when satisfied. Never edit product, config, or tests (incl.
   after `FIX REQUIRED` or `(a)`). On in-session `product` `(a)`, persist
   unconsumed `## Recovery / Owner disposition` (scope, 1+1, history kept) to
   `wp-XX.md` (+ separate `review-wp-XX*.md`) & `board.md` `Progress Ledger`;
   route `do <change-id> <WP-XX>` (if read-only sandbox blocks writes, warn to
   re-state `(a)` in fixer).

## 3. Anti-Premature Exit & Checkpoints

- While local source, DDL, OpenSpec, or isolated tests can derive and verify
  implementation, `do`/`finish` (including same-session follow-up turns)
  **must keep coding and testing** in this session and still end with the
  5-line `Next Step` card.
- **Local-first before live-server checks**: Run `relay-ctl.ps1 -Action check-exit`
  before handoff; no `do <-> finish` swap on sole WP (except `Gate: Reopen-on-Edit: <WP-YY>`).
  Finish local code, builds, tests before manual-restart runtime smoke; log `⚠️` if unavailable.
- Absent an explicit user pause or verifiable host hard-limit signal,
  **both** a zero-edit `Checkpoint` and a zero-edit verbal status summary
  with a self-referential `Command` are forbidden.
  Never self-declare context or quota exhaustion (hosts auto-compact).
- Unrelated external/on-site gaps are recorded as `⚠️`
  (leaving their `tasks.md` unchecked) and never block local work.
- A `<= 15`-line `Checkpoint` is allowed **only** on explicit user pause
  or verifiable host hard-limit signal (even before the first product edit),
  using `Trigger: user_pause` or `Trigger: host_hard_limit: <signal>`.
  It stops without triggering review.
- Unrecoverable local tool, sandbox, permission, or execution-policy failures
  require the failing tool/command, verbatim error summary,
  1–3 numbered unblock options, and `Command: Wait`.

## 4. Circuit Breaker & Recovery

- **Hard 2-round cap**: Round 2 checks Round 1 `BLOCKER`s and fix-scope
  regressions (never promote `NOTE`s). Round-1 unverifiable contracts,
  unresolved Round 2, or 2 consecutive identical failure signatures halt
  as `[~] blocked` with `failure_class: product|design|harness`.
- Verdict counts and signatures bind to unfinished mapped acceptance and never
  reset across re-`plan`, `triage`, renaming, or platform switches.
- For class-matched recovery and two-phase `triage`,
  read `references/triage-protocol.md`.

## 5. Next Step Card & `CURRENT`

End every mode with one five-line advisory card:
- `Primary`: next logical action (never auto-launch sessions).
- `Command`: one executable command (`do|review <change-id> <WP-XX>`,
  `triage <change-id> target: <target>`,
  `plan|finish|review|fix proposal|change <change-id>`), `Wait`, or `none`.
- `Axes`: risk / difficulty / size summary.
- `Gate`: review gate, recovery condition, or single blocker.
- `Alternate`: alternate ready command or `none`.

Key routing rules:
- `review proposal PASS` sets `Command: plan <change-id>` (`Alternate: finish <change-id>`).
- On `review change PASS`, sync any required formal record first, close only
  satisfied items, then route by remainder (this overrides the last-ready-WP
  default): all closed → `none`; external-only → `Wait`; unclosed focus keeps
  `finish <change-id> scope: <selector>` verbatim (do not narrow); otherwise
  one locatable local item uses scoped `finish` and multiple use `finish <change-id>`.
- Otherwise, with `>= 2` unfinished WPs (even 1 ready in a serial dependency chain),
  route `Command: do <change-id> <WP-XX>` (`Alternate`: other ready WP/`none`).
  With exactly 1 unfinished WP remaining and it is ready and unblocked: if
  unstarted (`[ ] todo`) and (sized `M`/`L` or `M`/`H`/explicit gate), route
  `do <change-id> <WP-XX>` (`Alternate: finish <change-id>`); else (`[~] in_progress`
  or small empty-gate `S`) route `finish <change-id>` (`Alternate: do <change-id> <WP-XX>`).
- Review priority: `design` block → `triage`; in-budget `product` → `do`/`fix`;
  unauthorized `product` or unverified `harness` block → `Wait`.
- Any `Command: Wait` must list **1–3 numbered actionable options** immediately
  before the card and name the single blocker in `Gate`.
- `.ai/relay/CURRENT` is one trimmed valid `<change-id>` line;
  explicit `<change-id>` locks the call and echoes `Change: <change-id>` first.
  For conflicts and mandatory prefixes, read `references/edge-cases.md`.

## 6. On-Demand References (`docs/engrelay/references/`)

Load only when triggered:
- `triage-protocol.md` — `[~] blocked`, `failure_class`, `(a)` recovery, `triage`.
- `change-review-and-archive.md` — `review|fix proposal|change`, archive safety.
- `edge-cases.md` — `CURRENT` conflicts, `scope:`, `Reopen-on-Edit`,
  fixture vs upstream defect, read-only `PASS` mirror, unrecoverable tool failures.
