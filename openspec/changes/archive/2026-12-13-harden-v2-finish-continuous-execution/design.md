# Design

## Context

- 现行发布基线为 `2.3.0`，`payload/docs/ai-collaboration/v2/RULES.md`（66 行）与 `payload/docs/ai-collaboration/v2/skills/engrelay/SKILL.md`（65 行）合计 **`131/150` 行**（尚余 19 行预算），`agent-rules.md` 占 `10/18` 行，安装投影固定为 10 个文件，`.ai/relay/CURRENT` 为单行变更指针，`doctor.ps1` 只读巡检 `board.md`、`review-*.md` 与 `finish.md`。
- 变更动机与需求契约见 [proposal.md](proposal.md) 与 [spec.md](specs/engrelay-v2-relay/spec.md)。本设计在**不改 10 文件安装投影、不改 `doctor.ps1` / `CURRENT` 单行结构、不放松 §1 `H` 风险下限与 Reopen-on-Edit** 的前提下，解决执行早退、`> L` / 外部缺项阻断及聚焦范围收口问题。

## Goals / Non-Goals

**Goals:**
1. 为 `do` 与 `finish` 建立可核验的反防御性早退契约：区分“本地可继续编码测试”“真实额度断点”“真实关键路径歧义/阻塞（`Command: Wait`）”三种状态，杜绝“零改码只调研就写 `Checkpoint` 回指自身”。
2. 明确无关外部环境缺项不可阻断本机编码与隔离测试（外部缺项标 `⚠️` 留未勾），理顺无 `plan` 直出 `> L` / 跨仓前置建议与 `finish` 连续执行。
3. 引入轻量可选聚焦语法 `finish [<change-id>] [scope: <selector>]` 与 Fail-Closed `<change-id>` 解析防错，避免拼写错误静默回退到 `CURRENT`。

**Non-Goals:**
- 不新增独立 Skill 名称，不修改 `agent-rules.md`、`doctor.ps1`、`manage.ps1`、`update-snapshot.ps1`、`full` 或 `lite`。
- 不在 `.ai/relay/CURRENT` 存储 `<scope>` 文本（`CURRENT` 永远仅保存单行 `<change-id>`）。
- 不允许 `<scope>` 绕过任何已有或继承 `[~] blocked`，也不允许聚焦收口强刷 `board.md` 到 `100%`。

## Decisions

### Decision 1 — 反防御性早退与实质推进契约（Anti-Premature-Checkpoint）

在 `do` 与 `finish` 执行车道，退出行为按本地可推进性严格划分为三类互斥状态：

| 运行状态 | 触发条件 | 允许动作与产出 | `Next Step` `Command` |
| --- | --- | --- | --- |
| **本地可推进（必须继续）** | 本地源码、DDL、OpenSpec、`docs/solutions/` 与隔离/替身测试足以推导实现并验证（即使同时存在未获授权的外部/现场环境项） | **禁止早退写 `Checkpoint`**；必须在当前会话连续完成编码与针对性/隔离测试；无关外部缺项记录为 `⚠️`（保持对应 `tasks.md` 未勾） | 按实际完成结果转 `review` / `review change` / 空门禁闭合或余下动作 |
| **真实断点暂停** | 用户显式要求保存断点，或平台会话额度/上下文真实耗尽（且尽量已沉淀当前局部代码与检查） | 向 `wp-XX.md` 或 `finish.md` 追加 `<= 15` 行 `Checkpoint`（done / remaining / traps / next step；含当前 `scope: <selector>`），**不启动审查** | `do <change-id> <WP-XX>`、`finish <change-id>`，或聚焦态必须为 **`finish <change-id> scope: <selector>`**（严禁丢弃 `<selector>`） |
| **真实关键路径阻塞 / `NEEDS_CONTEXT`** | 在关键路径上遇到无法从本地代码、DDL、OpenSpec 或测试推导出的实质业务/契约语义冲突，或关键外部前置缺失致无法继续编码 | 在回复与 `wp-XX.md`/`finish.md` 列出 **1–3 个具体待拍板选项**或确切缺失前置条件，暂停等待裁决 | **`Command: Wait`**（严禁回吐 `finish` 或 `do` 形成空转死循环） |

- **设计理由**：原协议缺少对“可写不写只写笔记”的显式禁令，导致保守模型把 `Checkpoint` 当作避险退出阀。把 `NEEDS_CONTEXT` 与真实断点拆开并硬性绑定 `Command: Wait` + 1–3 个拍板选项后，模型要么直接交付代码与测试，要么给出明确决策项停下等待负责人拍板。

