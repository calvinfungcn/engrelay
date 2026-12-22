# Change review — harden-v2-anti-early-stop-and-host-hooks

## Round 1

Verdict: FIX REQUIRED
Reviewer: Codex (GPT-6), independent from Gemini/Antigravity implementation. No board, previous change review or inherited implementation block. Proposal rounds separate.
Inputs: 54653d7 plus staged OpenSpec, working tree manager, doctor, snapshot and tests, v2 rules/Skill, four READMEs, untracked stop-hook.ps1 and finish.md. SHA256 prefixes (manager, hook, doctor, test-v2) 5D3B1DADF714, 900E0B94D635, D8CDCE25777A, F320C73A22DC.
All signatures below are product findings, cumulative count 1 each. Task 5.1 requires independent post-repair verification.

- BLOCKER C1 single-target-state (3.1/4.1). scripts/manage.ps1:751–755,1137–1140,1407. On Windows PS 5.1, Get-StateValue enumerates a one-element stopHookTargets array into String. Get-InstalledLayout rejects a valid [codex] as Invalid v2 stopHookTargets metadata. Preserve array type and exercise subsequent CheckVersion, SetMode, Upgrade and Uninstall for each single target.
- BLOCKER C2 legacy-v2-layout (3.1/4.1). scripts/manage.ps1:510,772–787,1066,1222. The 2.5.0 v2 base plan lacks scripts/stop-hook.ps1. Read-State compares it to the expanded plan before migration, so the count check rejects genuine prior installs even with no hooks. Validate the exact prior layout and fingerprint, then preflight the addition. Cover old-to-new upgrade and reject tampered layouts.
- BLOCKER C3 lossy-merge (3.1/4.1). scripts/manage.ps1:336–338. Format-HookJsonBytes silently replaced a nested user object in a 19-level fixture with the string System.Collections.Specialized.OrderedDictionary on PS 5.1. Preserve all unrelated JSON or reject unsupported inputs before any write. Cover merge, upgrade and uninstall.
- BLOCKER C4 explicit-turn (2.1/2.2). stop-hook.ps1:269–279. A Codex prompt asking “Please explain the syntax of /engrelay do demo WP-01” with an ordinary answer returned block. Restrict activation to actual invocations, preserving supported trailing instructions. Test quoted examples and explanatory questions.
- BLOCKER C5 handoff-crlf (2.1/2.2). stop-hook.ps1:751. A five-line Command: Wait card passes with LF but returns block with CRLF because the capture excludes CR before the multiline end anchor. Normalize line endings and test all legal exits and cross-scope handoffs.
- BLOCKER C6 transcript-fail-open (2.1/2.2). stop-hook.ps1:873–906. With user_prompt and last_assistant_message present, a supplied nonexistent transcript_path still returned block on Codex. Distinguish invalid supplied transcripts from supported inline-only input. Test missing and corrupt supplied files on Codex and Grok.
- BLOCKER C7 checkpoint-trigger (1.1/2.1/2.2). stop-hook.ps1:641–657. Test-ValidCheckpointTrigger accepted both “Trigger: ordinary research” and “No user pause or hard limit”. Require affirmative pause or verifiable hard-stop evidence. Test both negatives with matching turn identity and retain genuine pauses.
- BLOCKER C8 interpreter-drift (3.1/3.2/4.2). v2 README.md:107 and Chinese counterpart direct users to replace powershell with pwsh. manage.ps1:251,268,285,327–334 pins the command or whole file and doctor checks it. Following this advice causes drift. Provide a supported interpreter selection or document the actual limitation without directing edits that break ownership.
- NOTE scripts/manage.ps1:314–324 flags an unrelated tools/my-stop-hook.ps1 as a conflict. Match the actual managed script path.

Checks: OpenSpec strict validation and git diff HEAD --check passed. Combined core 132/150 lines. Windows PowerShell 5.1.26100.10248 read-only hook subprocess and isolated function probes reproduced C1, C3–C7. C2 and C8 traced statically. A genuine self-loop blocked as expected.
⚠️ Cannot verify live host trust/loading or non-Windows runtime. Producer staging was deleted. Full staging and dual-runtime suites were not independently rerun. Rebuild disposable staging and rerun after fixes. No acceptance closed.

Primary: Independent repair session
Command: fix change harden-v2-anti-early-stop-and-host-hooks
Axes: H / C4 / L / 可断点
Gate: Repair C1–C8 and submit matching evidence for independent H verification
Alternate: none


## Revision Feedback (Round 1)

