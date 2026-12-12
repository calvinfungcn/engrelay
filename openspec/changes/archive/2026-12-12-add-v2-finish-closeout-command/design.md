# Design

## Context

- 现行 EngRelay v2 规范位于 `payload/docs/ai-collaboration/v2/RULES.md`（56 行）与 `payload/docs/ai-collaboration/v2/skills/engrelay/SKILL.md`（58 行），合计 `114/150` 行，尚余 `36` 行可用预算；`agent-rules.md` 占 `10/18` 行，安装投影固定为 10 个文件。
- 变更动机与需求边界见 [proposal.md](proposal.md) 与 [spec.md](specs/engrelay-v2-relay/spec.md)。本设计在**不新增独立 Skill、不扩容 10 文件安装投影、不触及 `full`/`lite`/`manage.ps1`/`update-snapshot.ps1`**的前提下，引入统一收口命令 `finish [<change-id>]`、直出无 `plan` 流程、执行车道一步 `(a)` 授权即修、`do` 防自指推荐路由及只读 `doctor.ps1` 支持。

## Goals / Non-Goals

**Goals:**
1. 在统一 `engrelay` Skill 中以单个命令 `finish [<change-id>]` 同时打通“规划后剩余 WP + 跨 WP 联调缺陷收口”与“低复杂度 OpenSpec 变更无 `plan` 直接实施”两条路径。
2. 保持 `S/M/H` 风险门禁与审查独立性零放松：无 `board.md` 时仍须按 OpenSpec 与实际改动独立评估 Risk；仅空门禁 `S` 可自关，含 `M`/`H` 或显式审查要求时必须转独立 `review change`。
3. 消除多轮无谓往返：严禁 `do` 在上游 WP 阻塞时回指自指 `do <id> <WP-XX>`，并允许执行车道在会话内收到显式 `(a)` 授权后直接记录并实施修复。
4. 严格维持核心规则总行数 `<= 150` 行、`.ai/relay/` 隔离边界以及 `doctor.ps1` 零写入与 `Safe-Path` 安全性。

**Non-Goals:**
- 不新增第二个 Skill 名称，不修改 `agent-rules.md` 触发条件或激活声明。
- 不改变 `review` / `review proposal` / `review change` 的只读不改码原则（审查会话即使收到 `(a)` 也仅追加记录并停机）。
- 不允许在未获 `(a)` 授权或未核验 `harness` 恢复时通过 `finish` 绕过已有 `[~] blocked` 状态。

## Decisions

### Decision 1 — `finish [<change-id>]` 统一执行与收口车道

- **选择方案**：在 `engrelay` Skill 中新增 `finish [<change-id>]` 作为与 `do` 并列的执行车道命令，共享同一目标锁定、准入、累计历史继承与 `Next Step` 卡契约。
- **双入口与无看板 Risk 评估**：
  - **入口 A（存在 `board.md`：规划后整单收口）**：锁定 `<change-id>` 后，读取 `board.md`、`tasks.md` 及现有 `wp-*.md`/`review-change.md` 累计历史，在活动变更范围内一次性完成剩余未完成 WP 与跨 WP 联调缺陷，不再被迫切回已关闭 WP 边界做二次交接。
  - **入口 B（不存在 `board.md`：无 `plan` 直接实施）**：以活动 `openspec/changes/<change-id>/`（`proposal.md`、`design.md`、`specs/`、`tasks.md`）及一次 `docs/solutions/` 检索（若目录存在）为权威直接实施。因为没有 `board.md` 预评门禁，`finish` 必须在实施前并结合实际触及范围独立评估正交 `Risk (S|M|H)`、`Difficulty/Size` 与显式审查要求，并**严格继承 `RULES.md` §1 风险分类下限**：凡触及鉴权、安全、资金、数据完整性、跨系统契约、迁移或发布门禁者**必须评为 `H`**（严禁降级为 `M` 或 `S`，必须满足独立代码审查与独立修复后验证）；其余实质逻辑或行为改动评为 `M`；仅确属低风险且无显式审查要求者评为 `S`。无看板直出同样继承 §1 的 `> L` 与跨仓/独立运行边界拆分原则：跨仓、多独立交付阶段或超出单一内聚里程碑范围的变更应改走 `plan`，避免将任意规模改动塞入单次无看板直出。评估依据与结论写入 `.ai/relay/<change-id>/finish.md`。
