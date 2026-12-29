# EngRelay 2.8.0 release verification / 发行验证

Date / 日期：2026-12-28。

## Scope / 变更范围

Minor release adding read-only exit-readiness assessment, three-layer hook/Skill discovery diagnostics, and v2 install/upgrade preview alongside Stop Hook turn-bounded intent extraction and shared card-parsing fixes:
- Turn-bounded current-intent extraction (`common.ps1` `Resolve-EngRelayTurnContext`): skips host-injected envelopes (e.g., `<skill>`, `<environment_context>`) within the active turn boundary, prioritizes current-turn transcript user events over stale inline `user_prompt`, and fails open on `turn_mismatch` and `<turn_aborted>`.
- Shared five-line card/command parser across `relay-ctl.ps1` and `stop-hook.ps1`: consistently enforces 1–3 numbered options before `Command: Wait` and treats `do <id> <WP-XX> <-> finish <id>` renaming as a self-loop only when `board.md` proves `<WP-XX>` is the sole remaining unfinished (`todo`/`in_progress`) WP.
- Read-only `relay-ctl.ps1 -Action check-exit` exit-readiness assessment (pause/hard-limit → local blocker → remaining/stale mapped acceptance → restart wait → review/close → `unknown`), three-layer `doctor.ps1` hook/Skill discovery (`managed` / `discovered_custom` / `observed_loading=unknown` without executing or echoing custom commands), and read-only `manage.ps1 -Action Install|Upgrade -WorkflowProfile v2 -Preview`.
- Synchronized `RULES.md`, `SKILL.md`, `references/edge-cases.md`, bilingual READMEs, `openspec/specs/engrelay-v2-relay/spec.md`, and P0/P1 regression suites (`test-v2-relay-ctl.ps1`, `test-v2-workflow.ps1`).

本次次版本发行在修复 Stop Hook 轮次定界与共享卡片解析的同时，新增只读退出就绪判定、三层 Hook/Skill 发现诊断与 v2 安装/升级预览：
- Stop Hook 轮次定界与当前意图提取（`common.ps1` `Resolve-EngRelayTurnContext`）：在当前轮边界内跳过宿主注入信封（如 `<skill>`、`<environment_context>`），令同轮 transcript 真实用户事件覆盖过期内联 `user_prompt`，并对 `turn_mismatch` 与 `<turn_aborted>` fail-open 放行。
- 统一 `relay-ctl.ps1` 与 `stop-hook.ps1` 共享五行卡片与命令解析器：`Command: Wait` 在两处一致要求前置 1–3 条编号选项；仅当 `board.md` 证明 `<WP-XX>` 为唯一剩余未完成（`todo`/`in_progress`）WP 时，才将 `do <id> <WP-XX> <-> finish <id>` 改名回指判为自指回环。
- 新增只读 `relay-ctl.ps1 -Action check-exit` 退出就绪判定、`doctor.ps1` 三层 Hook/Skill 发现诊断（`managed` / `discovered_custom` / `observed_loading=unknown`，不执行不回显自定义命令），以及只读 `manage.ps1 -Action Install|Upgrade -WorkflowProfile v2 -Preview`。
- 同步更新 `RULES.md`、`SKILL.md`、`references/edge-cases.md`、双语 README、`openspec/specs/engrelay-v2-relay/spec.md` 与 P0/P1 回归测试。

## Package and provenance / 包与来源

Source commit (features, fixes & 2.8.0 metadata): `34189fbecf8c4032074eca96b6da173d30cba7c0`. A clean `git archive` export was used; its own `scripts/update-snapshot.ps1 -Version 2.8.0 -ForRelease` generated the staging snapshot. Only that verified `snapshot.json` was copied back in commit `b6e46aa2c3943e1884771ac3b72a4a52f9a8c33e`. A fresh `git archive` of `b6e46aa` matches all 97 tested package files (96 inventory files + `snapshot.json`) by exact file set, byte size, and SHA256. This release record under `docs/reviews/` is excluded from installation exports via `.gitattributes`.