- **Reviewer findings repaired (cumulative counts retained at 1 each; zero `tasks.md` items ticked; root `snapshot.json` and `.agents/skills/engrelay/SKILL.md` untouched)**:
  - **C1 (`single-target-state`, 3.1/4.1) — Fixed**: `scripts/manage.ps1` `Get-InstalledLayout` now reads `$State.PSObject.Properties['stopHookTargets']` directly (instead of `Get-StateValue`, which unrolls 1-element arrays to scalar `[string]` on PS 5.1) and adds `Get-StateStopHookTargets` used in `Get-UpgradePlan`, `Status`, and initialization. Tampered scalar `"stopHookTargets": "codex"` still fails closed with `Invalid v2 stopHookTargets metadata`. Covered for all three single targets (`codex`, `agy`, `grok`) across `Install` → `Status` → `CheckVersion` → `doctor.ps1` → `SetMode` → `Upgrade` → `Uninstall`.
  - **C2 (`legacy-v2-layout`, 3.1/4.1) — Fixed**: `scripts/manage.ps1` adds `-LegacyV2NoStopHook` to `Get-BasePlan` / `Get-Plan` and extracts `Test-V2PlanMatch` in `Get-InstalledLayout`. Genuine prior-2.5.0 v2 installs (no `scripts/stop-hook.ps1`, empty `stopHookTargets`, exact matching `deploymentSet` and `deploymentFingerprint`) validate as `Kind='prior-v2'` and upgrade cleanly to add `docs/engrelay/scripts/stop-hook.ps1` (tested for both `SkillTarget=none` and `SkillTarget=cursor`). Tampered prior-v2 layouts / wrong fingerprints fail closed zero-write.
  - **C3 (`lossy-merge`, 3.1/4.1) — Fixed**: Replaced `ConvertTo-Json -Depth 16` in `Format-HookJsonBytes` with lossless recursive `ConvertTo-PrettyJson` (plus explicit `ConvertTo-JsonString` escaper and `$MaxDepth = 96` fail-closed guard across `ConvertTo-MutableJson`, `ConvertTo-CanonicalJson`, and `ConvertTo-PrettyJson`, checking `IList`/`Array` before `IDictionary`/`PSCustomObject`). Tested with a 19-level nested user JSON object across `Install`, `Upgrade`, and `Uninstall` (deep leaf preserved, zero `OrderedDictionary` stringification).
  - **C4 (`explicit-turn`, 2.1/2.2) — Fixed**: `payload/docs/ai-collaboration/v2/scripts/stop-hook.ps1` `Parse-ExplicitUserCommand` normalizes line endings and matches only leading invocations (`^\s*[\$/]engrelay[ \t]+([A-Za-z]+)(?:[ \t]+([^\n]*))?(?:\n|$)`). Explanatory questions, quoted examples, backticked examples, and fenced code blocks now allow; real invocations with same-line or multiline trailing notes still block.
  - **C5 (`handoff-crlf`, 2.1/2.2) — Fixed**: Normalized `\r\n`/`\r` to `\n` in `Test-ReplyAllowsExit`, `Get-CheckpointInfo`, `Test-ValidCheckpointTrigger`, and `Get-UnifiedAddedText`. Verified CRLF five-line cards for all legal exits (`Wait`, `review`, `none`, `BLOCKED`, `NEEDS_CONTEXT`, different WP, `do` → `finish`) and cross-scope `finish` handoffs allow; CRLF self-loops still block.
  - **C6 (`transcript-fail-open`, 2.1/2.2) — Fixed**: In the `codex`/`grok` branch of `stop-hook.ps1`, a non-empty supplied `transcript_path` that is missing, unreadable, empty, or corrupt JSON/JSONL now strictly `Emit-Allow`s (fail-open) even when inline `user_prompt` and `last_assistant_message` are present; inline-only input (no `transcript_path`) continues to enforce blocking. Tested on both Codex and Grok.
  - **C7 (`checkpoint-trigger`, 1.1/2.1/2.2) — Fixed**: Hardened `Test-ValidCheckpointTrigger` to scope strictly to the `Trigger:` value when present (otherwise body without heading), reject placeholders and explicit pause/hard-limit negations (EN/ZH), and require an affirmative explicit user pause OR verifiable host hard-limit/termination signal. Tested `ordinary research`, `No user pause or hard limit`, and `无用户暂停或硬限制` with matching `turn_id` (all block), while genuine explicit pauses allow.
  - **C8 (`interpreter-drift`, 3.1/3.2/4.2) — Fixed**: Updated `README.md`, `README.zh-CN.md`, `payload/docs/ai-collaboration/v2/README.md`, and `payload/docs/ai-collaboration/v2/README.zh-CN.md` to remove instructions directing users to replace `powershell` with `pwsh` inside managed hook files. Docs now state managed `-StopHookTarget` entries pin Windows `powershell` (direct edits trigger ownership drift) and non-Windows hosts should keep `-StopHookTarget none` with an unmanaged `pwsh` hook if desired.
  - **NOTE (`Test-GroupContainsStopHook`) — Fixed**: Narrowed regex to match the managed path `docs/engrelay/scripts/stop-hook.ps1` (optional `../` or `./`, `/` or `\`). Verified unrelated `tools/my-stop-hook.ps1` is ignored during `Install` and preserved across `Upgrade`/`Uninstall`, while unmanaged `docs/engrelay/scripts/stop-hook.ps1` still refuses zero-write. Updated old test fixture `SH-LIF-13` accordingly.

- **Current Input SHA256 Prefixes**:
  - `scripts/manage.ps1`: `4B126BE3D73A`
  - `payload/docs/ai-collaboration/v2/scripts/stop-hook.ps1`: `86F94DC648BF`
  - `payload/docs/ai-collaboration/v2/scripts/doctor.ps1`: `D8CDCE25777A` (unchanged from Round 1)
  - `scripts/test-v2-workflow.ps1`: `E97D3F0E9CA3`
- **Checks (rebuilt disposable staging copy; deleted after runs)**:
  - `git diff HEAD --check`: exit `0`; core line counts `RULES=67`, `SKILL=65` (`132/150`), `AGENT=10/18`.
  - Release staging snapshot (`update-snapshot.ps1 -Version '2.5.0' -ForRelease`): PASS (`90` files, `1673741` bytes).
  - Windows PowerShell `5.1.26100.10248` (clean PS 5.1 `PSModulePath`): `test-v2-workflow.ps1` → `PASS: 189 v2 calls; 367 outcome checks.` (`V2-20`, `V2-23` file symlinks skipped: admin privilege required); `test-workflow-profiles.ps1` → `PASS: 83 profile calls; 32 outcome checks.`
  - PowerShell `7.7.1` (native PS 7 `PSModulePath`): `test-v2-workflow.ps1` → `PASS: 191 v2 calls; 367 outcome checks.` (both file symlinks passed); `test-workflow-profiles.ps1` → `PASS: 83 profile calls; 32 outcome checks.` *(Note: `test-workflow-profiles.ps1` ran in a separate standalone `pwsh` invocation because the combined command checked stale `$LASTEXITCODE` from an expected-fail child call inside `test-v2-workflow.ps1`.)*
- **Unverified limits**: Live Codex CLI / Agy / Grok CLI hook loading, first-time host trust prompts, and non-Windows `pwsh` execution remain unverified. Independent `H` review and post-repair verification (`Task 5.1`) remain pending.

Primary: Independent H-risk change review & post-repair verification session
Command: review change harden-v2-anti-early-stop-and-host-hooks
Axes: Risk H; Difficulty C4; Size/Rhythm L / 可断点
Gate: Fresh independent H review and post-repair verification of C1-C8 fixes, NOTE, and regression surface
Alternate: none

## Round 2

Verdict: FIX REQUIRED
Status: [~] blocked for C3 and C7 and dependent acceptance only
failure_class: product
Reviewer: Codex (GPT-6), independent from implementation and repair. H post-repair review limited to C1–C8 and repair regressions.
Inputs: 54653d7 plus staged OpenSpec, tracked working changes and untracked stop-hook.ps1. Verified SHA256 prefixes for manager 4B126BE3D73A, hook 86F94DC648BF, doctor D8CDCE25777A and v2 tests E97D3F0E9CA3 against Round 1 feedback.

- BLOCKER C3 lossy-merge (3.1/4.1, cumulative count 2). The 19-level fixture now passes. In Windows PS 5.1 isolated Merge-HookJson with in-memory file reads, {count:0,hooks:{Stop:[{hooks:[{command:keep}]}]}} serialized to {} plus newline. Nested {meta:{count:0,note:keep}} lost the note while retaining the managed hook. A keys property also hid siblings. User keys shadow dictionary members in scripts/manage.ps1:246–248. Use collision-safe dictionary enumeration and size checks across serialization, hashing and uninstall (535,566,569). Exercise count and keys at root and nested levels through install, upgrade and uninstall.
- BLOCKER C7 checkpoint-trigger (1.1/2.1/2.2, cumulative count 2). stop-hook.ps1:641–673 rejects the original negatives but Get-CheckpointInfo with turn_id T2 still accepts Trigger: 未收到宿主硬限制信号, 用户没有要求保存断点 and host error: permission denied. A matching T2 therefore exempts an invalid loop. It rejects user requested a pause. Require affirmative pause or verifiable termination evidence. Exercise these cases alongside ordinary research and genuine pauses.
- Resolved C1, C2 (historical count 1 each). Verified array handling, prior-layout and fingerprint validation, lifecycle tests and matching reported runs. Prior-layout test simulates the old layout using a modified package copy.
- Resolved C4–C6 (historical count 1 each). Independent Codex and Grok subprocess probes allowed explanatory text, CRLF Wait, scope changes and nonexistent supplied transcript paths. Same-target loops blocked. Reviewed corrupt transcript handling.
- Resolved C8 (historical count 1). Four READMEs now distinguish managed Windows commands from manual pwsh configuration. Prior path-matching NOTE addressed.
- Checks: Windows PowerShell 5.1 isolated probes, OpenSpec strict validation and git diff HEAD --check. No implementation task ticks or product edits.
- ⚠️ Cannot verify live host loading, trust or non-Windows runtime. Dual-runtime suite results are repair-session evidence, not independent reruns.

1. (a) Authorize one bounded C3/C7 repair and independent recheck retaining counts.
2. (b) Defer C3/C7 and leave affected acceptance unchecked.
3. (c) Record limited owner acceptance of residual risk without technical PASS.

Primary: Owner
Command: Wait
Axes: H / C4 / L / 可断点
Gate: Owner disposition required for unresolved C3 and C7 after Round 2
Alternate: none

## Recovery / Owner disposition

Owner authorized (a) after Round 2: 仅授权 C3、C7 追加一次修复与独立复验，保留累计记录。
Scope: one combined repair for C3 lossy-merge (3.1/4.1) and C7 checkpoint-trigger (1.1/2.1/2.2), followed by one independent H Round 3 recheck of those fixes and their regression surface (5.1).
History retained: failure_class: product. C3 and C7 cumulative count 2 each. C1, C2, C4, C5, C6, C8 remain resolved. Latest verdict FIX REQUIRED.
Both steps remain unused. This authorization permits fix change for C3 and C7 only. No additional cycles or technical acceptance granted.

Primary: Separate repair session
Command: fix change harden-v2-anti-early-stop-and-host-hooks
Axes: H / C4 / L / 可断点
Gate: C3 and C7 repair followed by independent H verification
Alternate: none


## Revision Feedback (Round 2)

- **Authorization & History**: Executed owner-authorized bounded `(a)` repair for **C3 (`lossy-merge`)** and **C7 (`checkpoint-trigger`)** only, retaining `failure_class: product` and cumulative count 2 each. `C1`, `C2`, `C4`, `C5`, `C6`, `C8` remain resolved and untouched. This consumes the authorized repair step; one independent Round 3 H post-repair verification remains. No `tasks.md` items ticked; root `snapshot.json`, `RULES.md`, `SKILL.md`, `README*.md`, and `.agents/skills/engrelay/SKILL.md` untouched.
- **C3 (`lossy-merge`, 3.1/4.1, cumulative count 2) — Fixed**:
  - `scripts/manage.ps1`: added cached `.NET` interface reflection helpers (`Get-DictCount`, `Get-DictEntries`, `Test-DictHasKey`, `Get-DictEntry`, `Set-DictValue`, `Remove-DictKey`) backed by `[Collections.ICollection].GetProperty('Count')` and `[Collections.IDictionary]` methods (`GetEnumerator`, `Contains`, `Remove`, `Item`) and replaced all dictionary property/method accesses across `ConvertTo-CanonicalJson`, `ConvertTo-PrettyJson`, `ConvertTo-MutableJson`, `Test-GroupContainsStopHook`, `Test-GroupMatchesManagedKey`, `Merge-HookJson`, `Test-HookJsonEntry`, and `Remove-HookJsonEntry`.
  - `payload/docs/ai-collaboration/v2/scripts/doctor.ps1`: updated `[Collections.IDictionary]` enumeration in `ConvertTo-CanonicalJson` to use `[Collections.IDictionary].GetMethod('GetEnumerator')` and `Item` reflection.
  - `scripts/test-v2-workflow.ps1`: added `C3R2` tests for root and nested shadow keys (`count: 0`, `keys`, `values`, `contains`, `remove`, `meta.count`, `meta.keys`, `meta.note: "keep"`) across `Install`, `doctor.ps1`, `Upgrade`, `doctor.ps1`, and `Uninstall`, plus the exact reviewer reproducer `{"count":0,"hooks":{"Stop":[{"hooks":[{"type":"command","command":"echo keep"}]}]}}`.
- **C7 (`checkpoint-trigger`, 1.1/2.1/2.2, cumulative count 2) — Fixed**:
  - `payload/docs/ai-collaboration/v2/scripts/stop-hook.ps1`: hardened `Test-ValidCheckpointTrigger` with broader EN/ZH negation guards (catching `未收到宿主硬限制信号`, `用户没有要求保存断点`, `user did not request a pause`, `No user pause or hard limit`), affirmative user/operator pause matching (including `user requested a pause`), and removal of generic `host error` (so `host error: permission denied` is rejected).
  - `scripts/test-v2-workflow.ps1`: expanded `C7` tests with matching `turn_id: turn-2` for all rejected negatives (`ordinary research`, `No user pause or hard limit`, `无用户暂停或硬限制`, `未收到宿主硬限制信号`, `用户没有要求保存断点`, `host error: permission denied`, `user did not request a pause`) and accepted affirmative triggers (`explicit user pause`, `user requested a pause`, `HTTP 429 quota exceeded`, `用户显式暂停保存断点`, `触发 429 限流，宿主硬限制信号`).
- **Current Input SHA256 Prefixes**:
  - `scripts/manage.ps1`: `F95695CA5742`
  - `payload/docs/ai-collaboration/v2/scripts/stop-hook.ps1`: `BF83D32C0895`
  - `payload/docs/ai-collaboration/v2/scripts/doctor.ps1`: `B9EB1328F105`
  - `scripts/test-v2-workflow.ps1`: `87297B2C613D`
- **Checks (rebuilt disposable staging copies; deleted after runs)**:
  - `git diff HEAD --check`: exit `0`; core lines `RULES=67`, `SKILL=65` (`132/150`); `tasks.md`: `0` checked.
  - Release staging snapshot (`update-snapshot.ps1 -Version '2.5.0' -ForRelease`): PASS (`90` files, `1681123` bytes).
  - Windows PowerShell `5.1.26100.10248` (clean PS 5.1 `PSModulePath`): `test-v2-workflow.ps1` → `PASS: 204 v2 calls; 384 outcome checks.` (`V2-20`, `V2-23` file symlinks skipped: admin privilege required); `test-workflow-profiles.ps1` → `PASS: 83 profile calls; 32 outcome checks.`
  - PowerShell `7.7.1` (native PS 7 `PSModulePath`): `test-v2-workflow.ps1` → `PASS: 206 v2 calls; 384 outcome checks.` (both file symlinks passed); `test-workflow-profiles.ps1` → `PASS: 83 profile calls; 32 outcome checks.`
- **Unverified limits**: Live Codex CLI / Agy / Grok CLI hook loading, first-time host trust prompts, and non-Windows `pwsh` execution remain unverified. Independent Round 3 H post-repair verification (`Task 5.1`) remains pending.

Primary: Independent H-risk Round 3 post-repair verification session
Command: review change harden-v2-anti-early-stop-and-host-hooks
Axes: Risk H; Difficulty C4; Size/Rhythm L / 可断点
Gate: Owner-authorized (a) Round 3 independent H verification of C3 and C7 fixes and regression surface
Alternate: none

## Round 3

Verdict: FIX REQUIRED
Status: [~] blocked for C7 and dependent acceptance only
failure_class: product
Reviewer: Codex (GPT-6), independent H post-repair verification. Owner-authorized (a) repair and recheck consumed. No extra cycles granted.
Scope: C3 and C7 plus regressions in their fixes. Base 54653d7, staged change plus four unstaged repairs. Matched SHA256 prefixes for manager F95695CA5742, hook BF83D32C0895, doctor B9EB1328F105 and v2 tests 87297B2C613D.

- BLOCKER C7 checkpoint-trigger (1.1/2.1/2.2, cumulative count 3). The previous examples now pass. In stop-hook.ps1:655–670, negation anywhere overrides independent affirmative evidence. Both 用户要求暂停，未收到宿主硬限制信号 and No edits before explicit user pause were accepted by the staged version and rejected by the repaired version. This can force continuation after an explicit pause. Conversely 我估计额度耗尽 and I estimate quota exhausted still exempt a self-loop with matching turn_id T2. A turn match establishes freshness only. See engrelay-v2-relay delta lines 15,20,85–86.
- Required: evaluate pause and host termination evidence separately. Scope negation to its subject, exclude subjective quota estimates, and cover both directions with matching-turn EN/ZH fixtures alongside the existing negatives and genuine hard stops.
- Resolved C3 lossy-merge (historical count 2). Windows PowerShell 5.1 in-memory merge, ownership check, upgrade and removal restored all six Codex/Agy cases including count=0 with a user Stop hook, nested count, and root/nested keys with sibling values. C1, C2, C4, C5, C6 and C8 remain resolved.
- Checks: independent isolated manager and checkpoint probes, staged versus working trigger comparison, OpenSpec strict validation, git diff HEAD --check. No task ticks or product edits.
- ⚠️ Full dual-runtime suites and staging are matching repair-session evidence, not independently rerun. Live host loading, trust and non-Windows runtime remain unverified.

1. (a) Authorize one bounded C7 repair and independent recheck, retaining all counts.
2. (b) Defer C7 and keep affected acceptance unchecked.
3. (c) Record owner-limited acceptance of the residual risk without technical PASS.

Primary: Owner
Command: Wait
Axes: H / C4 / L / 可断点
Gate: Owner disposition required for C7 after the authorized Round 3
Alternate: none

## Recovery / Owner disposition

Owner authorized (a) after Round 3: 仅授权 C7 追加一次修复与独立复验，保留累计记录。
Scope: C7 checkpoint-trigger only (1.1/2.1/2.2). One repair covering pause and hard-stop evidence, negation scope, subjective estimates and EN/ZH regression fixtures, followed by one independent H Round 4 verification of C7 and its repair regressions (5.1).
History retained: C7 cumulative failure count 3, failure_class: product, latest verdict FIX REQUIRED. C3 remains resolved with count 2. C1, C2, C4, C5, C6 and C8 remain resolved with count 1 each.
Both authorized steps remain unused. No further cycles or technical acceptance granted.

Primary: Separate repair session
Command: fix change harden-v2-anti-early-stop-and-host-hooks
Axes: H / C4 / L / 可断点
Gate: C7-only repair and independent H verification
Alternate: none


## Revision Feedback (Round 3)

- **Authorization & History**: Executed owner-authorized bounded `(a)` repair for **C7 (`checkpoint-trigger`)** only (1.1/2.1/2.2), retaining `failure_class: product` and cumulative count 3 for C7. `C3` (count 2) and `C1`, `C2`, `C4`, `C5`, `C6`, `C8` (count 1 each) remain resolved and untouched. This consumes the authorized repair step; one independent Round 4 H post-repair verification remains. Zero `tasks.md` items ticked; `manage.ps1`, `doctor.ps1`, `RULES.md`, `SKILL.md`, `README*.md`, `update-snapshot.ps1`, root `snapshot.json`, and `.agents/skills/engrelay/SKILL.md` untouched.
- **C7 (`checkpoint-trigger`, 1.1/2.1/2.2, cumulative count 3) — Fixed**:
  - `payload/docs/ai-collaboration/v2/scripts/stop-hook.ps1`: replaced flat negation/affirmative checks in `Test-ValidCheckpointTrigger` with clause-level two-channel evaluation (`Test-ClauseIsAffirmativePause` and `Test-ClauseIsVerifiableHardStop`). Clauses split on `[，。；;!\n()（）]+`, `,\s+`, and English conjunction/dash boundaries (`but`/`while`/`although`/`however`/`—`/`--`), preserving `:` inside `HTTP 429: ...` and coordinated `or`/`nor` inside `No user pause or hard limit`.
    - Channel A (`Test-ClauseIsAffirmativePause`): scopes negation strictly to pause/checkpoint (so `No edits before explicit user pause` and `用户要求暂停，未收到宿主硬限制信号` allow).
    - Channel B (`Test-ClauseIsVerifiableHardStop`): scopes direct & coordinated negation strictly to host hard-limit/termination, excludes EN/ZH subjective quota/context estimates (`我估计额度耗尽`, `I estimate quota exhausted`), and omits generic `host error`.
  - `scripts/test-v2-workflow.ps1`: expanded `C7` section 15 fixtures (matching `turn_id: turn-2`) to verify both directions:
    - Rejected (BLOCK): `ordinary research`, `No user pause or hard limit`, `无用户暂停或硬限制`, `未收到宿主硬限制信号`, `用户没有要求保存断点`, `host error: permission denied`, `user did not request a pause`, `我估计额度耗尽`, `I estimate quota exhausted`, `No user pause, I estimate quota exhausted`, `用户未要求暂停，我估计额度耗尽`.
    - Accepted (ALLOW): `explicit user pause`, `user requested a pause`, `HTTP 429 quota exceeded`, `用户显式暂停保存断点`, `触发 429 限流，宿主硬限制信号`, `用户要求暂停，未收到宿主硬限制信号`, `No edits before explicit user pause`, `explicit user pause (no host hard-limit signal)`, `No user pause; HTTP 429 quota exceeded`, `未要求暂停，宿主返回 HTTP 429 限流终止信号`.
- **Current Input SHA256 Prefixes**:
  - `scripts/manage.ps1`: `F95695CA5742` (unchanged from Round 2)
  - `payload/docs/ai-collaboration/v2/scripts/doctor.ps1`: `B9EB1328F105` (unchanged from Round 2)
  - `payload/docs/ai-collaboration/v2/scripts/stop-hook.ps1`: `6EF5F097089E`
  - `scripts/test-v2-workflow.ps1`: `5CF3CA4C9F96`
- **Checks (rebuilt disposable staging copies; deleted after runs)**:
  - `git diff HEAD --check`: exit `0`; core lines `RULES=67`, `SKILL=65` (`132/150`); `tasks.md`: `0` checked.
  - Release staging snapshot (`update-snapshot.ps1 -Version '2.5.0' -ForRelease`): PASS (`90` files, `1684938` bytes).
  - Windows PowerShell `5.1.26100.10248` (clean PS 5.1 `PSModulePath`): `test-v2-workflow.ps1` → `PASS: 213 v2 calls; 397 outcome checks.` (`V2-20`, `V2-23` file symlinks skipped: admin privilege required).
  - PowerShell `7.7.1` (native PS 7 `PSModulePath`): `test-v2-workflow.ps1` → `PASS: 215 v2 calls; 397 outcome checks.` (both file symlinks passed).
  - `test-workflow-profiles.ps1`: not rerun (reusing unchanged Round 2 evidence matching `manage.ps1` `F95695CA5742` and `doctor.ps1` `B9EB1328F105`).
- **Unverified limits**: Live Codex CLI / Agy / Grok CLI hook loading, first-time host trust prompts, and non-Windows `pwsh` execution remain unverified. Independent Round 4 H post-repair verification (`Task 5.1`) remains pending.

Primary: Independent H-risk Round 4 post-repair verification session
Command: review change harden-v2-anti-early-stop-and-host-hooks
Axes: Risk H; Difficulty C4; Size/Rhythm L / 可断点
Gate: Owner-authorized (a) Round 4 independent H verification of C7 fix and regression surface
Alternate: none

## Round 4

Verdict: FIX REQUIRED
Status: [~] blocked for C7 and dependent acceptance only
failure_class: product
Reviewer: Codex (GPT-6), independent H post-repair verification. The authorized C7 repair and recheck are consumed.
Scope: C7 and repair regressions only. Base 54653d7 plus staged and working changes. Matched SHA256 prefixes for hook 6EF5F097089E, tests 5CF3CA4C9F96, manager F95695CA5742 and doctor B9EB1328F105.

- BLOCKER C7 checkpoint-trigger (1.1/2.1/2.2, cumulative count 4). In stop-hook.ps1:648,669,709 the narrow negation patterns miss an intervening quantifier. The positive substring then wins. With matching T2 and a self-referential command, 未收到宿主硬限制信号 is rejected correctly, but 未收到任何宿主硬限制信号 and 未收到任何用户暂停指令 both exempt the loop. 我估计额度耗尽，未收到任何硬限制信号 also exempts it. Reproduced for both do and finish. This contradicts engrelay-v2-relay:15,66.
- Required: bind each positive match to affirmative evidence in its own clause. Cover negated statements with and without modifiers, including the minimal pairs above. Preserve the valid pause in 用户要求暂停，未收到任何硬限制信号. Avoid relying on a keyword anywhere in an otherwise negative clause.
- Independent checks: Windows PowerShell 5.1 isolated Test-ReplyAllowsExit and Test-FreshCheckpoint with in-memory CRLF checkpoints and matching turn IDs. All 23 baseline cases per mode passed, including Round 3 failures. Additional modifier probes failed as above. Strict OpenSpec validation and git diff HEAD --check passed.
- NOTE: C3 remains resolved with historical count 2. C1, C2, C4, C5, C6 and C8 remain resolved with count 1 each. No task ticks or product edits.
- ⚠️ Staging and full dual-runtime runs are repair-session evidence. Live host trust, loading and non-Windows execution remain unverified.

1. (a) Authorize one bounded C7 repair and independent recheck retaining counts.
2. (b) Defer C7 with dependent acceptance unchecked.
3. (c) Record limited owner acceptance without technical PASS.

Primary: Owner
Command: Wait
Axes: H / C4 / L / 可断点
Gate: Owner disposition required for C7 after Round 4
Alternate: none

## Recovery / Owner disposition

Owner explicitly authorized Option A after Round 4: 采用方案 A（结构化 `Trigger` 前缀封闭白名单彻底根治 `C7`）。
Scope: bounded `C7 (checkpoint-trigger)` repair aligning OpenSpec contract, v2 rules/Skill/`wp.md` template/bilingual READMEs, `stop-hook.ps1`, and `test-v2-workflow.ps1` to the closed structured `Trigger:` allowlist (`user_pause[: <note>]` / `host_hard_limit: <signal>`, `:` or `|` separator), followed by one independent H Round 5 post-repair verification (`5.1`).
History retained: `failure_class: product`. `C7` cumulative failure count 4 retained. `C3` remains resolved (count 2); `C1`, `C2`, `C4`, `C5`, `C6`, `C8` remain resolved (count 1 each). Latest verdict before this repair: `FIX REQUIRED`.

## Revision Feedback (Round 4)

- **Authorization & Scope**: Executed owner-authorized Option A repair for **C7 (`checkpoint-trigger`, 1.1/2.1/2.2, cumulative count 4)** by replacing free-text EN/ZH regex semantic checks with a closed structured `Trigger:` prefix allowlist. No `tasks.md` items ticked (`0` checked); `manage.ps1`, `doctor.ps1`, root `snapshot.json`, and `.agents/skills/engrelay/SKILL.md` untouched.
- **Changes**:
  - OpenSpec artifacts (`proposal.md`, `design.md`, `specs/engrelay-v2-relay/spec.md`, `tasks.md`): synchronized to structured `Trigger: user_pause[: <note>]` | `Trigger: host_hard_limit: <signal>` contract (each `### Requirement:` kept `< 500` chars).
  - Protocol & template (`payload/docs/ai-collaboration/v2/templates/wp.md`, `RULES.md`, `skills/engrelay/SKILL.md`): documented structured `Trigger:` prefixes in place (`RULES=67`, `SKILL=65`, total `132/150`; `agent-rules.md=10/18`).
  - Bilingual docs (`README.md`, `README.zh-CN.md`, `payload/docs/ai-collaboration/v2/README.md`, `payload/docs/ai-collaboration/v2/README.zh-CN.md`): synchronized structured `Trigger:` requirement without altering C8 interpreter ownership boundaries.
  - `payload/docs/ai-collaboration/v2/scripts/stop-hook.ps1`: removed `Test-ClauseIsAffirmativePause` and `Test-ClauseIsVerifiableHardStop`; rewrote `Test-ValidCheckpointTrigger` as a closed allowlist requiring an explicit `Trigger:` line matching `user_pause` (optional non-placeholder note after `:` or `|`) or `host_hard_limit` (required non-empty, non-placeholder signal after `:` or `|`). Free-text prose, negated sentences with modifiers, subjective estimates, missing `Trigger:` lines, wrong prefixes, and empty/placeholder signals all return `$false`. Updated `$reason` message. 4-tier freshness logic and `C1–C6` behavior preserved.
  - `scripts/test-v2-workflow.ps1`: updated `SH-13..SH-19` checkpoints to structured prefixes; expanded `C7` across both `do` and `finish` with CRLF checkpoints and matching `turn_id: turn-2` covering 21 invalid/free-text/malformed triggers, missing `Trigger:` line, and 8 valid structured triggers.
- **Current Input SHA256 Prefixes**:
  - `payload/docs/ai-collaboration/v2/scripts/stop-hook.ps1`: `C9E3A01C5CF0`
  - `payload/docs/ai-collaboration/v2/templates/wp.md`: `0B5C61B2DED7`
  - `payload/docs/ai-collaboration/v2/RULES.md`: `56D38220880C`
  - `payload/docs/ai-collaboration/v2/skills/engrelay/SKILL.md`: `750303FF672B`
  - `payload/docs/ai-collaboration/v2/README.md`: `7566EB973B02`
  - `payload/docs/ai-collaboration/v2/README.zh-CN.md`: `FA11E0AE23A6`
  - `README.md`: `97F04CBCF4C7`
  - `README.zh-CN.md`: `A3C5D9F62D7F`
  - `scripts/manage.ps1`: `F95695CA5742` (unchanged)
  - `payload/docs/ai-collaboration/v2/scripts/doctor.ps1`: `B9EB1328F105` (unchanged)
  - `scripts/test-v2-workflow.ps1`: `95D6A189C26E`
- **Checks (rebuilt disposable staging copy; deleted after runs)**:
  - `openspec validate harden-v2-anti-early-stop-and-host-hooks --strict --json`: exit `0`, `valid: true`, `issues: []` (structure only).
  - `git diff HEAD --check`: exit `0`; core lines `RULES=67`, `SKILL=65` (`132/150`), `agent-rules.md=10/18`; `tasks.md` checked count `0`.
  - Release staging snapshot (`update-snapshot.ps1 -Version '2.5.0' -ForRelease`): PASS (`files: 90`, `bytes: 1683319`; includes `stop-hook.ps1`, excludes `openspec/`).
  - Windows PowerShell `5.1.26100.10248` (clean PS 5.1 `PSModulePath`): `test-v2-workflow.ps1` → `PASS: 252 v2 calls; 469 outcome checks.` (`V2-20`, `V2-23` file symlinks skipped: admin privilege required).
  - PowerShell `7.7.1` (native PS 7 `PSModulePath`): `test-v2-workflow.ps1` → `PASS: 254 v2 calls; 469 outcome checks.` (both file symlinks passed).
- **Unverified limits**: Live Codex CLI / Agy / Grok CLI hook loading, first-time host trust prompts, and non-Windows `pwsh` execution remain unverified. Independent Round 5 H post-repair verification (`Task 5.1`) remains pending.

Primary: Independent H-risk Round 5 post-repair verification session
Command: review change harden-v2-anti-early-stop-and-host-hooks
Axes: Risk H; Difficulty C4; Size/Rhythm L / 可断点
Gate: Owner-authorized Option A Round 5 independent H verification of structured Trigger allowlist and regression surface
Alternate: none

## Round 5

Verdict: FIX REQUIRED
Status: [~] blocked for C9 and dependent verification only. Option A repair and Round 5 recheck consumed.
failure_class: product (regression in the shipped test script)
Reviewer: Codex (GPT-6), independent H verification of C7 and its repair surface. Base 54653d7 with staged and working changes.

- Resolved C7 checkpoint-trigger (historical count 4). Reviewed structured Trigger contract, template, rules, Skill, bilingual docs and implementation. On Windows PowerShell 5.1.26100.10248 isolated current hook functions with CRLF in-memory checkpoints passed 30/30 cases each for do and finish (21 negatives, missing field, 8 positives). Both stale-turn controls rejected. Fixture strings were decoded explicitly as UTF-8. C1–C6 and C8 remain resolved.
- BLOCKER C9 ps51-test-encoding (4.1/4.3/5.1, count 1). scripts/test-v2-workflow.ps1:1 lost the UTF-8 BOM present in HEAD and the index. On code page 936, Parser.ParseFile reports 56 errors. Native powershell.exe -NoProfile -ExecutionPolicy Bypass -File scripts/test-v2-workflow.ps1 with a nonexistent disposable PackageRoot exits 1 at parse time (UnexpectedToken Gate: line 426), before any fixture or path checks. Explicit UTF-8 parsing has zero errors.
- Input check: current hook 20AB3CE59794 and suite 00ED528D69FA. Prepending only EF BB BF in memory reproduces reported prefixes C9E3A01C5CF0 and 95D6A189C26E. The ASCII hook parses normally. Other nine recorded prefixes match. Restore the tested encodings and verify final bytes, PS 5.1 file invocation and staged inventory against the existing runs. No further trigger redesign requested.
- Strict OpenSpec validation and git diff HEAD --check passed. No product edits or task ticks.
- ⚠️ Full staging and dual-runtime results describe different bytes. Live host loading, trust and non-Windows runtime remain unverified.

1. (a) Authorize one encoding-only repair and independent verification of C9, retaining history.
2. (b) Defer C9 and keep dependent acceptance open.
3. (c) Record owner-limited acceptance without technical PASS.

Primary: Owner
Command: Wait
Axes: H / C4 / L / 可断点
Gate: Owner disposition for C9 after the authorized Round 5
Alternate: none

## Recovery / Owner disposition

Owner explicitly authorized `(a)` after Round 5: 确认按 (a) 授权仅修复 C9 的 UTF-8 BOM 编码并完成验证。
Scope: encoding-only restoration of the 3-byte UTF-8 BOM (`EF BB BF`) on `scripts/test-v2-workflow.ps1` and `payload/docs/ai-collaboration/v2/scripts/stop-hook.ps1`, full PS 5.1 parse/invocation & disposable staging dual-runtime verification matching final disk bytes, followed by one independent H Round 6 verification (`5.1`).
History retained: `failure_class: product`. `C9` cumulative failure count 1 retained; `C7` remains resolved (count 4); `C3` remains resolved (count 2); `C1`, `C2`, `C4`, `C5`, `C6`, `C8` remain resolved (count 1 each). Latest verdict before this repair: `FIX REQUIRED`.

## Revision Feedback (Round 5)

- **Authorization & Scope**: Executed owner-authorized `(a)` encoding-only repair for **C9 (`ps51-test-encoding`, 4.1/4.3/5.1, cumulative count 1)**. Zero logic edits; no `tasks.md` items ticked (`0` checked); root `snapshot.json` and `.agents/skills/engrelay/SKILL.md` untouched.
- **Changes (UTF-8 BOM `EF BB BF` restored byte-for-byte)**:
  - `scripts/test-v2-workflow.ps1`: prepended `EF BB BF` (`108469` bytes; `head=EF BB BF`; SHA256 `95D6A189C26E`).
  - `payload/docs/ai-collaboration/v2/scripts/stop-hook.ps1`: prepended `EF BB BF` (`43836` bytes; `head=EF BB BF`; SHA256 `C9E3A01C5CF0`).
- **Final Disk Input SHA256 Prefixes (verified post-test)**:
  - `scripts/test-v2-workflow.ps1`: `95D6A189C26E` (`EF BB BF`, `108469` bytes)
  - `payload/docs/ai-collaboration/v2/scripts/stop-hook.ps1`: `C9E3A01C5CF0` (`EF BB BF`, `43836` bytes)
  - `payload/docs/ai-collaboration/v2/templates/wp.md`: `0B5C61B2DED7`
  - `payload/docs/ai-collaboration/v2/RULES.md`: `56D38220880C`
  - `payload/docs/ai-collaboration/v2/skills/engrelay/SKILL.md`: `750303FF672B`
  - `payload/docs/ai-collaboration/v2/README.md`: `7566EB973B02`
  - `payload/docs/ai-collaboration/v2/README.zh-CN.md`: `FA11E0AE23A6`
  - `README.md`: `97F04CBCF4C7`
  - `README.zh-CN.md`: `A3C5D9F62D7F`
  - `scripts/manage.ps1`: `F95695CA5742`
  - `payload/docs/ai-collaboration/v2/scripts/doctor.ps1`: `B9EB1328F105`
- **Checks (matching final disk bytes; disposable staging deleted after runs)**:
  - Windows PowerShell `5.1.26100.10248` `Parser.ParseFile` (`codepage=936`): `scripts/test-v2-workflow.ps1` → `errors=0`; `payload/docs/ai-collaboration/v2/scripts/stop-hook.ps1` → `errors=0`.
  - Native `powershell.exe -NoProfile -ExecutionPolicy Bypass -File scripts/test-v2-workflow.ps1 -PackageRoot <nonexistent>`: exited `1` at runtime path check (`Cannot find path ...\RULES.md` line 54), zero parse errors.
  - `git diff HEAD --check`: exit `0`; `openspec validate harden-v2-anti-early-stop-and-host-hooks --strict --json`: exit `0`, `valid: true`, `issues: []`.
  - Release staging snapshot (`update-snapshot.ps1 -Version '2.5.0' -ForRelease`): PASS (`files: 90`, `bytes: 1683319`; includes `stop-hook.ps1`, excludes `openspec/`).
  - Windows PowerShell `5.1.26100.10248` (clean PS 5.1 `PSModulePath`): `test-v2-workflow.ps1` → `PASS: 252 v2 calls; 469 outcome checks.` (`V2-20`, `V2-23` file symlinks skipped: admin privilege required).
  - PowerShell `7.7.1` (native PS 7 `PSModulePath`): `test-v2-workflow.ps1` → `PASS: 254 v2 calls; 469 outcome checks.` (both file symlinks passed).
- **Unverified limits**: Live Codex CLI / Agy / Grok CLI hook loading, first-time host trust prompts, and non-Windows `pwsh` execution remain unverified. Independent Round 6 H verification (`Task 5.1`) remains pending.

Primary: Independent H-risk Round 6 post-repair verification session
Command: review change harden-v2-anti-early-stop-and-host-hooks
Axes: Risk H; Difficulty C4; Size/Rhythm L / 可断点
Gate: Owner-authorized (a) Round 6 independent H verification of C9 UTF-8 BOM restoration and final byte match
Alternate: none

## Round 6

Verdict: PASS
Reviewer: Codex (GPT-6), independent H post-repair verification. Authorized C9 encoding-only cycle consumed. No open BLOCKERs.
Inputs: 54653d7 plus 18 staged changes, no unstaged differences before closeout. All 11 SHA256 prefixes in Revision Feedback (Round 5) matched. No board or required formal archive.

- C9 resolved. Windows PowerShell 5.1.26100.10248, code page 936, Parser.ParseFile returned zero errors for both scripts. Native -File invocation with an intentionally absent fixture reached the expected runtime PathNotFound at line 54, exit 1. No parser failure.
- Both files begin EF BB BF. Hook 43836 bytes C9E3A01C5CF0, suite 108469 bytes 95D6A189C26E. Hashing without those bytes reproduced Round 5 prefixes 20AB3CE59794 and 00ED528D69FA. No logic drift.
- Independent checks: release inventory projection 90 files / 1683319 bytes excluding snapshot and export-ignore paths, core 132/150 lines, git diff HEAD --check and strict OpenSpec validation passed.
- Reused matching final-input staging and suite evidence from Revision Feedback (Round 5), 469 checks per runtime. PS 5.1 skipped two privileged symlink cases, both passed on PS 7.7.1. Full suites were not independently rerun this round.
- C1–C8 remain resolved. Historical failure counts retained: C7 four, C3 two, all others one. Cumulative review and post-repair evidence covers 1.1, 2.1–2.2, 3.1–3.2, 4.1–4.3 including bilingual docs, and 5.1.
- ⚠️ Live Codex, Agy and Grok trust/loading and non-Windows execution remain unverified optional follow-up.

Primary: Owner
Command: none
Axes: H / C4 / L / 可断点
Gate: All required acceptance passed
Alternate: none

## 提交前完整独立审查（2026-12-22）

结论：PASS。交付评分：4/5。独立 reviewer 子代理未参与实施或修复，本次仅审查，未修改产品文件。

范围：基线 54653d7 之后的完整 18 文件实施差异、AGENTS.md、OpenSpec 验收、实质双语文档、三宿主 Hook 协议、四级断点鲜度及 scope 判定、管理器归属保护与拒绝预检、doctor 零写入、旧 v2 兼容与测试证据对应。保留 Round 1–6、负责人授权及 C1–C9 累计历史，不重置计数。未发现新的必须修复项。

独立检查：四个变更脚本解析无错误；Windows PowerShell 5.1 对 Hook 和测试脚本解析无错误且均保留 UTF-8 BOM；内存执行合法/非法 Trigger、同范围回环与跨范围交接通过；manager、doctor、Hook、测试脚本 SHA256 与 Round 6 最终输入相同；核心 132/150 行、入口 10/18 行；git diff HEAD --check 通过。

本轮 reviewer 复用匹配输入的既有双运行时 469 项检查及暂存包证据，没有重跑完整套件。本次独立 verifier 的新结果单独记录在 commit-preparation.md，不能用本轮的定向检查替代。

可选后续：补充带宿主版本的真实输入及首次信任/加载证据。真实 Codex CLI、Agy、Grok CLI 信任与加载、非 Windows 执行仍未验证；合成协议及隔离生命周期不证明真实宿主加载或所有模型普遍遵循。