- **受影响已完成验收的失效与重开（Reopen-on-Edit）**：
  - 在存在 `board.md` 的整单收口路径下，一旦 `finish` 就地修复源自上游已关闭 `[x] done` WP 的集成缺陷、或改动波及既有 `[x] done` 映射验收的实现与证据边界，**在写入 `Checkpoint` 暂停或退回交由 `review change` 之前**，`finish` MUST 同步执行以下局部重开动作（未受影响的其他 `[x] done` WP 保持关闭）：
    1. 在 `board.md` 将受波及的 WP 表格 `Status` 由 `[x] done` 重开为 `[~] in_progress`，刷新对应 Mermaid 节点状态标签，并从顶部 `进度估算` 扣减该重开 WP 的权重；
    2. 在 `Progress Ledger` 将不再匹配的先前 `PASS` 标为已失效/待重审并写明待补全的 `M`/`H` 门禁，同时**严格保留原累计 verdict 计数与失败签名历史**；
    3. 在 `tasks.md` 仅撤销不再匹配当前代码状态的受影响 OpenSpec 条目勾选；
    4. 在 `finish.md` 明示重开的上游 WP 与修复范围，确保后续独立 `review change` 必须同时覆盖重开的上游修复以及剩余任务（不得只审新任务或直接沿用旧 `PASS` 镜像）。
- **运行态文件 `.ai/relay/<change-id>/finish.md`**：
  - 位于被 `.gitignore` 覆盖且跨 `Upgrade`/`Uninstall` 受保护的 `.ai/relay/<change-id>/` 内。
  - 正常/阶段完成写入 `<= 60` 行摘要（含评估 `Risk/Axes/Gate`、实际 diff 范围覆盖未跟踪/暂存/已提交改动、重开的上游受影响项、执行命令与输入匹配度、剩余风险）；额度/上下文不足时追加 `<= 15` 行 `Checkpoint`（已完成 / 未完成 / 踩坑 / 下一步），直接续跑 `finish <change-id>` 而不触发审查。
- **空门禁自关 vs `review change` 闭合路径**：
  - 若剩余/全部改动适用独立审查/验证要求为空（`Risk=S` 且无显式审查要求）且自检通过：`finish` 直接勾选已满足的 `tasks.md` 条目；若存在 `board.md`，同步三联动刷新全部受影响 WP 的表格 `Status` 为 `[x] done`、Mermaid 节点与顶部 `进度估算` 至 `100%`；输出 `Command: none`。
  - 若任一部分涉及 `M`/`H` 或显式审查要求：`finish` 不得自关或提前勾选未获独立审查通过的 `tasks.md` 条目，而是写入 `finish.md` 并输出 `Command: review change <change-id>`。对于 `H` 级改动或其 `BLOCKER` 修复，实施者自检通过**绝不能**替代 `H` 所需的独立修复后验证，也不允许在仅完成自检时经由 `finish` 镜像关闭。
  - **独立 `review change PASS` 后的无重审收口与负向护栏**：因为 `review change` 对 `board.md` 与 `tasks.md` 严格保持只读，当独立 `review change <change-id>` 对当前未改动的提交/工作树范围返回 `PASS`（`H` 级变更含已完成的独立修复后验证）后，再次调用 `finish <change-id>` 时：
    1. 核对 `review-change.md` 最新有效 `PASS` 与当前工作树/提交输入一致；若 `PASS` 后产品代码、配置或测试又发生变动（输入漂移），MUST 拒绝镜像与勾选 `tasks.md`，并重新输出 `Command: review change <change-id>`；
    2. 核对 `PASS` 覆盖范围；若 `PASS` 仅覆盖部分剩余或已重开映射验收（部分 `PASS`），仅允许闭合明确覆盖且输入匹配的验收子集，保留未覆盖条目及其待验收门禁与未完成状态，**严禁**将 `board.md` 强制刷新为 `100%` 或勾选未覆盖的 `tasks.md`；
    3. 仅当当前输入匹配且 `PASS` 覆盖全部重开与剩余待验收项时，在不改动业务源码、不新开实现轮次、不触发二次审查的前提下：存在 `board.md` 则按 §7.3 镜像刷新（`Progress Ledger`、表格 `Status`、Mermaid 节点与顶部 `进度估算` 至 `100%`），无看板则在 `finish.md` 追加镜像闭环记录，勾选全部已满足的 `tasks.md` 条目并输出 `Command: none`。
