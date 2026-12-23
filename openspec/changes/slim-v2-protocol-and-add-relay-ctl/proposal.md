# Proposal

## Why

当前 EngRelay `v2.6.0` 存在三类已核验的结构性瓶颈：
1. **常驻协议字节膨胀与指标异化**：为满足 `RULES.md + SKILL.md <= 150` 逻辑行硬预算，核心规则被压缩为平均超过 400 字节/行的长段落（实测 `RULES.md` 73 行 / 32,111 字节 + `SKILL.md` 70 行 / 25,698 字节 = **57,809 字节**），削弱模型指令遵循率与人类可读性。
2. **机械状态编辑依赖 Prompt 手工维护**：解析 `<change-id>` / `CURRENT`、同步 `board.md`（表格状态、Mermaid 节点、顶部百分比、`Progress Ledger`）、生成合法 `Checkpoint` 以及校验五行 `Next Step` 卡均依赖大模型手工拼写，易出现算术或格式漂移。
3. **v2 脚本公共逻辑重复与排障成本偏高**：`doctor.ps1` 与 `stop-hook.ps1` 重复实现严格 UTF-8、安全路径与 `Trigger` 校验；`stop-hook.ps1` 缺少离线诊断模式，真实宿主 payload 排查困难。

此外，先前 worktree 原型（`1699b79`）在尝试落地时存在阻塞性回归：遗漏对既有 `v2.5.0–v2.6.0` 10 文件布局的升级兼容、核心瘦身时误删部分 `v2.6.0` 契约、`relay-ctl.ps1` 存在 Fail-Closed 与行数校验漏洞、`stop-hook.ps1` 未保护 `common.ps1` 加载失败场景，且未同步 OpenSpec 规范与既有测试。本变更将这些改动修好并正式转正。

## What Changes

- **P0 — 核心规则分层与字节/行长双门禁（零契约丢失）**：
  - 将常驻核心 `docs/engrelay/RULES.md` + `docs/engrelay/skills/engrelay/SKILL.md` 瘦身为清晰短句，预算从单一 `<= 150` 行升级为双门禁：**合计 `<= 14,336` 字节（14 KB）** 且 **非表格/非代码块/非独立 URL 行的正文单行 `<= 300` 字符**。
  - 拆出三份按需加载参考文档至 `docs/engrelay/references/`：`triage-protocol.md`、`change-review-and-archive.md`、`edge-cases.md`，完整保留 `v2.6.0` 全部既有行为契约（含交审前预检与 `never pre-fill PASS`、审查后精确路由、`do` 四态退出、`review proposal PASS` 路由、`parallel checklist` 禁令及不可证明输入重开规则）。
  - 重构根目录 `README.md` / `README.zh-CN.md` 首屏结构并同步 `payload/docs/ai-collaboration/v2/README*.md`、`docs/development*.md`。
- **P1 — 确定性零依赖工具 `relay-ctl.ps1` 与 `stop-hook.ps1 -Explain`**：
  - 新增纯 PowerShell（PS 5.1 / PS 7 零外部依赖）工具 `docs/engrelay/scripts/relay-ctl.ps1`，提供 4 个原子子命令：`resolve`、`sync-board`、`checkpoint`、`validate-card`，并修复 Fail-Closed（损坏 `CURRENT` 拒绝回退、候选扫描拒绝重解析点、`checkpoint` 核验活动锚点与真实换行数 `<= 15`、`sync-board` 反引号安全分列与表头动态寻列及 `Progress Ledger` 顺序追加、`validate-card` 支持 `Command: Wait` 配 1–3 编号选项及 `Command:` 语法校验）。
  - 为 `docs/engrelay/scripts/stop-hook.ps1` 新增 `-Explain` 离线诊断开关（输出结构化判定阶段 JSON），并保留 UTF-8 BOM（`EF BB BF`）。
  - 完善 `.ai/docs/engrelay-v2-e2e-verification-runbook.zh-CN.md`（补充 staging 构建步骤、修正 E2E-03 命令、新增 E2E-05 `v2.6.0` 升级回归用例）。
