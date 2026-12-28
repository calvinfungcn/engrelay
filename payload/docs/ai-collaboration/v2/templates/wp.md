# WP-XX: <Title>

## Execution Summary (<= 60 lines)

- **Exit status**: `DONE | DONE_WITH_CONCERNS | NEEDS_CONTEXT | BLOCKED` (`DONE_WITH_CONCERNS` is for completed local work with residual risk/`⚠️` only — never partial unfinished local work)
- **Producer**: `<platform / model family & session>`
- **Risk check**: `<unchanged: S|M|H | escalated to M|H (reason)>`
- **Repo & Diff Scope**: `<repo(s), commit base..head or staged/unstaged/untracked WP files>`
- **Changes**: `<concise file/behavior summary>`
- **Checks & Input Match**: `<exact command, result, and confirmation that inputs match current scope>`
- **Known limits / Concerns**: `<none or concrete item>`

## Checkpoint (optional, <= 15 lines; explicit user pause or a recorded host hard-limit signal only)

- **At**: `<YYYY-MM-DD, platform/model>`
- **Trigger**: `user_pause[: <note>]` | `host_hard_limit: <verbatim signal or error summary>` (never a subjective context/quota guess)
- **Done**: `<verified sub-steps>`
- **Remaining**: `<exact remaining work>`
- **Traps / Next**: `<environment notes + exact starting point for resumed do>`

## Review / Verification (<= 50 lines per round; max 2 rounds)

Fixes return to the implement/fix session with `do <change-id> <WP-XX>` (or Orchestrator `triage <change-id> target: <WP-XX>` on `design` block). This review lane never edits product source, config, or tests; on in-session `product` `(a)`, it appends an unconsumed `## Recovery / Owner disposition` here (and in `board.md` `Progress Ledger`, retaining history) and routes `do <change-id> <WP-XX>` so the fixer resumes directly without re-asking.

### Round 1
- **Reviewer**: `<tool/model (independent of producer/fixer; heterogeneous preferred)>`
- **Verdict**: `PASS | FIX REQUIRED | BLOCKED`
- **BLOCKER**: `<none or P0/P1 real defect with file:line, impact & finite objectively verifiable pass criteria; Round-1 unclosed/unverifiable contract -> [~] blocked failure_class: design -> Command: triage <change-id> target: <WP-XX>>`
- **NOTE**: `<non-blocking suggestion>`
- **Cannot verify from diff (`⚠️`)**: `<none or item + named downstream WP in board.md>`

### Round 2 (if Round 1 had BLOCKERs)
- **Reviewer**: `<independent tool/model>`
- **Verdict**: `PASS | BLOCKED` (checks Round 1 BLOCKERs + fix-scope real regressions; no NOTE escalation)
- **Outcome / Failure class**: `<if unresolved or 2x same signature -> [~] blocked; failure_class: product|design|harness; design -> 2–4 line root-cause triage + unique Command: triage <change-id> target: <WP-XX>; product/harness -> 3 owner options + Command: Wait>`
- **Triage / Recovery / Owner disposition**: `<Triage-ID (e.g. WP-01-T1) & Target + Option A/B (Phase 1 read-only) | confirmed Triage-ID single-use cross-lane budget (1 fix + 1 re-review; Phase 2, history retained) | product (a)/(b)/(c) | verified harness env | owner-limited acceptance (never marked as technical pass); plain (a) never substitutes for design/harness>`

## Next Step (advisory; always these five lines, even when Alternate is none; not executed here)

- **Primary**: `<one lane: fixer do | Orchestrator triage | independent review | wait for (a)/(b)/(c) | verify harness recovery | close-out>`
- **Command**: `<do or review <change-id> <WP-XX> | triage <change-id> target: <WP-XX> | Wait: no executable fix or same-input rerun; list 1–3 numbered options immediately before this card | none when nothing is ready>`
- **Axes**: `Risk <S|M|H>; Difficulty <C1–C5>; Size/Rhythm <XS|S|M|L / 可断点|建议连续>`
- **Gate**: `<none | independent review | independent review + post-repair verification | the single blocker when Command is Wait | recovery still unverified: <check>>`
- **Alternate**: `<conditional do <change-id> <WP-YY> | none>`

`PASS` is the review verdict. After a required `docs/reviews/<change-id>/` round is synced, `Command: none` means every acceptance is closed; `Command: Wait` means only external evidence, authorization, or an unsafe required archive target remains (those tasks stay unchecked); `finish <change-id> scope: <selector>` continues one local remainder or an unclosed focus and does not replace an open `M`/`H` review.