- **替代方案与舍弃原因**：曾考虑为“无 `plan` 直出”和“规划后收口”分别命名两个命令（如 `quick` + `finish`）。但两者写入allowlist、风险评估、断点格式与 `review change` 闭合协议完全一致，拆成两个命令只会白占 150 行核心预算并增加用户心智负担，因此合并为一个多态 `finish [<change-id>]`。

### Decision 2 — 全命令写权限矩阵（Write Allowlist Matrix）

| 命令 / 工具 | 目标锁定后写 `CURRENT` | `openspec/changes/<id>/*`（非 `tasks.md`） | `tasks.md` | 产品 / 测试 / 配置 | `board.md` | `wp-XX.md` | `finish.md` | `review-*.md` |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `plan` | 仅创建 `board.md` 后 | 只读 | 只读 | 禁写 | 写 | 禁写 | 禁写 | 仅重规划读历史 |
| `do` | 显式/唯一回退准入后 | 禁写 | 仅当前 WP 验收全满足且空门禁/§7.3镜像时 | 仅当前 WP 范围 | 更新风险 / WP状态 / 三联动 / 镜像§7.3 | 写 | 禁写 | 仅只读 |
| `finish` | 准入通过后（拒绝时零写入） | 禁写 | 空门禁自检全过或镜像输入匹配且范围覆盖的 `review change PASS` 时勾选；就地修复导致既有已完成验收失效时撤销受影响条目勾选 | 全变更剩余任务与跨WP缺陷范围 | 若存在：风险刷新、受影响已完成 WP 重开（三联动扣减进度+保留历史）及收口三联动/§7.3 镜像（无看板不创建） | 只读 | 写 | 仅只读核对历史 / 镜像 `PASS` |
| `review` | 显式/唯一回退准入后 | 禁写 | 仅 WP 验收完全满足时勾选 | **禁写（含 `(a)` 后）** | 仅 WP 结论/关闭/阻塞更新 | 写结论/记录`(a)` | 只读 | 可读 |
| `review proposal` | 准入通过后 | 禁写 | 禁写 | **禁写** | 禁写 | 禁写 | 禁写 | 追加 `review-proposal.md` |
| `fix proposal` | 准入通过后 | 仅修订 `openspec/changes/<id>/*` | 允许修订 | **禁写** | 禁写 | 禁写 | 禁写 | 追加反馈到 `review-proposal.md` |
| `review change` | 准入通过后 | 禁写 | **禁写** | **禁写（含 `(a)` 后）** | **禁写** | 只读 | 只读 | 追加 `review-change.md` |
| `fix change` | 准入通过后 | 禁写（若关联文档需更新限受影响说明） | 仅验收满足时勾选 | 仅修已确认缺陷 | 禁写（由后续 WP/`finish` §7.3镜像） | 只读 | 只读 | 追加反馈到 `review-change.md` |
| `doctor.ps1` | **严格零写入** | 只读存在性校验 | 只读 | 禁写 | 只读扫描 | 只读 | 只读扫描 | 只读扫描 |

### Decision 3 — 执行车道一步 `(a)` 授权即修 vs 审查车道只读停止，以及 `do` 防自指路由

1. **两类车道的严格分界**：
   - **审查车道（`review` / `review proposal` / `review change`）**：只读隔离是独立性的根基。即使负责人在审查会话中直接回复 `(a)` 授予有限额外周期，审查会话也**只能**在 `.ai/relay/<change-id>/` 记录该 `(a)` 授权（严格保留原累计 verdict 计数与失败签名）并停止，输出切回修复命令，绝不修改源码、配置、测试或 OpenSpec 提案正文。
   - **执行车道（`do` / `finish` / `fix proposal` / `fix change`）**：面对未授权的 `[~] blocked`（含 §5.2/§7.3 继承阻塞），首先必须零写入拒绝（含保持 `CURRENT` 原样）并输出 `Command: Wait`；一旦负责人在**当前执行会话内**明确授予 `(a)` 有限追加周期（无论是在追问后的当前会话回复，还是在启动 `do`/`finish`/`fix` 的用户消息中一次性显式附带），执行会话应当**当场保留原累计计数记录该 `(a)` 授权并立即执行该有限范围内的修复与验证**，完成后直出指向独立 `review` 的推荐卡，消除了原本“记录 `(a)` 却只回一个让自己再跑一次命令”的无意义空转。