源码提交（功能、修复与 2.8.0 元数据）为 `34189fb`。使用干净 `git archive` 导出，并仅在暂存包内运行包自身快照脚本生成 2.8.0 快照；验证后回填 `snapshot.json`，提交为 `b6e46aa`。该提交重新导出的全部 97 个文件（96 项清单文件 + `snapshot.json`）与暂存包的文件集合、字节数及 SHA256 完全一致。本 `docs/reviews/` 发布记录按 `.gitattributes` 规则不进入安装包导出。

- Version: 2.8.0; inventory: 96 files, 1,855,828 bytes, plus `snapshot.json`.
- Snapshot SHA256: `c21223ba08ab5f42eb97d9ab70cf052c1058a3a38bb6df945c0539debcf9f142`.
- `engrelay-2.8.0.zip`: 573,928 bytes, 97 entries (explicit `ZipArchive` forward-slash entry names, 0 backslash entries, 97 unique literal paths).
- ZIP SHA256: `2f4d8b0259a924e02328eb594d6f5b1d40d255de2897cb603d68495c7ed13d19`.
- `SHA256SUMS`: 85 bytes, containing the ZIP digest and filename.

## Final candidate checks / 最终候选检查

- Core protocol budget on final `2.8.0` package: `RULES.md` = 10,537 bytes (max line 96 chars), `SKILL.md` = 3,412 bytes (max line 87 chars), total = 13,949 bytes (`<= 14,336` bytes ceiling; `<= 300` chars/line).
- Syntax & encoding checks: all 7 modified `.ps1` scripts parsed with 0 Windows PowerShell 5.1 syntax errors (`scripts/test-v2-workflow.ps1` retains UTF-8 BOM for non-ASCII literals; the other 6 modified scripts are pure ASCII).
- `test-public-package.ps1` on final `b6e46aa` clean archive (Windows PowerShell 5.1.26100.10248): exit 0; `new-install-status-doctor-uninstall` PASS, `owned-file-drift-zero-write-refusal` PASS, `frozen-161-codex-upgrade-status-doctor-uninstall` SKIP (`PreviousPackageRoot` not supplied); `snapshotSha256` verified against `c21223ba...`.
- Note on sandboxed junction tests: `test-v2-workflow.ps1`, `test-workflow-profiles.ps1`, and `test-v2-relay-ctl.ps1` include Windows Junction security tests (`New-Item -ItemType Junction`) that require an unsandboxed local Windows shell; run all three suites against the extracted `engrelay-2.8.0.zip` before pushing the tag/release.

最终 `2.8.0` 包核心协议字节数：`RULES.md` 10,537 字节（最长行 96 字符）、`SKILL.md` 3,412 字节（最长行 87 字符）、合计 13,949 字节（低于 `14,336` 字节上限、单行低于 `300` 字符）；全部 7 个修改 `.ps1` 脚本 PS 5.1 语法解析 0 错（含非 ASCII 的 `test-v2-workflow.ps1` 保持 UTF-8 BOM，其余 6 个为纯 ASCII）。最终 `b6e46aa` 干净导出在 Windows PowerShell 5.1 下通过 `test-public-package.ps1`（exit 0，安装/状态/版本/诊断/卸载与篡改零写入拒绝全部通过）。因受限沙箱环境禁止创建 Windows Junction，`test-v2-workflow.ps1`、`test-workflow-profiles.ps1` 与 `test-v2-relay-ctl.ps1` 需在本机非沙箱终端针对解压后的 `engrelay-2.8.0.zip` 复跑确认后再对外推送。

## Privacy and limits / 脱敏与限制

Tracked diffs since `v2.7.1` (`66ac457`) were scanned for local workspace paths, user profile paths, and internal repository identifiers with 0 matches. Local `.ai/release/` staging outputs remain untracked and excluded from the repository and installation ZIP.

自 `v2.7.1`（`66ac457`）以来的全部受跟踪变更已执行定向脱敏扫描（本机路径、用户目录与私有项目标识），均零命中。本地 `.ai/release/` 暂存产物未受跟踪且不进入仓库与安装压缩包。
