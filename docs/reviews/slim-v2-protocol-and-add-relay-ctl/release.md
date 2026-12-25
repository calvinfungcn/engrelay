# EngRelay 2.7.0 release verification / 发行验证

Date / 日期：2026-12-25。

## Review and archive / 审查与归档

Independent H review passed across two gates: Round 2 implementation review (`PASS` on tasks `1.1–2.2` and `3.1`) and task `3.2` real-host E2E evidence review (`PASS` on `E2E-01` through `E2E-05` across Grok CLI, Cursor, Agy CLI, and Codex CLI, plus Windows PowerShell 5.1 and PowerShell 7.5.13). Two modified and one added requirement in `engrelay-v2-relay` plus one modified requirement in `workflow-profiles` were synchronized into the main specs. The change is archived at `openspec/changes/archive/2026-12-25-slim-v2-protocol-and-add-relay-ctl/`, with all tasks complete.

独立 H 级审查分两阶段通过：Round 2 实施审查（任务 `1.1–2.2` 与 `3.1` 通过）以及任务 `3.2` 真实宿主 E2E 证据复核（覆盖 Grok CLI、Cursor、Agy CLI、Codex CLI 与 Windows PowerShell 5.1 / PowerShell 7.5.13 的 `E2E-01` 至 `E2E-05` 全部通过）。`engrelay-v2-relay` 的 2 项修改与 1 项新增要求以及 `workflow-profiles` 的 1 项修改要求已同步至主规范；提案已归档至 `openspec/changes/archive/2026-12-25-slim-v2-protocol-and-add-relay-ctl/`，全部任务完成。

## Package and provenance / 包与来源

Reviewed source commit (archive + release metadata): `300d609e00de3980df3d75edcd06ff213e62af4f` (fast-forward merged onto `main` from `c5090f8cd343466298e564678a2007ccfbcd8e4c`). A clean `git archive` export was used; its own `scripts/update-snapshot.ps1 -Version 2.7.0 -ForRelease` generated the staging snapshot. Only that verified `snapshot.json` was copied back, in commit `b640a332b38e0c57b89e4bb2b081c64a6517d1f0`. A fresh `git archive` of `b640a33` matches all 97 tested package files (96 inventory files + `snapshot.json`) by exact file set, byte size, and SHA256. This release record under `docs/reviews/` is excluded from installation exports via `.gitattributes`.

经审查源码提交（含归档与发行元数据）为 `300d609`（基于已审候选 `c5090f8` 快进合并至 `main`）。使用干净 `git archive` 导出，并仅在暂存包内运行包自身快照脚本生成 2.7.0 快照；验证后回填 `snapshot.json`，提交为 `b640a33`。该提交重新导出的全部 97 个文件（96 项清单文件 + `snapshot.json`）与暂存包的文件集合、字节数及 SHA256 完全一致。本 `docs/reviews/` 发布记录按 `.gitattributes` 规则不进入安装包导出。

- Version: 2.7.0; inventory: 96 files, 1,728,032 bytes, plus `snapshot.json`.
- Snapshot SHA256: `1e8cb81b319b6c8b15472bd2c3a0b03234c5dd14dbf56f9c475c95d6d26a30d5`.
- `engrelay-2.7.0.zip`: 545,646 bytes, 97 entries (explicit `ZipArchive` forward-slash entry names, 0 backslash entries, 97 unique literal paths).
- ZIP SHA256: `f3853726c09475b5a788ba26ee5ae5e5280420b74a83f285d1155e274af85a3e`.
- `SHA256SUMS`: 85 bytes, containing the ZIP digest and filename.

## Final candidate checks / 最终候选检查

- Core protocol budget on final `2.7.0` package: `RULES.md` = 9,075 bytes, `SKILL.md` = 3,316 bytes, total = 12,391 bytes (`<= 14,336` bytes ceiling).
- Encoding checks: `payload/docs/ai-collaboration/v2/scripts/stop-hook.ps1` and `scripts/test-v2-workflow.ps1` retain UTF-8 BOM (`EF BB BF`).
- `test-public-package.ps1` on final `b640a33` clean archive (Windows PowerShell 5.1.26100.10248): exit 0; `new-install-status-doctor-uninstall` PASS, `owned-file-drift-zero-write-refusal` PASS, `frozen-161-codex-upgrade-status-doctor-uninstall` SKIP (no `PreviousPackageRoot` supplied); `snapshotSha256` verified against `1e8cb81b...`.
- Full automated regression suites verified on reviewed implementation (`c5090f8`, identical runtime scripts & payload) across Windows PowerShell 5.1 and PowerShell 7.5.13: `test-v2-relay-ctl.ps1` (39 assertions), `test-v2-workflow.ps1` (507 checks, including legacy 9-file `v2.0–v2.4.1` and 10-file `v2.5.0–v2.6.0` upgrades with and without stop hooks), and `test-workflow-profiles.ps1` (29 checks), all exit 0.
- Real-host E2E (`E2E-01`–`E2E-05`): verified Stop Hook self-referential early-exit interception (`decision: block`), `relay-ctl.ps1` checkpoint write/resume (6-line checkpoint block) and 19-line overflow zero-write refusal, Round-1 `design` failure-class block on non-finitely-verifiable proposal rules, and clean `v2.6.0` -> `v2.7.0` upgrades (both hook-less and `codex,agy` hook layouts preserving user config, runtime state, and custom hooks).

最终 `2.7.0` 包核心协议字节数：`RULES.md` 9,075 字节、`SKILL.md` 3,316 字节、合计 12,391 字节（低于 `14,336` 字节上限）；`stop-hook.ps1` 与 `test-v2-workflow.ps1` 保持 UTF-8 BOM（`EF BB BF`）。最终 `b640a33` 干净导出在 Windows PowerShell 5.1 下通过 `test-public-package.ps1`（exit 0，安装/状态/版本/诊断/卸载与篡改零写入拒绝全部通过）。与 `b640a33` 运行时脚本和载荷字节完全一致的已审提交 `c5090f8` 已在 Windows PowerShell 5.1 与 PowerShell 7.5.13 下通过全量回归套件（`test-v2-relay-ctl.ps1` 39 项断言、`test-v2-workflow.ps1` 507 项检查、`test-workflow-profiles.ps1` 29 项检查）及真实宿主 `E2E-01`–`E2E-05` 验证。

## Privacy and limits / 脱敏与限制

Tracked diffs since `v2.6.0` (`9923836`) were scanned for local workspace paths, user profile paths, and internal repository identifiers with 0 matches. Local E2E evidence bundles, raw host transcripts, runtime state, and `.ai/release/` staging outputs remain untracked and excluded from the repository and installation ZIP.

自 `v2.6.0`（`9923836`）以来的全部受跟踪变更已执行定向脱敏扫描（本机路径、用户目录与私有项目标识），均零命中。本地 E2E 证据包、原始宿主记录、运行态与 `.ai/release/` 暂存产物均未受跟踪且不进入仓库与安装压缩包。

Non-Windows execution and universal adherence across all third-party LLM providers remain outside the automated test boundary; the existing Windows PowerShell 5.1 CP65001 stdin BOM fail-open behavior remains documented as a known limitation.

非 Windows 平台执行与所有第三方模型的普遍遵循仍不在自动化测试边界内；既有 Windows PowerShell 5.1 CP65001 stdin BOM fail-open 行为继续作为已知限制保留披露。
