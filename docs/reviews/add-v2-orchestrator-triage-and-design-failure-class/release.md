# EngRelay 2.6.0 release verification / 发行验证

Date / 日期：2026-12-22。

## Review and archive / 审查与归档

Independent complete H review: PASS, delivery rating 4/5, no new must-fix findings. Proposal and implementation histories, rounds 1–6, signatures and owner dispositions are preserved in this directory. Six modified and two added requirements match the synchronized main spec; unrelated requirements, title and Purpose were preserved. All 3 main specs passed strict OpenSpec validation. The change is archived at `openspec/changes/archive/2026-12-22-add-v2-orchestrator-triage-and-design-failure-class/`, with 6/6 tasks complete.

完整独立 H 审查 PASS，交付评分 4/5，无新增必须修复项。本目录保留提案及实施审查历史、Round 1–6、失败签名和负责人裁决。6 项修改、2 项新增要求与主规范一致，未涉及要求、标题和 Purpose 保持完整；3 份主规范严格验证通过。提案已归档，6/6 任务完成。

## Package and provenance / 包与来源

Reviewed source commit: `9a821f810173acaecab244f20b01d54b52781c1b`. A clean `git archive` export was used; its own `scripts/update-snapshot.ps1 -Version 2.6.0 -ForRelease` generated the staging snapshot. Only that verified snapshot was copied back, in commit `892a3c6baea5488e7115c04f487a1f4ee8605b41`. A fresh archive of that commit matches all 91 tested package files by exact file set, byte size and SHA256. Later review-record changes are excluded from installation exports.

经审查源码提交为 `9a821f8`。使用干净 `git archive` 导出，并仅在暂存包内运行包自身快照脚本生成 2.6.0 快照；验证后回填源目录，提交为 `892a3c6`。该提交重新导出的全部 91 个文件与已测试包的文件集合、字节数和 SHA256 完全一致。后续 Review 记录修改按导出规则排除。

- Version: 2.6.0; inventory: 90 files, 1,705,914 bytes, plus `snapshot.json`.
- Snapshot SHA256: `71162cba83a8c0db64bdd5066c87b494693f1671100b72e3cf68829e34f46282`.
- `engrelay-2.6.0.zip`: 538,065 bytes, 91 entries.
- ZIP SHA256: `ce1dd94a6c79fe8fddbf67e0db77a09d98aa99352b10414c10e9450ea3bd6d10`.
- `SHA256SUMS`: 85 bytes, containing the ZIP digest and filename.

The initial unpublished ZIP used backslashes in 77 nested entry names. It was replaced before publication using explicit `ZipArchive` entry names with forward slashes. Independent review confirmed 91 literal paths, zero backslashes or duplicate names, and exact size/hash correspondence for every entry. Package content and snapshot did not change; no product test rerun was needed for this container correction.

首个未发布 ZIP 的 77 个嵌套条目名使用了反斜杠，已在发布前通过显式 `ZipArchive` 正斜杠条目名重封。独立复核确认 91 个字面路径、零反斜杠、零重名，所有条目字节数和哈希均与候选包相符。安装内容及快照未变，此次容器修正无需重跑产品测试。

## Final candidate checks / 最终候选检查

Commands used the staging scripts with `-PackageRoot <candidate>` and separate `-LogPath` files outside the package, in independent script processes with `-NoProfile -ExecutionPolicy Bypass -File`.

- PowerShell 7.7.1 `test-v2-workflow.ps1`: exit 0; 262 calls, 477 checks, 0 failures, no skips.
- Windows PowerShell 5.1.26100.10248, native CP936 `test-v2-workflow.ps1`: exit 0; 260 calls, 477 checks, 0 failures. V2-20 and V2-23 file-symlink cases skipped because administrative symlink privileges were unavailable.
- `test-public-package.ps1`, both hosts: exit 0, 7 calls each. New install/Status/CheckVersion/doctor/uninstall and owned-file-drift zero-write refusal passed. Frozen v1.6.1 upgrade was explicitly skipped because no `PreviousPackageRoot` was supplied.
- All four JSON logs were parsed and checked. An initial PS5 log-read decoding error was resolved by explicit strict UTF-8 reading; both PS5 `ConvertFrom-Json` and Node `JSON.parse` then confirmed the 260/477/0-failure result.
- After testing, all 90 inventory files matched size and SHA256; snapshot and script hashes were unchanged. Both `stop-hook.ps1` and `test-v2-workflow.ps1` retained UTF-8 BOM `EF BB BF`. Core RULES + Skill: 143/150 lines; agent rules: 10/18.

所有命令均使用暂存包脚本及独立进程，日志位于包外。PS7 工作流为 262 次调用、477 项检查；原生 CP936 PS5 工作流为 260 次调用、477 项检查；均 exit 0、零失败。PS5 仅跳过两项需要管理员符号链接权限的用例。双宿主公开包检查均 exit 0、各 7 次调用，覆盖安装、状态、版本、诊断、卸载和文件漂移零写入拒绝；未提供旧包，冻结 v1.6.1 升级明确跳过。四份 JSON 均实际解析；一次 PS5 读取编码问题通过严格 UTF-8 读取解决，不是测试或日志结构失败。测试后完整清单、快照、脚本哈希及 BOM 均保持不变。

## Privacy and limits / 脱敏与限制

Targeted token/private-key checks found 0 matches in the original 26-file source change and the complete candidate. Review histories redact local absolute paths; raw logs, runtime state, caches, backups, OpenSpec and source Review records are excluded from the installation package. These are targeted checks, not an exhaustive secret audit.

原 26 文件源码变更和完整候选包的定向令牌/私钥模式检查均零命中。Review 历史已脱敏本机绝对路径；安装包不含原始日志、运行态、缓存、备份、OpenSpec 或源码专用 Review。这是定向检查，不是穷尽秘密审计。

The existing PS5 CP65001 stdin BOM fail-open limitation remains disclosed as a non-blocking follow-up. Real Codex CLI/Agy/Grok loading, universal LLM adherence and non-Windows execution remain unverified. Fixture and structure checks do not establish actual host loading or business acceptance.

既有 PS5 CP65001 stdin BOM fail-open 限制继续作为非阻塞后续项披露。真实 Codex CLI/Agy/Grok 加载、普遍模型遵循和非 Windows 执行仍未验证；夹具及结构检查不代表实际宿主加载或业务验收。