2. **`do` 发现上游 WP 缺陷时的防自指约束**：
   - 当下游 `do <change-id> <WP-XX>` 定位到缺陷源自上游 `WP-YY` 且按边界拒绝越界修改时，记录已取得证据与定位后，**严禁**再在 `Next Step` 输出 `Command: do <change-id> <WP-XX>`。
   - 路由判定：
     - 若上游 `WP-YY` 仍在 2 轮预算内 → `Command: do <change-id> <WP-YY>`，`Alternate: finish <change-id>`；
     - 若上游 `WP-YY` 已进入 `[~] blocked`（未获 `(a)` 授权） → `Command: Wait`，`Gate` 明示上游 `WP-YY` 阻塞及授权方式（提示负责人可在执行会话直接回复授权 `(a)` + `finish <change-id>` 或 `do <change-id> <WP-YY>` 一步完成）。

### Decision 4 — 完整 `Next Step` 五行推荐卡决策表

| 触发时机 / 结果 | `Command`（唯一首选单命令） | `Alternate` | 关键约束 |
| --- | --- | --- | --- |
| `plan` 完成（待执行 WP >= 2） | `do <change-id> <WP-XX>` | 另一就绪 `do <change-id> <WP-YY>` 或 `none` | 仅推荐依赖全部 `[x] done` 的 WP |
| `plan` 完成 / WP `[x] done` 后（**仅剩最后 1 个**未完成就绪 WP `<WP-XX>`） | `finish <change-id>` | `do <change-id> <WP-XX>` | 两条均为完整可复制单命令 |
| 全部 WP `[x] done` 且变更级复核已完成或无需再审 | `none` | `none` | 由 Owner 决定归档 / 提交 / 发布 |
| `do` 完成、存在 `M`/`H` 或显式门禁 | `review <change-id> <WP-XX>` | `none` | 不得在 `do` 会话内自审 |
| `do` 额度不足写入 `Checkpoint` | `do <change-id> <WP-XX>` | `finish <change-id>`（若切整单收口）或 `none` | 不启动审查 |
| `do` 遇上游 `WP-YY` 缺陷拒改越界 | `do <change-id> <WP-YY>`（在预算内）或 `Wait`（上游已阻塞） | `finish <change-id>`（预算内可用时）或 `none` | 严禁输出 `do <change-id> <WP-XX>` |
| `finish` 额度不足写入 `Checkpoint` | `finish <change-id>` | `none` | 不启动审查 |
| `finish` 完成实现、含 `M`/`H` 或显式门禁 | `review change <change-id>` | `none` | 严禁自关或提前勾全表 |
| `finish` 完成空门禁 `S` 自关，或已 §7.3 镜像 `review change PASS` 收口 | `none` | `none` | 若有 `board.md` 则同步至 `100%` |
| `review proposal` `PASS` | `plan <change-id>` | `finish <change-id>` | 兼顾常规拆包与低复杂度直出 |
| `review change` `PASS`（`board.md` 未全 `[x]` 或 `tasks.md` 仍未完全勾选） | `finish <change-id>` | `none` | 不触发二次审查，仅镜像收口 |
| `review change` `PASS`（已全数收口） | `none` | `none` | Owner 决定归档 / 提交 / 发布 |
| 任意模式下未授权 `product`/上限阻塞或未核验 `harness` 阻塞 | `Wait` | 另一独立未受阻就绪 `do <change-id> <WP-ZZ>` 或 `none` | 禁出可执行修复或原样重跑命令 |

### Decision 5 — `doctor.ps1` 只读巡检与 `CURRENT` 锚点判定

`doctor.ps1` 保持严格零写入与 `Safe-Path` 全路径防护（拒绝任何路径穿越、`..`、冒号、重解析点/目录连接点/文件软链）：
1. **全局扫描计数**：
   - 在已有 `board.md`（`Runtime relay boards found=...`）与 `review-*.md`（`Change review reports found=...`）扫描之外，对 `.ai/relay` 下所有 `finish.md` 执行 `Safe-Path` 校验与计数，输出：
     `Finish closeout records found=<N>; read-only inspected.`
   - 与 `V2-21` 一致：即便存在非 `CURRENT` 指向的故障目录或含重解析点的 `finish.md`，全目录递归 `Safe-Path` 校验仍会先行拦截并退出 `1`。