- **P2a — v2 共享脚本库 `common.ps1` 与向后兼容升级**：
  - 新增 `docs/engrelay/scripts/common.ps1`，由 `doctor.ps1`、`stop-hook.ps1`、`relay-ctl.ps1` 共享（`stop-hook.ps1` 将 dot-source 包入 `try/catch`，依赖缺失时仍严格 fail-open 输出允许/Agy `{}`）。
  - v2 投影扩展为 15 个部署文件（源码投影 16 文件含 `agent-rules.md`），同步更新 `scripts/manage.ps1` 与 `scripts/update-snapshot.ps1`。
  - 在 `scripts/manage.ps1` 中通过 `-V2Layout` 支持三层布局识别：`current`（15 文件）、`v2-legacy-10file`（`v2.5.0–v2.6.0`，同时兼容无 Hook 与已启用 `-StopHookTarget`）、`v2-legacy-no-stop-hook`（`v2.0.0–v2.4.1`，9 文件无 `stop-hook.ps1`），保持对篡改指纹或未知布局的零写入拒绝。
- **回归测试补强**：
  - 更新 `scripts/test-v2-workflow.ps1`（保留 UTF-8 BOM）：校验双门禁边界、校验全部 16 条契约短语在协议合集内完整存在、验证 9 文件与 10 文件（含/不含 Hook）旧版升级路径及篡改拒绝。
  - 新增 `scripts/test-v2-relay-ctl.ps1`：覆盖核心流程、Fail-Closed 边界及 `common.ps1` 缺失时的 `stop-hook.ps1` fail-open 行为。

## Out of Scope / Non-Goals

- 不引入常驻运行时调度器、依赖图引擎或自动唤醒/后台 Agent 管理器。
- 本变更不将 `scripts/manage.ps1` 拆分为 `scripts/lib/`，不剥离冻结的 `full`/`lite` 配置（留待 `v3.0` 单独规划）。
- 本变更不收录真实宿主导出的 Golden Transcript Fixtures，不新增 `docs/package-lifecycle*.md` 或 `docs/verification-boundaries*.md`。
- 本变更不改写根目录 `snapshot.json`，不执行提交、归档、真实项目部署或对外发布。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

- `engrelay-v2-relay`：将 150 行单门禁升级为 `<= 14,336` 字节 + 正文单行 `<= 300` 字符双门禁及按需 `references/` 分层；为 `stop-hook.ps1` 增加 `-Explain` 诊断模式与 `common.ps1` 缺失 fail-open；新增确定性零依赖工具 `relay-ctl.ps1` 契约。
- `workflow-profiles`：扩展 v2 部署集合为 15 文件（含 `common.ps1`、`relay-ctl.ps1` 与 `references/*.md`），并要求 `manage.ps1` 同时兼容 `v2.0–v2.4.1`（9 文件）与 `v2.5.0–v2.6.0`（10 文件，含/不含 `-StopHookTarget`）旧版布局升级。

## Impact

- **受影响文件**：`payload/docs/ai-collaboration/v2/{RULES.md,skills/engrelay/SKILL.md,README.md,README.zh-CN.md,references/*.md,scripts/common.ps1,scripts/doctor.ps1,scripts/stop-hook.ps1,scripts/relay-ctl.ps1}`、`scripts/{manage.ps1,update-snapshot.ps1,test-v2-workflow.ps1,test-v2-relay-ctl.ps1}`、`README.md`、`README.zh-CN.md`、`docs/{development.md,development.zh-CN.md}`。
- **兼容性**：保留现有安装路径、受管标记、Skill 名称、manifest v2、`.ai/relay/` 运行态结构及 `full`/`lite` 配置不变；旧版 v2 9 文件与 10 文件安装均可平滑升级。
- **风险分级**：`H`（涉及安装升级投影、`stop-hook.ps1` 守卫、路径安全与协议契约），实施完成后须由独立会话执行 `H` 级代码/规范审查与必要的修复后独立验证；外部真实宿主 E2E 仍需在目标宿主单独执行记录。
