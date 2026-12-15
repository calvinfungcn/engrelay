# Proposal

## Why

1. **模型凭主观猜测自判“上下文/额度耗尽”而提前停机**：在现代宿主普遍支持自动上下文压缩（auto-compact）且平台尚未给出任何硬限制报错的新会话中，部分模型在仅完成局部代码改动后，仍会主观估算“本会话上下文额度已耗尽”并援引 `Checkpoint` 提前退出，导致完整工作包被人为打断。
2. **下游契约演进引起的同仓旧测试夹具适配被误当成跨包越界，且已关闭上游缺少路由出口**：在单仓多 WP 协作中，当下游 WP 按 OpenSpec 合法变更公共契约（例如将公共契约从旧版双值切换为新版单值）并使同仓已 `[x] done` 上游 WP 的既有测试夹具断言过期时，`board.md` 死板的单文件白名单表述与 `RULES.md` §3.6 的“拒改上游 + 仅面向在预算内或阻塞上游”路由缺失，会导致 `do` 既不敢顺手适配同仓测试夹具，又因上游已 `[x] done`（既非预算内修复也非 `[~] blocked`）而机械落入 `Command: Wait`。
3. **`Command: Wait` 缺乏面向操作者的可执行指引**：当前仅要求在 `NEEDS_CONTEXT` 等场景列选项，其他触发 `Command: Wait` 的路径仍可能只输出 `Command: Wait` 与 `Alternate: none`，使操作者无法直接判断下一步该回复什么授权或运行哪条命令。

## What Changes

1. **收紧 `Checkpoint` 触发条件，禁止模型主观自判额度/上下文耗尽**：
   - 在 `do` 与 `finish` 中明确现代宿主支持自动上下文压缩，模型 MUST NOT 仅凭主观估算自行宣称上下文或平台额度耗尽（即使已完成部分代码修改）。
   - `Checkpoint`（≤15 行）仅允许在两类可核验场景触发：（1）用户显式要求暂停或保存断点；（2）宿主返回真实的不可继续硬限制/终止信号（触发时须在 `Checkpoint` 中如实记录具体的宿主信号原文或错误摘要）。
2. **区分同仓契约测试夹具适配与真跨包上游缺陷，补齐已关闭上游的跨包路由**：
   - 在 `plan` 阶段与看板模板中将 `Repo & Diff Scope` 定义为主要改动边界，避免用排他性文件白名单阻断受本 WP 契约变更波及的同仓测试夹具适配。
   - 在 `do` 阶段明确划分两类场景：
     - **同仓契约测试夹具适配**：当本 WP 按 OpenSpec 合法变更公共契约，导致同一仓库内既有测试夹具或契约断言过期（且不改变上游生产代码逻辑或既定业务行为）时，允许在当前 `do` 中直接同步更新该测试夹具并保留上游其余改动；须在 `wp-XX.md` 显式列出该文件与全量测试通过证据，交由本 WP 独立 `review` 一并审查，不视为越界、也不触发重开已 `[x] done` 上游 WP。
     - **真跨包上游生产缺陷或跨仓修改**：仍拒绝跨 WP 改写上游生产代码并严禁输出自指 `Command: do <change-id> <WP-XX>`，同时补齐全部上游状态路由——上游未关闭且在预算内路由至 `Command: do <change-id> <WP-YY>`（`Alternate: finish <change-id>`）；上游已 `[x] done` 路由至 `Command: finish <change-id>`（通过 §3b.3 Reopen-on-Edit 仅重开受影响验收就地修复）；仅当上游处于未授权或未核验 `[~] blocked` 时输出 `Command: Wait`。
   - 明确 `finish` §3b.3 的 Reopen-on-Edit 针对修复或改变已 `[x] done` 上游生产行为或既有验收的改动；纯为适配下游新契约而更新的同仓旧测试夹具不触发重开已关闭上游 WP。
3. **建立可行动的 `Command: Wait` 契约（Actionable Wait）**：
   - 保持固定五行 `Next Step` 推荐卡字段不变（`Primary`、`Command`、`Axes`、`Gate`、`Alternate`），但规定任意模式只要输出 `Command: Wait`，回复正文紧邻推荐卡前 MUST 提供 **1–3 个带编号的可操作选项或解除条件**（写明可复制的回复话术、所需授权或恢复后应执行的命令），并在 `Gate` 字段写明当前唯一具体卡点，严禁仅输出空泛的 `Command: Wait` + `Alternate: none`。
4. **同步模板、双语文档与虚构目录行为演练**：
   - 微调 `v2/templates/board.md` 与 `v2/templates/wp.md` 中的边界与断点提示（保持 10 文件安装投影不变），同步 `v2/README*.md`、根目录 `README*.md` 与 `CHANGELOG*.md`，并在隔离 `%TEMP%` 虚构项目中完成 4 项独立行为演练；核心规范 `RULES.md + SKILL.md` 严格控制在 `<= 150` 行预算内（预期 `~138–142 / 150` 行）。

## Capabilities

### New Capabilities

（无）

### Modified Capabilities

- `engrelay-v2-relay`: 禁止 `do`/`finish` 主观自判额度或上下文耗尽而写 `Checkpoint` 早退；允许当前 WP 在 `do` 中直接适配因本包契约变更而失效的同仓既有测试夹具、补全已 `[x] done` 上游缺陷路由至 `finish <change-id>` 并优化 `plan` 边界表述；规定所有输出 `Command: Wait` 的场景 MUST 附带 1–3 个带编号的可操作选项或解除指引。

## Impact

- **受影响文件（仅在实施阶段修改）**：
  - 核心规范、统一 Skill 与模板：`payload/docs/ai-collaboration/v2/RULES.md`、`payload/docs/ai-collaboration/v2/skills/engrelay/SKILL.md`、`payload/docs/ai-collaboration/v2/templates/board.md`、`payload/docs/ai-collaboration/v2/templates/wp.md`
  - 双语文档与变更日志：`payload/docs/ai-collaboration/v2/README.md`、`payload/docs/ai-collaboration/v2/README.zh-CN.md`、`README.md`、`README.zh-CN.md`、`CHANGELOG.md`、`CHANGELOG.zh-CN.md`
  - 行为演练验证记录：`docs/reviews/refine-v2-checkpoint-cross-wp-and-wait-ux/`
- **明确不改（Non-Goals）**：
  - 不修改 `workflow-profiles` 与 `collaboration-package` 能力规范。
  - 不修改 `payload/docs/ai-collaboration/v2/scripts/doctor.ps1`、`scripts/manage.ps1`、`scripts/update-snapshot.ps1`、`payload/docs/ai-collaboration/v2/agent-rules.md`（保持 `10/18` 行）、10 文件安装投影、`.ai/relay/CURRENT` 单行结构、`full` 或 `lite`。
  - 不削弱任何 `S/M/H` 独立审查/复验门禁、两轮硬断路器或累计计数继承规则。
  - 本提案阶段不修改任何代码、产品文档或 `snapshot.json`，也不执行 Git 提交、归档或发布。