2. **`CURRENT` 有效态分支顺序**：
   - 若 `.ai/relay/<id>/board.md` 存在 → `Active relay change=$id (valid)`（保持不变）。
   - Else if `$id -ne 'archive'` 且存在 `openspec/changes/$id` 目录（无重解析点）且存在 `review-proposal.md` 或 `review-change.md` → `Active relay change=$id (valid: change review, no board yet)`（保持既有测试断言字符串不变）。
   - Else if `$id -ne 'archive'` 且存在 `openspec/changes/$id` 目录（无重解析点）且存在 `.ai/relay/$id/finish.md`（通过 `Safe-Path`）→ `Active relay change=$id (valid: direct finish, no board)`。
   - Else → `Active relay pointer stale: $id (board.md missing)`（退出 `0`，零写入）。

### Line Budget Plan

- 当前基线：`RULES.md` 56 行 + `SKILL.md` 58 行 = `114/150` 行（`agent-rules.md` 10 行 / 上限 18）。
- 目标增量预算（`+18` 至 `+24` 行，目标合计 `132–138 / 150` 行）：
  - `RULES.md`（约 `+9` 至 `+10` 行 → `~65–66` 行）：
    - §3 补充 `do` 遇上游 WP 缺陷拒改越界时禁止输出自指 `do <id> <WP-XX>` 规则，以及 `finish` 执行/无看板沿用 §1 `H` 下限与 `> L` 边界、受影响已完成验收重开（撤销受影响勾选并刷新看板/历史计数）、§7.3 镜像 `PASS`（含输入匹配与覆盖范围护栏）及 `.ai/relay/<id>/finish.md` 条目；
    - §5.2/§5.3 补充 `finish` 继承累计历史、区分审查会话 `(a)` 只记录停机 vs 执行会话 `(a)` 保留计数并当场修复；
    - §6.1/§6.2 更新 `Next Step`（含末包首选 `finish` + 备选 `do`、单命令 `Command`、无看板 `finish` 锚点）。
  - `SKILL.md`（约 `+9` 至 `+12` 行 → `~67–70` 行）：
    - 更新 frontmatter `description` 简述 `finish`；
    - `Target lock` 明确 `finish` 与 `change` 共用变更锚点；
    - `plan`/`do`/`review` `Next Step` 条款补充“仅余最后 1 个 WP 时主荐 `finish <change-id>`、备选 `do <change-id> <WP-XX>`”，`review proposal PASS` `Alternate: finish <change-id>`，`review change PASS` 待镜像时 `Command: finish <change-id>`，`do` 上游缺陷路由；
    - 新增精简 `## Mode: finish [<change-id>]` 小节（含 §1 `H` 下限、Reopen-on-Edit、输入匹配与范围覆盖镜像护栏）及执行车道一步 `(a)` 说明。

## Risks / Trade-offs

- **[Risk] 无 `plan` 直接使用 `finish` 时，模型可能将隐含安全或契约改动误判为低风险 `S` 并自关** → **Mitigation**: 协议硬性规定无 `board.md` 时必须在 `finish.md` 显式列出 OpenSpec 与实际 diff 评估依据，凡触及 §1 所列高敏边界（鉴权/安全/资金/数据一致性/跨系统契约/迁移/发布门禁）或存在显式审查要求一律不得自关，且鼓励独立 `review change` 兜底。
- **[Risk] 核心规范与 Skill 接近 150 行上限（预计约 132/150）造成后续维护空间收紧** → **Mitigation**: 只保留高信息密度原则与精确约束，避免冗余示例段落；演练剧本和详表放在 `README.md` / `README.zh-CN.md`，并继续以 `test-v2-workflow.ps1` 硬门禁自动卡死 `<= 150` 行。
- **[Risk] `finish` 镜像 `review change PASS` 时若工作树在审查后又被修改，可能错误勾选过时 `tasks.md`** → **Mitigation**: 规范明确要求 `finish` 镜像 `PASS` 前必须核对当前文件范围/验证证据与 `review-change.md` 的审查输入一致，若审查后产品代码发生新变动则视为脏状态，不得跳过复审。

## Migration Plan

- 本变更完全向后兼容既有 v2 安装清单与运行时状态（10 个受管文件、`.ai/relay/<id>/board.md`、`wp-XX.md`、`review-*.md`、`CURRENT` 与 `docs/engrelay.config.md` 均无需迁移脚本）。
- 已有用户项目通过 `manage.ps1 -Action Upgrade` 升级后自动更新受管的 `RULES.md`、`SKILL.md`、`doctor.ps1` 与双语 `README`，`.ai/relay/` 运行态与 `docs/engrelay.config.md` 原样保留。
- 实施与演练完成后，再按独立发布准备流程更新干净暂存区 `snapshot.json`（不在开发态直接篡改）。
