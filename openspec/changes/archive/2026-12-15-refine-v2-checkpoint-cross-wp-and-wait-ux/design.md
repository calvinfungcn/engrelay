# Design

## Context

- 现行发布基线为 `2.4.0`，`payload/docs/ai-collaboration/v2/RULES.md`（67 行）与 `payload/docs/ai-collaboration/v2/skills/engrelay/SKILL.md`（65 行）合计 **`132/150` 行**（尚余 18 行硬预算缓冲），`payload/docs/ai-collaboration/v2/agent-rules.md` 占 `10/18` 行，安装投影固定为 10 个文件，`.ai/relay/CURRENT` 为单行变更指针，`doctor.ps1` 只读巡检运行态目录。
- 变更动机与需求契约见 [proposal.md](proposal.md) 与 [spec.md](specs/engrelay-v2-relay/spec.md)。本设计在**不改 10 文件安装投影、不改 `doctor.ps1` / `CURRENT` 单行结构、不放松 §1 `H` 风险门禁与两轮硬断路器**的前提下，解决自判上下文耗尽早退、同仓契约测试夹具卡死与已关闭上游路由缺失、`Command: Wait` 缺乏可执行指引三类真实体验痛点。

## Goals / Non-Goals

**Goals:**
1. 为 `do` 与 `finish` 建立可核验触发的 `Checkpoint` 边界：禁止模型在无用户暂停指令且无宿主硬限制信号时凭主观估算自判上下文或额度耗尽。
2. 清晰区分“本 WP 契约变更引起的同仓测试夹具适配”与“真跨包上游生产代码缺陷”，并补齐上游已 `[x] done` 时的跨包路由（直指 `finish <change-id>` 而非无出口的 `Wait`），同步弱化 `plan` 模板中易引发机械锁死的排他文件名表述。
3. 为所有触发 `Command: Wait` 的退出路径建立统一的“可行动 Wait（Actionable Wait）”回复契约，使操作者无需猜测即可复制话术或命令推进。
4. 严格把 `RULES.md + SKILL.md` 控制在 `<= 150` 行硬预算内（目标 `~138–142 / 150` 行）。

**Non-Goals:**
- 不新增独立命令、子模式或 Skill 名称；不修改 `agent-rules.md`、`doctor.ps1`、`manage.ps1`、`update-snapshot.ps1`、`full` 或 `lite`。
- 不允许将 `do` 中“同仓契约测试夹具适配”扩展为静默修改上游生产代码、跨仓越界修改或弱化原有测试断言。
- 不改变 `Next Step` 卡片固定的五行结构（`Primary`、`Command`、`Axes`、`Gate`、`Alternate`）。

## Decisions

### Decision 1 — 禁止自判额度/上下文耗尽（Verified-Trigger-Only Checkpoint）

在 `do` 与 `finish` 执行车道，触发 `Checkpoint` 与继续推进的边界按可核验证据严格划分：

| 场景 | 允许状态 | 必须动作 | `Next Step` `Command` |
| --- | --- | --- | --- |
| **有剩余本地可执行工作（含已完成部分代码修改）**，既无用户显式暂停，也无宿主硬限制信号 | 必须继续执行（宿主支持自动上下文压缩） | 严禁凭主观估算自判“上下文/额度耗尽”并写 `Checkpoint` 早退；继续完成本 WP 剩余本地实现与测试 | 完成后转 `review` / `review change` / 空门禁直关 |
| **用户显式要求暂停/保存断点**，或**宿主返回真实的不可继续硬限制/终止信号** | 合法断点暂停 | 写入 `<= 15` 行 `Checkpoint`（其中因宿主信号触发时 MUST 如实写明具体的宿主错误/限制提示，不凭主观猜测），不触发审查 | `do <change-id> <WP-XX>`、`finish <change-id>`（聚焦时保留 `scope: <selector>`） |
| **本地无法推导的真业务歧义 / 关键外部前置缺失** | `NEEDS_CONTEXT` / 阻塞等待 | 在回复中给出 1–3 个带编号的可操作选项或确切缺失前置，不写循环自指命令 | `Command: Wait` |