### Decision 2 — 理顺 `finish` 连续执行与 `> L` / 跨仓建议边界

- **无 `plan` 直接实施的 `> L` 界定**：保留 `RULES.md` §1 与 §2 对 `plan` 的强制拆分约束（`plan` 不得用 `L` 包装跨仓/多阶段巨包）。但在 `finish` 模式下，当不存在 `board.md` 时，>`L`/跨仓/多独立阶段提示定位为**编码前一次性前置建议**（推荐改走 `plan <change-id>`，或在用户仍选择当前范围连续实施/给出 `<scope>` 时，严格遵守 §1 `H` 下限直接连续推进本机可编码部分，不在编码中途以此为由停工早退）。
- **有 `board.md` 的跨 WP 连续推进**：用户显式调用 `finish <change-id>` 即授权在同一会话连续完成剩余本地可推进 WP 与跨 WP 集成修复，不再受单一 WP 交接点停顿，也不因其他独立 WP 处于外部环境未就绪态而阻断当前本地编码。

### Decision 3 — 可选聚焦范围 `finish [<change-id>] [scope: <selector>]` 与 Fail-Closed 解析

1. **命令解析与强制 `scope:` 无歧义防错（Fail-Closed）**：
   - 因 `:` 在 `RULES.md` §6.2 的 `<change-id>` 正则 `^[A-Za-z0-9][A-Za-z0-9._-]*$` 中非法，**规定所有聚焦范围调用必须显式携带 `scope:` 前缀**（禁用无前缀 `WP-` 简写或其他裸词简写），从而在词法层使 `<change-id>` 与 `scope: <selector>` 完全正交互斥：
     - `finish` → 按 `CURRENT`（或唯一合法变更锚点）锁定目标，执行全变更剩余范围；
     - `finish <active-id>` → **活动变更锚点永远优先**（即使 `CURRENT=A` 内含 `WP-04` 且同时存在活动变更 `WP-04`，`finish WP-04` 也锁定变更 `WP-04` 而非 `A`），执行该变更全量剩余范围；
     - `finish <active-id> scope: <selector>` → 锁定 `<active-id>`，仅聚焦 `<selector>`；
     - `finish scope: <selector>` → 省略 `<change-id>` 时按 `CURRENT`（或唯一合法变更锚点）锁定目标，仅聚焦 `<selector>`；
     - `finish <unknown-bare-token>`（任何不带 `scope:` 前缀的未知单标识，无论是否含 `WP-` 前缀，例如 `finish WP-99` 或拼错的 `finish demo-chagne`）→ **严格 Fail-Closed 零写入拒绝停机（输出候选目录与 `Command: Wait`，保持 `.ai/relay/CURRENT` 原样字节或不存在状态）**，严禁退回 `CURRENT` 误当作 `<scope>`。
2. **状态隔离、跨会话范围保持与局部收口规则**：
   - `.ai/relay/CURRENT` 保持单行 `<change-id>` 不变，**不写入** `<scope>`；当前聚焦的 `<selector>` 与保留未动的范围外/`⚠️` 项记录于 `.ai/relay/<change-id>/finish.md`。
   - **跨会话范围保持（Scope-Preserving Resume & Mirror）**：只要聚焦工作尚未闭合，无论是 `finish` 的额度 `Checkpoint` 推荐卡，还是 `review change PASS` 后尚待 §7.3 镜像收口的推荐卡，其 `Command` 字段均 **MUST 原样携带 `finish <change-id> scope: <selector>`**（绝不退化为裸 `finish <change-id>`）。跨会话复制这两张卡任一执行时，只会在 `<selector>` 内续跑编码或仅对 `<selector>` 执行纯镜像闭合（绝不溢出修改范围外可本机实施章节如第 4 节，绝不强刷 `board.md` 到 `100%`，也绝不勾选范围外或 `⚠️` `tasks.md`）。
   - 对 `<scope>` 内映射验收，严格继承 `board.md`/`wp-XX.md`/`review-change.md` 累计计数与 `[~] blocked`（未授权拒绝零写入；会话内显式 `(a)` 保留计数当场修复）；一旦修复波及已 `[x] done` 上游验收，仍强制在断点或 `review change` 前执行 Reopen-on-Edit。
   - **聚焦闭合后的分步 `Next Step` 路由**：
     - 存在 `M`/`H`/显式门禁且刚完成 `<scope>` 实现 → `Command: review change <change-id>`（在 `Gate` 注明审查聚焦于 `<scope>` 及受波及回归面；`review change` 判定 `PASS` 时据此在推荐卡保留 `Command: finish <change-id> scope: <selector>`）；
     - `<scope>` 已在当前会话完成空门禁自关或输入匹配 `PASS` 纯镜像闭合后，才单独输出一张新推荐卡汇报变更其余部分：`Next Step` 在其余部分仍有本地可执行任务时输出 `Command: finish <change-id>`（或就绪 `do <change-id> <WP-YY>`），在其余未完成项**全部**依赖外部环境/授权且无可推进本地工作时输出 `Command: Wait`，仅当整个变更所有验收均已闭合时才输出 `Command: none`。
