# Change review — streamline-post-review-closeout

## Round 1

FIX REQUIRED | H | independent Codex (GPT-6) review session, separate from implementation. No board or prior change round.
Inputs were the five staged OpenSpec files and eight working-tree files against 0ef4529, including both README pairs, RULES, Skill, WP template and workflow test.

### BLOCKER
- B1 (2.2, archive-input-conflict, count 1) scripts/test-v2-workflow.ps1:398–440. A saved PASS for inputs A plus a missing index and requested PASS for B passes Test-RoundConflict. Sync keeps round A, appends B and reports resumed because readback checks only verdict text. A different round's PASS can also suppress the append. Match change, round and inputs in both files before writing. Exercise mismatched inputs and prior PASS history with byte-preservation checks.
- B2 (2.3, blocked-drift-routing, count 1) scripts/test-v2-workflow.ps1:559–567. The fixture marks 4.2 blocked at count 2 without recovery but expects review change demo. Under RULES §7.3 this must Wait. Separate blocked and unblocked cases, compare actual reviewed/current evidence and cover missing match evidence. Passing 'review' directly cannot verify that decision.
- B3 (2.1, focus-gap, count 1) scripts/test-v2-workflow.ps1:412,492. The focused rehearsal expects Gate: section 4. The spec requires keeping section 4 in Command and identifying only the missing 4.2 record in Gate. Check the full five-line card and numbered Wait options.

### NOTE
- Strict OpenSpec validation and git diff HEAD --check passed. Core files total 132 lines. Direct execution of Get-CloseoutCard reproduced both routing outputs. Proposal rounds are separate.

### ⚠️ Cannot verify
- The reported 64 calls / 123 checks are fixture evidence. No independent full package rerun or actual session rehearsal was established here. Host loading remains unverified.

## Revision Feedback (Round 1)

- B1 fixed in `scripts/test-v2-workflow.ps1`. `Sync-FormalRecord` now matches change, round, and inputs in the round file and the `## Round 1` index section before writing. A saved PASS for inputs A plus a request for inputs B returns `conflict` and keeps the round bytes; it does not append B or report `resumed`. A prior `## Round 2` PASS no longer satisfies readback or suppresses this round. The second matching call returns `unchanged` and keeps both hashes.
- B2 fixed in the same fixture. A ledger `count=2` without recovery is parsed from `board.md` and compared with the reviewed `Inputs` line and the current file hash; that case returns `Wait` with three owner options. Unblocked hash drift returns `review change demo` with gate `affected inputs do not match the reviewed PASS`. Missing match evidence returns `review change demo` with gate `match evidence is missing`. Neither case ticks tasks. The route is no longer passed in as `review`.
- B3 fixed in the same fixture. The unclosed `section 4` card keeps `Command: finish demo scope: section 4`, sets `Gate: 4.2 formal record`, and is checked as five lines (`Primary`, `Command`, `Axes`, `Gate`, `Alternate`). `Wait` cards are checked for 1–3 numbered options. The command is not narrowed to `scope: 4.2`.
- Checks after the edit: PowerShell 7.7.1 `scripts/test-v2-workflow.ps1` on a disposable working-tree package whose snapshot was regenerated inside that copy reported `PASS: 64 v2 calls; 236 outcome checks`. Root `snapshot.json` was unchanged. This host's Windows PowerShell 5.1 still does not export `Get-FileHash`, so 5.1 doctor coverage is not claimed. No `tasks.md` ticks, `board.md` write, commit, archive, or release.

## Round 2

FIX REQUIRED | H | [~] blocked | failure_class: product
Independent Codex (GPT-6) post-repair review. Same reviewer as Round 1, separate from implementation and repair. HEAD 0ef4529, working-tree scripts/test-v2-workflow.ps1 blob 1a999043a340efe31af8efd90e3d8f610888ac04. Only this script differs from the staged change.

### BLOCKER
- B1 (2.2, archive-input-conflict, count 2). Different input values and prior-round index history are now handled. The change and round identity check remains incomplete in scripts/test-v2-workflow.ps1:398–402,483–497. Test-SameRecord compares only Inputs and Verdict.
- Reproduced with the current helpers in a disposable directory. docs/reviews/demo/round-1.md declared Change: other and Evidence: review-change.md#Round-2 with PASS and sha256:abc. Sync-FormalRecord for demo, round 1 and sha256:abc returned resumed and created a demo Round 1 index while keeping the incompatible round. Reject explicit identity conflicts in either file before writing. Verify byte preservation and absent-index preservation.
- Only the affected acceptance and its dependents are blocked. No recovery granted. Owner options are (a) one bounded B1 fix and independent recheck, (b) defer with 2.2 unchecked, or (c) owner-limited acceptance without technical PASS.

### NOTE
- B2 (2.3, blocked-drift-routing) resolved. Independently exercised blocked Wait with three options, unblocked drift and unknown evidence routing to review.
- B3 (2.1, focus-gap) resolved. Observed the five-line card with finish demo scope: section 4 and Gate: 4.2 formal record.
- OpenSpec strict validation and git diff HEAD --check passed.

### ⚠️ Cannot verify
- The fixer's 64 calls and 236 checks were not independently rerun in full. The counterexample concerns the fixture's acceptance logic. It does not demonstrate a live host write.

## Recovery / Owner disposition