- **设计理由**：此前规则只禁用了“零产品改动只调研早退”，导致模型一旦改过几个文件便可借主观“上下文快满”合法早退。显式点明现代宿主具备自动压缩能力并要求仅凭可核验触发（用户暂停或宿主硬信号）写断点，可堵住保守早退灰区，同时完整保留真正切平台接力的能力。

### Decision 2 — 同仓契约测试夹具适配 vs 真跨包上游缺陷路由

针对单仓多 WP 下常见的下游契约切换引发既有测试失败场景，建立二元判定与全状态路由表：

| 问题性质 | 判定标准 | `do` 阶段动作 | `Upstream` 处理与 `Next Step` |
| --- | --- | --- | --- |
| **同仓契约测试夹具适配** | 仅因当前 `WP-XX` 按 OpenSpec 合法变更公共契约（例如字段/枚举从旧版双值切换为新版单值），导致同一仓库内既有测试文件的夹具/断言过期，**不修改上游生产逻辑或既有业务语义** | 在当前 `do` 会话中**直接同步更新**该过期测试夹具（保留上游其余改动），重跑全量测试通过，并在 `wp-XX.md` 显式列出该文件与验证证据 | **不重开**已 `[x] done` 上游 WP；由本 WP 独立 `review <change-id> <WP-XX>`（或空门禁直关）一并审查 |
| **真跨包上游生产缺陷 / 跨仓修改** | 定位到上游 `WP-YY` 的**生产代码/业务行为缺陷**，或需要修改**另一独立仓库**中的上游代码 | 拒绝越界编辑上游生产代码，记录证据后停在未完成态，严禁输出自指 `Command: do <change-id> <WP-XX>` | 按 `WP-YY` 状态完整分流：未关闭且在预算内 → `Command: do <change-id> <WP-YY>`（`Alternate: finish <change-id>`）；已 `[x] done` → **`Command: finish <change-id>`**（按 §3b.3 Reopen-on-Edit 仅重开受影响验收就地修复）；仅当 `WP-YY` 处于未授权/未核验 `[~] blocked` → `Command: Wait`（附编号选项） |

- **配套模板调整**：
  - 在 `RULES.md` §2.2、`SKILL.md` `Mode: plan` 及 `templates/board.md` 的 `Repo & Diff Scope` 中明确其定位为“主要边界（primary boundary）”，避免在 `board.md` 中使用排他性措辞将受契约演进波及的同仓测试夹具锁死。
  - 在 `RULES.md` §3b.3 中明确：Reopen-on-Edit 仅针对“修复或改变已 `[x] done` 上游生产行为或既有验收”的情况；纯为适配下游新契约而同步更新的同仓旧测试夹具不触发重开已关闭上游 WP。
- **替代方案与舍弃原因**：曾考虑一旦触及上游 WP 所属测试文件就一律走 `finish` 并触发 §3b.3 重开上游 WP。该方案会把已通过独立审查和复验的大权重上游 WP 机械打回重审，造成高昂的无效返工成本；在“不改上游生产逻辑、明确记录 diff 并接受本 WP 独立 `review` 审查”的前提下直接允许同仓夹具适配，既守住独立审查边界又避免无谓重开。

### Decision 3 — 可行动 `Command: Wait`（Actionable Wait）契约

