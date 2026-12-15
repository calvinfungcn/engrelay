# EngRelay 2.4.1 release verification / 发行验证

Date / 日期：2026-12-15。

## Review / 审查

Independent reviewer (GPT-6.1 Sol) passed the complete implementation review and the final release-preparation diff. The controller saved the returned read-only review in implementation-review.md. No blocking product defects were found; both documentation suggestions were addressed. The change is archived at openspec/changes/archive/2026-12-15-refine-v2-checkpoint-cross-wp-and-wait-ux/. Four modified requirements were synchronized, preserving old scenarios; strict validation passed all three main specs.

独立 reviewer（GPT-6.1 Sol）完整实施审查及发布准备复核均 PASS。主代理将其只读审查结果保存在 implementation-review.md。无阻塞产品缺陷；两项文档建议已落实。提案已归档，4 项修改要求已同步且保留旧场景，3 份主规范严格验证通过。

## Candidate / 候选包

Source commit / 源码提交：8d8aed24889e4e5aab000fd87663fa88528c852c。

The clean git archive export excludes source-only OpenSpec and Review records. Its own update-snapshot script generated version 2.4.1 in disposable staging: 89 inventory files, 1,493,630 bytes, plus snapshot.json. The matching snapshot was copied back as release metadata. Canonical core remains 132/150 lines and the v2 projection remains 10 files.

干净 git archive 排除源码专用 OpenSpec 与 Review；仅在一次性暂存目录运行包内 update-snapshot，得到 2.4.1、89 个清单文件、1,493,630 字节及 snapshot.json。匹配的 snapshot 回写为发布元数据。核心仍为 132/150 行，v2 投影仍为 10 文件。

- Snapshot SHA256: 5c6f3698b376839618849f1cd329d087aca53fcbd674d03d6e51a267e1826202
- engrelay-2.4.1.zip: 491,314 bytes
- ZIP SHA256: f694e4f33b8e224c36fba06488fb5a5ed56597fb72ae78f31a756b9a8307f6d3

Independent verifier confirmed the exact file set, every file size/hash, version, absence of sourceRoot/archiveRoot and private/sensitive path candidates. The controller also scanned all 90 candidate files for common token/private-key/credential assignment patterns (zero hits), and checked every hash/size after ZIP extraction. This is a focused redaction check, not an exhaustive secret audit.

独立 verifier 确认精确文件集、逐项大小/哈希、版本、无 sourceRoot/archiveRoot 及敏感路径候选。主代理另扫描 90 文件常见令牌/私钥/凭据赋值模式（零命中），并复核 ZIP 解压后逐项哈希与大小。本次为针对性脱敏检查，不声称穷尽秘密审计。

## Tests / 测试

Independent verifier ran the unmodified v2 suite against this candidate on Windows PowerShell 5.1.26100.10248 (62 calls / 48 checks, exit 0; two optional administrator-only file symlink cases skipped) and PowerShell 7.7.1 (64 calls / 48 checks, exit 0; both symlink cases ran). Windows PowerShell used a process-only PSModulePath correction; no global settings changed.

独立 verifier 对此候选包运行未改动的 v2 套件：Windows PowerShell 5.1.26100.10248 为 62 次调用 / 48 项检查、exit 0（两项需管理员权限的文件符号链接跳过）；PowerShell 7.7.1 为 64 次调用 / 48 项检查、exit 0（两项均执行）。5.1 仅修正测试进程 PSModulePath，未改全局设置。

Both hosts also passed test-public-package.ps1 (exit 0): fresh install, Status, CheckVersion, doctor, uninstall, and owned-file-drift zero-write refusal. Frozen v1.6.1 upgrade was explicitly skipped because no PreviousPackageRoot was supplied. Logs were outside the candidate and redacted; disposable fixtures were cleaned.

两宿主的 test-public-package.ps1 均 exit 0：新安装、Status、CheckVersion、doctor、卸载以及自有文件漂移时零写入拒绝均通过。未提供 PreviousPackageRoot，冻结 v1.6.1 升级明确跳过。日志位于候选包外并脱敏，一次性测试夹具已清理。

## Limits / 限制

External host loading and universal model adherence remain unverified. Fictional drill limits, including earlier scope/risk deviations, remain disclosed in the implementation review. Unchanged manager/profile behavior does not justify replaying all historical suites.

外部宿主加载及所有模型的普遍遵循仍未验证。实施审查保留虚构演练的限制及先前范围/风险偏差披露。未修改管理器/配置档行为，不重跑全部历史套件。