- (a) Owner explicitly authorized one additional bounded repair and independent H re-verification cycle for B1 only (task 2.2, archive-input-conflict, failure_class: product, cumulative count 2). Both prior rounds and failure history remain in force.
- Scope covers change and round identity checks in the formal-record fixture and related conflict and preservation tests. B2 and B3 remain resolved. No additional cycles authorized.
- Authorization recorded in the review session. Repair and independent verification remain pending. Next command is fix change streamline-post-review-closeout.

## Revision Feedback (Round 2)

- Owner (a) stays one bounded repair for B1 only (task 2.2, archive-input-conflict, failure_class product, cumulative count 2). B2 and B3 were left as resolved.
- `Test-ExplicitIdentityConflict` rejects a present `Change:` line that is not the requested change, and a present `Evidence:` `#Round-N` marker that is not round 1. It checks the whole round file and only the `## Round 1` index section, and it runs before any write. A missing `Change:` line is not a conflict. Readback uses the same check.
- The reproduced round (`Change: other`, `Evidence: review-change.md#Round-2`, inputs `sha256:abc`, verdict PASS, no index) now returns `conflict`, keeps the round bytes, and leaves the index absent. An index `## Round 1` section with that same identity conflict returns `conflict` and keeps both files. A prior `## Round 2` section that cites `#Round-2` still appends this round.
- Fresh check after the edit: PowerShell 7.7.1 ran `scripts/test-v2-workflow.ps1` on disposable package `%TEMP%/engrelay-pkg-178fb6e6cd86469ca9f2fb34b51dd926` after `update-snapshot.ps1 -PackageRoot <copy> -Version 2.4.1 -ForRelease` inside that copy. Result: `PASS: 64 v2 calls; 242 outcome checks`. Working-tree fixture blob `f841790b9f4879b8511fe0b64e674fc1abfdf91e`. Root `snapshot.json` SHA256 stayed `5C6F3698B376839618849F1CD329D087ACA53FCBD674D03D6E51A267E1826202`. `git diff HEAD --check` on the fixture was clean. This host's Windows PowerShell 5.1 still does not export `Get-FileHash`, so 5.1 coverage is not claimed.
- No `tasks.md` ticks, `board.md` write, commit, archive, or release. Independent H re-verification is still required.

## Round 3

PASS | H | Independent Codex (GPT-6) post-repair verification under owner (a). This reviewer did not implement or repair the change. One authorized B1 cycle consumed. Prior two failures retained.
Inputs were HEAD 0ef4529 plus the staged change and working-tree scripts/test-v2-workflow.ps1 blob f841790b9f4879b8511fe0b64e674fc1abfdf91e.

### BLOCKER
- None. B1 (2.2, archive-input-conflict) resolved. B2 and B3 remain resolved from Round 2.

### NOTE
- Independently replayed conflicting change, round, both and input values against the round file and index separately. All eight returned conflict, preserved bytes and left the missing counterpart absent. With prior Round 2 history, valid Round 1 recovery returned resumed then unchanged with identical hashes.
- PowerShell 7 full disposable fixture rerun passed 64 v2 calls and 242 outcome checks. Matched all 89 snapshot entries (1,535,945 bytes) to the export-filtered tracked set, package files and current checkout by size and SHA256. Root snapshot unchanged.
- OpenSpec strict validation and git diff HEAD --check passed. Combined RULES and Skill length was 132 lines. Earlier documentation and policy review remains applicable. All nine tasks satisfied across the three rounds. No board or required formal archive.

### ⚠️ Cannot verify
- Disposable rehearsals exercise the written contract. External host loading and Windows PowerShell 5.1 coverage remain unverified and are outside these acceptance checks.

## 发布前完整独立审查（2026-12-18）

审查者：独立 reviewer 子代理，未参与实施与修复。本次负责人明确要求完整审查及必要修复；既有 Round 1/2、授权恢复与 Round 3 PASS 均保留，不重置计数。

结论：FIX REQUIRED。P2 must-fix：Get-CloseoutCard 的 Focus 分支先于 external-only，聚焦 section 4、无本地项且仅 4.1 现场证据时错误返回 finish。核心规则及设计要求 Wait。独立内存调用复现；其余原有13文件、规范及9任务完整审查无阻塞。严格验证及diff检查通过，核心132/150。既有242检查仅为夹具证据，不能证明真实宿主加载。

## 本次定界修复反馈

按本次用户的必要修复授权，仅修正夹具：closed/external-only先于Focus；保留本地记录缺失时原focus不缩小的用例。新增聚焦仅外部场景，核对Wait五行卡与编号指引及任务/进度字节保持。未修改产品规则。修复后diff空白检查通过。

## 本次修复后独立复验

同一独立 reviewer 返回 PASS：原反例现为 Wait / Gate 4.1 / Alternate none、两项编号选项；本地缺记录仍保留 section 4。新断言核对五行卡和现场任务/进度不变。2.5.0 双语元数据、脱敏历史及diff检查通过。允许归档并提交源码生成候选包；完整H发行验证由另一独立verifier执行，不把旧242检查误称当前最终输入的结果。

## 首次干净候选验证及编码修复

独立verifier对c1a1565干净候选运行PS5.1，63项检查后失败于包含§1的短语匹配；旧日志保留，旧候选停止发布。独立reviewer复现：产品无BOM UTF8文档使用默认Get-Content读时匹配失败，显式UTF8时匹配成功；测试脚本本身有BOM。定界修复仅给两处核心文档读取加-Encoding UTF8，不改规则、系统编码或全局设置。独立reviewer在PS5.1.26100.10248直接执行修复后的16项短语检查全部通过，确认BOM保留且diff仅此读取行，结论PASS。新干净候选的双宿主完整验证另记。