- 保持五行 `Next Step` 推荐卡的现有格式与解析兼容性不变。
- 在 `RULES.md` §6.1 与 `SKILL.md`（及 `templates/wp.md` 提示语）增加统一约束：无论处于 `do`、`finish`、`review`、`review proposal|change` 还是 `fix proposal|change`，**只要推荐卡的 `Command` 为 `Wait`**，回复正文紧邻推荐卡前 **MUST 列出 1–3 个带编号（`1.` / `2.` / `3.`）的可操作选项或解除步骤**，每项写明操作者应回复的具体授权/拍板话术（如直接回复 `(a)`、回复授权修改某测试夹具继续 `do`、或切换至 `finish <change-id>`）或恢复环境后应执行的命令，且 `Gate` 写明当前唯一卡点。
- **设计理由**：把原先仅局部用于 `NEEDS_CONTEXT` 的“列 1–3 个选项”推广为所有 `Command: Wait` 出口的硬不变量，彻底消除“只给 `Command: Wait` + `Alternate: none` 让用户不知所措”的盲区。

### Decision 4 — 150 行硬预算分配（Line Budget Plan）

- 当前基线：`RULES.md`（67 行）+ `SKILL.md`（65 行）= **`132/150` 行**（剩余 18 行缓冲）。
- 预计修订后目标：**`138–142 / 150` 行**（仍留 8–12 行安全缓冲）：
  - `RULES.md`（`67 → ~71` 行）：
    - §2.2 明确 `Repo & Diff Scope` 为主要边界（不排斥同仓契约测试夹具适配）；
    - §3.4 & §3b.4 写明“宿主支持自动压缩，禁止凭主观估算自判上下文/额度耗尽；`Checkpoint` 限用户暂停或可核验宿主硬信号（并记录信号）”；
    - §3.6 拆分同仓契约测试夹具适配（在当前 `do` 直接完成并写明证据）与真上游生产缺陷（补齐 `[x] done` → `finish <change-id>`，`[~] blocked` → `Wait`）；
    - §3b.3 明确纯适配下游契约的旧测试夹具不触发重开上游 `[x] done` WP；
    - §6.1 增加任意 `Command: Wait` 必须紧邻附带 1–3 个带编号可操作选项与具体 `Gate` 的统一约束。
  - `SKILL.md`（`65 → ~69` 行）：
    - `Mode: plan`、`Mode: do`、`Mode: finish` 与 `Mode: review` 同步收口上述规则，确保从单一入口加载即可执行一致行为。
  - `templates/board.md`（32 行）与 `templates/wp.md`（43 行）不在 150 行硬预算内，微调其占位提示词以在产物创建与续跑时强化引导。

## Risks / Trade-offs

- **[Risk] 允许 `do` 直接适配同仓过期测试夹具，可能被个别模型滥用去篡改无关测试断言或掩盖真实上游 bug** → **Mitigation**: 严格限定适用条件为“仅因当前 WP 按 OpenSpec 合法变更契约直接导致的同仓既有测试夹具/契约断言过期，且不修改任何上游生产代码或既定业务行为”；要求在 `wp-XX.md` 显式列出该文件与全量测试结果，接受独立 `review`（及 `H` 级复验）审查；若发现实际需改上游生产逻辑则仍按真跨包缺陷拒改并路由。
- **[Risk] 禁止模型主观自判“上下文耗尽”后，极端小窗口平台在报错前未能提前写断点** → **Mitigation**: 保留“用户显式说保存断点”与“宿主返回真实硬限制信号”两条合法通道；在当前普遍具备自动上下文压缩的宿主下，禁止凭主观猜测早退远比偶发手动断点更省成本且避免半成品打断。
- **[Risk] 核心行预算逼近 150 行** → **Mitigation**: 优先在原条文中精炼替换措辞，控制在 `<= 142/150` 行，并以 `scripts/test-v2-workflow.ps1` 的硬门禁自动校验 `coreLines <= 150`。

## Migration Plan

- 本变更零结构迁移：`doctor.ps1`、`.ai/relay/CURRENT` 单行结构、`manifest.json`、10 文件安装投影及 `full`/`lite` 均完全不变。
- 实施完成后，已有项目执行 `manage.ps1 -Action Upgrade` 即可同步新的规则、Skill、模板与双语文档，保留既有 `.ai/relay/` 运行态与 `docs/engrelay.config.md`。