- **替代方案与舍弃原因**：曾考虑用独立子命令（如 `finish-scope`）或在 `.ai/relay/CURRENT` 增加第二行存 scope。前者浪费有限命令表和 150 行规则预算；后者会破坏既有 `doctor.ps1` 与 `test-v2-workflow.ps1` 对 `CURRENT` 单行契约的严格校验。采用可选 `scope:` 参数并在 `finish.md` 记录最为轻量且零破坏。

### Line Budget Plan

- 当前基线：`RULES.md` 66 行 + `SKILL.md` 65 行 = **`131/150` 行**（上限 150，余 19 行）。
- 预计修订后占用（净增 `+6` 至 `+11` 行，目标 **`137–142 / 150` 行**）：
  - `RULES.md`（`66 → ~71` 行）：
    - §3.4 / §3.6 精炼补入 `do` 反早退规则与 `NEEDS_CONTEXT` → `Command: Wait`；
    - §3b `finish` 强制支持 `[scope: <selector>]`、连续推进本机编码/隔离测试（无关外部 `⚠️` 不阻断）、真阻断歧义报选项 + `Command: Wait`、无看板 `> L` 定位为前置建议、聚焦仅闭范围内且不强刷 `100%`，且聚焦断点与待镜像卡均保留 `scope: <selector>`；
    - §6.1/§6.2 明确强制 `scope:` 前缀（禁用裸 `WP-` 简写、活动锚点优先、未知单标识 Fail-Closed 拒退 `CURRENT`），以及 `finish` 聚焦待镜像续携 `scope:`、聚焦闭合后按剩余工作路由 `finish`/`Wait`/`none`。
  - `SKILL.md`（`65 → ~70` 行）：
    - `Target lock` 明确 `finish [<change-id>] [scope: ...]` 词法解析与未知单标识 Fail-Closed；
    - `Mode: do` 简述反早退与 `Wait` 歧义上报；
    - `Mode: finish` 与 `Mode: review change` 更新入口连续推进、外部缺项 `⚠️` 隔离、`Checkpoint`/`Wait` 边界及 `[scope: ...]` 跨会话续携与局部收口路由。

## Risks / Trade-offs

- **[Risk] 反防御性早退约束可能促使个别模型在业务规则确实不明确时“硬猜代码”而不敢提问** → **Mitigation**: 在 `RULES.md` 与 `SKILL.md` 明确把 `NEEDS_CONTEXT`（无法从源码、DDL、OpenSpec 或隔离测试推导的真实业务/契约冲突）列为合法停机路径，但要求必须同时给出 1–3 个具体待拍板选项并输出 `Command: Wait`，从而区分“真需人类拍板”与“畏难只看不改”。
- **[Risk] 聚焦范围 `[scope: ...]` 被误用于局部 `review change PASS` 后忽略全局进度** → **Mitigation**: 复用已有部分 `PASS` 负向护栏：严格禁止强刷 `100%` 与勾选范围外/`⚠️` `tasks.md`，`Command: none` 仅限全变更所有验收闭合后输出。
- **[Risk] 核心行预算逼近 150 行上限（预计 ~138/150）** → **Mitigation**: 优先合并不改变语义的措辞（将增量压缩在 `<= 10` 行内），保留约 10 行缓冲，并以 `scripts/test-v2-workflow.ps1` 硬门禁自动验证 `<= 150` 行。

## Migration Plan

- 本变更零结构迁移：`doctor.ps1`、`.ai/relay/CURRENT` 单行格式、`manifest.json`、10 文件安装投影及 `full`/`lite` 均完全不变。
- 实施完成后，已有用户项目执行 `manage.ps1 -Action Upgrade` 即可同步新的 `RULES.md`、`SKILL.md` 与双语说明，`.ai/relay/` 运行态与 `docs/engrelay.config.md` 保持原样。
