# Tasks

## 1. 核心协议分层、公共库与向后兼容脚本实现

- [x] 1.1 迁移并补齐分层 v2 协议：`payload/docs/ai-collaboration/v2/RULES.md`、`skills/engrelay/SKILL.md` 及 `references/{triage-protocol.md,change-review-and-archive.md,edge-cases.md}`；完整恢复 `v2.6.0` 被误删契约（交审前预检与 `never pre-fill PASS`、审查后路由与禁缩小聚焦、`do` 四态退出、`review proposal PASS` 路由、禁并行清单、复合任务勾选边界、不可证明输入重开），验证 `RULES.md + SKILL.md <= 14,336` 字节且非表格/非代码块/非独立 URL 正文单行 `<= 300` 字符。
- [x] 1.2 落地并加固 v2 脚本：`scripts/common.ps1`（规范化 `$Base`）、`scripts/doctor.ps1`（15 文件归属、双门禁与更严格的 `Get-MaxProseLineLength`）、`scripts/stop-hook.ps1`（保留 UTF-8 BOM `EF BB BF`、`-Explain` 诊断模式、将 `common.ps1` dot-source 包入 `try/catch` 确保 fail-open）与 `scripts/relay-ctl.ps1`（`resolve` 损坏 `CURRENT` 拒绝回退与重解析点拦截、`sync-board` 安全分列/动态列寻址/顺序追加、`checkpoint` 活动锚点与真实 15 行上限、`validate-card` 支持 `Wait` + 1–3 编号选项与命令语法校验）。
- [x] 1.3 更新 `scripts/manage.ps1`（以 `-V2Layout` 支持 `current` 15 文件、`v2-legacy-10file` 含/不含 Hook 及 `v2-legacy-no-stop-hook` 9 文件布局升级识别，拒绝篡改布局）与 `scripts/update-snapshot.ps1`（16 文件 `$requiredV2` 投影）。

## 2. 文档同步与双宿主自动化验证

- [x] 2.1 同步双语文档（根目录 `README.md` / `README.zh-CN.md` 保留 `Version 2.6.0` 徽章、`payload/docs/ai-collaboration/v2/README*.md`、`docs/development*.md`），并完善 `.ai/docs/engrelay-v2-optimization-plan-2026-12-22.zh-CN.md` 与 `.ai/docs/engrelay-v2-e2e-verification-runbook.zh-CN.md`。
- [x] 2.2 更新 `scripts/test-v2-workflow.ps1`（保留 UTF-8 BOM `EF BB BF`、双门禁边界、16 条契约短语合集断言、3 份 `references/*.md` 索引断言、9 文件与 10 文件含/不含 Hook 升级测试）与 `scripts/test-v2-relay-ctl.ps1`（核心流程 + 全部边缘回归 + `common.ps1` 缺失 fail-open）；在 `$env:TEMP` 干净 staging 包上于 Windows PowerShell 5.1 与 PowerShell 7 同时跑通 `test-v2-workflow.ps1`、`test-v2-relay-ctl.ps1`、`test-workflow-profiles.ps1` 及真实 `git archive 9923836`（`v2.6.0`）升级验证，并确认根 `snapshot.json` 未修改与 BOM/Parser 全部通过。

## 3. 独立审查与真实宿主验证（外部/独立会话门禁）

- [x] 3.1 由独立于实施者的会话执行 `H` 级代码/规范/文档审查及（若产生 `BLOCKER` 修复）修复后独立验证，覆盖 `1.1`–`2.2` 全部改动与双宿主实测证据。
- [x] 3.2 按 `.ai/docs/engrelay-v2-e2e-verification-runbook.zh-CN.md` 在至少 2 个真实 AI 编程宿主上完成 E2E-01~05 实测并填写记录表（本仓自动化测试不替代真实宿主加载与遵循率验证）。

## Workflow follow-up

- `3.1` 独立 `H` 级审查通过后，由负责人决定是否提交、归档本变更，并按 `docs/development.md` 导出干净暂存包发布下一版本。
