# Spec Delta

## MODIFIED Requirements

### Requirement: OpenSpec orchestrator slicing and contract extraction

在 `plan` 模式下，Orchestrator SHALL 读取活动 OpenSpec 变更的提案、规范、设计与 `tasks.md` 并一次性检索 `docs/solutions/`，按独立交付、仓库或风险边界切分为粗粒度里程碑 WP（建议 2–5 个），避免将单仓强耦合模块按技术分层横切为长串行 `M`/`H` 碎包；`board.md` SHALL 列出 `Global Constraints`、`Interfaces`、仓库与主要 diff 边界（不以死板排他白名单阻断下游契约演进所需的同仓测试夹具适配）与必跑命令，并在 WP ≥ 3 或存在依赖时附极简 `mermaid flowchart LR` 依赖状态图（以表格 `Status` 为唯一权威）。

#### Scenario: Slicing respects reviewer independence and boundary contracts

- **WHEN** 用户在活动 OpenSpec 变更上调用 `plan` 模式
- **THEN** Orchestrator 生成 `.ai/relay/<change-id>/board.md`，每个 WP 均包含 OpenSpec 映射、精确接口契约、仓库与主要范围边界（明确不锁死受本 WP 契约变更直接波及的同仓旧测试夹具适配）、全局红线及验证命令，且不包含仅修改单个类型或字段的微包

#### Scenario: Knowledge lookup happens once during planning

- **WHEN** 项目存在 `docs/solutions/` 经验文档
- **THEN** `plan` 模式在拆包时检索一次并将命中的路径写入相关 WP 的参考项，后续 `do` 与 `review` 阶段无需重复全库检索

#### Scenario: Coarse milestone slicing avoids serial high-risk fragmentation

- **WHEN** 单仓内多技术层模块高度耦合且需要跨多个会话额度完成同一高风险阶段
- **THEN** Orchestrator 优先将该阶段归并为 `L / 可断点` 粗粒度里程碑 WP 并依靠 `<= 15` 行断点跨平台接力，而非按分层拆成多个必须依次串行独立审查的局部 `H` 碎包

#### Scenario: Board includes dependency topology graph with WP table as sole authority

- **WHEN** `plan` 生成的 WP 数量达到 3 个及以上或存在 WP 间依赖关系，且后续 `do` / `review` 关闭 WP 或按 §7.3 镜像变更级 `PASS` 时
- **THEN** `board.md` 在 `## Work Packages` 下方包含带双引号节点标签与简短状态标记的 `mermaid flowchart LR` 依赖状态图，状态变更时一并更新表格 `Status`、对应节点行与顶部 `进度估算` 百分比；图、表或进度偶发不一致时以 WP 表格 `Status` 与 `占比` 列为唯一权威

#### Scenario: Continuous single-repo execution with change-level review preserves gates

- **WHEN** 用户在实施中途或开始阶段选择连续完成单仓内聚实现并在收口后由独立会话运行 `review change <change-id>`
- **THEN** `review change` 继承同验收累计 `BLOCKER`/历史、对 `tasks.md`/`board.md` 按未完全满足项保持约束，并在完成所需 `M`/`H` 独立审查与修复后独立验证输出 `PASS` 时直接闭合已满足的 `tasks.md` 与 `board.md`（同步刷新 `Status`、节点与实际进度，严禁强刷 `100%`），无需重复一轮 WP 审查；仅当 `review change` 运行在只读沙箱无法回写时，才由后续 WP/`finish` 会话按 §7.3 兜底镜像收口

### Requirement: Platform-native continuous execution and lightweight checkpointing

在 `do` 模式下，当前平台 SHALL 在所属 WP 内连续完成设计、编码、针对性测试与自简 diff，退出时向 `.ai/relay/<change-id>/wp-XX.md` 写入 ≤60 行摘要并报告状态。仅空门禁且测试通过时可直接关闭；若实际风险升高 MUST 刷新门禁，禁以 `DONE_WITH_CONCERNS` 自关。因本 WP 按 OpenSpec 合法变更契约导致同仓既有测试夹具失效且不改上游生产逻辑时，MUST 在本 WP 直接同步适配；真涉上游生产代码缺陷时须拒改越界并按上游状态分流（禁自指 `do <id> <WP-XX>`，已 `[x] done` 上游转 `finish <change-id>`）。现代宿主支持自动上下文压缩，禁止模型凭主观估算自判上下文或额度耗尽；`Checkpoint`（≤15 行）仅限用户显式暂停或可核验宿主硬限制信号；任一 `Wait` 路径均须附 1–3 个带编号可执行选项。

#### Scenario: Quota exhaustion triggers lightweight checkpoint without review

- **WHEN** 执行者在 WP 尚未完成时收到用户显式暂停/保存断点指令，或宿主返回真实的不可继续硬限制/终止信号
- **THEN** 仅向 `wp-XX.md` 追加不超过 15 行断点（已完成、未完成、踩坑、下一步，且若因宿主硬限制触发 MUST 如实记录该宿主信号原文或错误摘要），不启动审查轮次，另一平台可直接从断点继续执行 `do`

#### Scenario: Partial edits without user pause or host hard-limit signal forbid self-declared context exhaustion checkpoint

- **WHEN** 执行者在 `do <change-id> <WP-XX>` 中已完成部分代码修改与局部测试，仍有可继续在本机推进的剩余编码或验证任务，且既未收到用户暂停指令、宿主也未返回真实的不可继续硬限制信号（即使尚未触发自动上下文压缩或历史轮次较多）
- **THEN** 执行者 MUST 继续在当前会话完成剩余实施与验证，严禁凭主观估算自行宣称“会话上下文/平台额度已耗尽”并写入 `Checkpoint` 提前停机

#### Scenario: Risk escalation during execution refreshes review gate

- **WHEN** 原标为 `S` 的 WP 在 `do` 阶段被发现触及安全或跨系统契约边界
- **THEN** 执行者将风险上调为 `H`（遵循 §1 风险分类下限），写入 `wp-XX.md` 并刷新必需的独立审查与修复后独立验证要求，不得直接将 WP 标为 `[x] done`

#### Scenario: Risk S with explicit review request cannot direct-close

- **WHEN** 风险为 `S` 的 WP 存在用户或项目显式要求的独立审查
- **THEN** 即使自测全部通过，执行者也不得在 `do` 阶段直接将 WP 标为 `[x] done`，必须转入 `review`

#### Scenario: Low-risk S WP with empty review gate closes directly

- **WHEN** 风险保持为 `S` 且无显式审查要求的 WP 完成编码与必跑验证且全部通过
- **THEN** 执行者记录精简摘要并将 `board.md` 中该 WP 状态更新为 `[x] done`，直接关闭而不派发独立审查

#### Scenario: Same-repo test fixture adaptation for downstream contract change stays in current WP

- **WHEN** 下游 `do <change-id> <WP-XX>` 按 OpenSpec 合法变更公共契约（例如将公共字段从旧版双值切换为新版单值），导致同仓已 `[x] done` 上游 WP 所属测试文件中的既定测试夹具断言过期，且该问题不涉及修改任何上游生产代码或既定业务行为
- **THEN** 执行者 MUST 在当前 `WP-XX` 中直接同步更新该过期测试夹具并保留上游其余改动、运行全量测试通过、在 `wp-XX.md` 的 diff 范围与验证证据中明确记录该夹具适配，并按门禁输出 `review <change-id> <WP-XX>`（或空门禁直关）；不得以此为由重开已 `[x] done` 上游 WP，也不得输出自相矛盾的 `Command: Wait`

#### Scenario: Upstream WP defect in do refuses cross-WP edit without self-referential command

- **WHEN** 下游 `do <change-id> <WP-XX>` 在联调中定位到源自上游 `WP-YY` 的生产代码/业务行为缺陷（或需跨仓修改上游），且按范围边界拒绝越界修改上游代码
- **THEN** 执行者记录已取得证据与定位结论后停在未完成态，`Next Step` 严禁输出自指的 `Command: do <change-id> <WP-XX>`，而 MUST 按 `WP-YY` 当前状态路由：若 `WP-YY` 未关闭且在预算内 → `Command: do <change-id> <WP-YY>`（`Alternate: finish <change-id>`）；若 `WP-YY` 已 `[x] done` → `Command: finish <change-id>`（转整单收口按 §3b.3 仅重开受影响验收就地修复）；仅当 `WP-YY` 处于未授权或未核验 `[~] blocked` 时输出 `Command: Wait` 并附 1–3 个带编号可操作选项

#### Scenario: Do forbids premature checkpoint after read-only discovery and uses Wait for real blockers

- **WHEN** 执行者在 `do <change-id> <WP-XX>` 中已完成代码/架构调查且本地源码、契约或隔离测试仍可推导实现，对比真正遇到无法从本地推导的关键业务歧义或关键外部前置缺失（且用户未要求保存断点、宿主也未返回硬限制信号）
- **THEN** 前者 MUST 留在当前会话继续完成编码与针对性测试，严禁以零产品改动写入 `Checkpoint` 并自指输出 `Command: finish` 或 `Command: do <change-id> <WP-XX>`；后者遇真歧义或硬阻塞时 MUST 在回复中列明 1–3 个带编号的待拍板选项或确切缺失前置并在 `Next Step` 输出 `Command: Wait`，不得回吐可执行的 `do` 命令

### Requirement: Actionable next-step recommendation card

每次 `plan`、`do`、`finish`、`review`、`review proposal|change` 与 `fix proposal|change` 结束时，Agent SHALL 输出固定五行正文（`Primary`、`Command`、`Axes`、`Gate`、`Alternate`）的 `Next Step` 推荐卡（仅作建议，SHALL NOT 自动启动下一会话、越权执行或自授额度），给出唯一单命令首选动作（备选或 `none`），跨会话命令 MUST 携带固定 `<change-id>` 且严格区分已授权恢复与待决定阻塞；凡输出 `Command: Wait` 时，回复正文紧邻推荐卡前 MUST 附带 1–3 个带编号的可操作选项或解除指引（写明具体回复话术、所需授权或恢复后可执行命令），并在 `Gate` 指明唯一卡点。

#### Scenario: Next step after do completion with active review gate

- **WHEN** `do` 完成具有独立审查门禁（`M`/`H`/显式要求）的 WP 并写入执行摘要
- **THEN** 回复末尾输出 `Next Step` 推荐卡，给出唯一首选动作（切往独立 `Review` 会话，可复用未改码审查会话），附显式携带提案名的可复制命令 `review <change-id> <WP-XX>` 及该 WP 的风险、难度、体量/节奏与必需验证说明，且不在当前会话执行审查

#### Scenario: Next step after FIX REQUIRED or confirmed bounded extra cycle directs back to fixer session

- **WHEN** `review` 在两轮预算内输出 `FIX REQUIRED`，或已确认负责人明确给出的 `(a)` 有限追加修复/复核授权并写入记录（保留原累计计数）
- **THEN** `Next Step` 推荐卡给出唯一首选动作：切回实施/修复会话执行固定提案身份的 `do <change-id> <WP-XX>`（提示修复后切回当前审查会话复核），不重复索要已经确认的 `(a)` 批准，也不在当前审查会话修改代码

#### Scenario: Next step for unauthorized product block or unverified harness block withholds repair command

- **WHEN** WP 进入未获负责人恢复授权的 `product`/两轮上限 `[~] blocked`，或进入恢复条件尚未满足/未核验的 `harness` `[~] blocked`
- **THEN** `Next Step` 推荐卡 SHALL NOT 为该受阻 WP 生成可执行的 `do` 修复或原样重跑命令（也不得自授新轮次）；首选动作分别标明“等待负责人决定 `(a)/(b)/(c)`”或“恢复并核验前置环境条件”，若另有依赖就绪且独立未受阻的 WP 可标为次要/条件备选

#### Scenario: Next step card stays pinned to source change even after CURRENT switches

- **WHEN** 提案 A 生成包含固定提案身份命令的 `Next Step` 推荐卡后，另一会话显式执行提案 B 将 `.ai/relay/CURRENT` 改写为 B，操作者再复制使用提案 A 的原推荐卡
- **THEN** 接收该命令的会话 MUST 仅作用于提案 A（显式 `<change-id>` 不受 `CURRENT` 覆盖，也不中途切到 B）

#### Scenario: Next step after plan or WP completion recommends ready unblocked WPs

- **WHEN** `plan` 完成初始化，或某 WP 标为 `[x] done` 后看板仍余 2 个及以上未完成 WP 需要推进
- **THEN** `Next Step` 推荐卡给出依赖已全部 `[x] done` 的唯一首选 WP（携带显式 `do <change-id> <WP-XX>` 命令与四轴决策字段），其余并行就绪 WP 标为可选备选；若全部 WP 已收口或均因未决阻塞等待裁决，则如实汇报收口或待决定状态

#### Scenario: Last remaining WP recommends finish as primary command with do as alternate

- **WHEN** 某 WP 标为 `[x] done`（或 `plan` 仅生成 1 个未完成 WP），且当前 `board.md` 仅剩最后 1 个依赖就绪、未阻塞的未完成 WP（`<WP-XX>`）
- **THEN** `Next Step` 推荐卡将主 `Command` 设为单一可复制命令 `finish <change-id>`，并将 `do <change-id> <WP-XX>` 设为 `Alternate`

#### Scenario: Next step after finish routes across checkpoint, review change, direct close, and Wait

- **WHEN** `finish <change-id>`（或 `finish <change-id> scope: <selector>`）因用户显式暂停或可核验宿主硬限制断点停止、部分或聚焦范围收口后仍余本地可执行工作、完成含 `M`/`H`/显式门禁待独立审查的实现、完成全变更空门禁 `S` 自关或全量闭合，或遇到未决业务歧义（`NEEDS_CONTEXT`）/未授权或未核验阻塞/仅余纯外部环境与授权项
- **THEN** `Next Step` 推荐卡始终保持五行正文且跨会话命令固定携带 `<change-id>`：聚焦模式在合法断点（或只读沙箱 `PASS` 兜底待镜像）时 MUST 保持完整 `Command: finish <change-id> scope: <selector>`（非聚焦时 `Command: finish <change-id>`；严禁在零代码调研停机、自判上下文耗尽或未决业务歧义时自指回吐）；一旦 `<selector>` 已闭合（含空门禁自关或 `review change PASS` 直接闭合）且其余部分仍有本地可执行工作，推荐 `Command: finish <change-id>`（或就绪 WP 的 `do`）；存在 `M`/`H` 或显式门禁输出 `Command: review change <change-id>`；全变更闭合输出 `Command: none`；未决业务歧义（`NEEDS_CONTEXT`）、未授权/未核验 `[~] blocked` 或仅余待外部环境/授权项时 MUST 输出 `Command: Wait`（并在正文列 1–3 个带编号可操作选项且在 `Gate` 写明具体拍板项或缺失外部前置）

#### Scenario: Next step for proposal review routes between fix proposal, re-review, and plan

- **WHEN** `review proposal <change-id>` 输出预算内 `FIX REQUIRED`、已确认 `(a)` 授权、未授权/未核验 `[~] blocked` 或 `PASS`，或 `fix proposal <change-id>` 完成修订后退出
- **THEN** `Next Step` 始终保持五行正文且命令固定携带 `<change-id>`：可修复分支推荐 `fix proposal <change-id>`，`fix proposal` 完成推荐切回同一审查会话执行 `review proposal <change-id>`，未授权/未核验 `[~] blocked` 使用 `Command: Wait`（禁止输出可执行 `fix`，且附带 `(a)/(b)/(c)` 或恢复编号选项），`review proposal PASS` 主 `Command` 为 `plan <change-id>` 且 `Alternate` 为 `finish <change-id>`

#### Scenario: Next step for change implementation review routes between fix change, re-review, and owner close-out

- **WHEN** `review change <change-id>` 输出预算内 `FIX REQUIRED`、已确认 `(a)` 授权、未授权/未核验 `[~] blocked` 或 `PASS`，或 `fix change <change-id>` 完成核对修复后退出
- **THEN** `Next Step` 始终保持五行正文且命令固定携带 `<change-id>`：可修复分支推荐 `fix change <change-id>`，`fix change` 完成推荐切回同一审查会话执行 `review change <change-id>`，未授权/未核验 `[~] blocked` 使用 `Command: Wait`（禁止输出可执行 `fix` 或原样重跑，且附带 `(a)/(b)/(c)` 或恢复编号选项）；`review change PASS` 直接闭合已满足的 `tasks.md`/`board.md`（不强刷 `100%`）后，若全部验收闭合输出 `Command: none` 并交由负责人决定归档/提交/发版，若被审范围外尚余本地可执行工作输出 `Command: finish <change-id>`（或就绪 `do`），若仅余外部/授权项输出 `Command: Wait`（列明所需外部动作/授权选项），仅当审查处于只读沙箱无法写入 `tasks.md`/`board.md` 时才兜底输出 `Command: finish <change-id>`（聚焦范围保留 `scope: <selector>`）

#### Scenario: Every Wait card pairs with numbered actionable owner options and explicit unblock instructions

- **WHEN** 任意 EngRelay v2 模式（`do`、`finish`、`review`、`review proposal|change`、`fix proposal|change`）因真歧义、未授权阻塞、缺失外部前置或未知标识拒写而输出 `Command: Wait`
- **THEN** 回复正文紧邻 `Next Step` 推荐卡前 MUST 给出 `1.`–`3.` 带编号的可操作选项或解除步骤（每项写明操作者应回复的具体授权/拍板内容或应执行的后续命令），`Gate` 字段写明当前唯一阻塞点；严禁只输出空泛的 `Command: Wait` 与 `Alternate: none` 而无后续行动指引

### Requirement: Whole-change finish closeout and direct no-plan execution

EngRelay v2 SHALL 提供 `finish [<change-id>] [scope: <selector>]`，支持整单/聚焦收口与无看板直出（`finish.md` ≤60 行摘要/≤15 行断点）。须连续推进本地编码与测试，禁仅调研早退、禁主观自判上下文/额度耗尽或借无关外部缺项停工（外部缺 `⚠️` 留未勾）；真歧义或阻塞报 1–3 个编号选项且 `Wait`。聚焦强制带 `scope:`，无前缀单标识均作 `<change-id>`（未知 Fail-Closed）；聚焦断点及只读兜底卡续携 `scope: <selector>`。无看板守 §1 `H` 下限（`> L` 前置建议 `plan`）；仅在改变或修复已 `[x] done` 上游生产行为/验收时先重开；仅空门禁自关，否则转 `review change`（`PASS` 由其直勾收口，`finish` 仅只读兜底）；未授权阻塞零写入。

#### Scenario: Direct no-plan finish on M or H change routes to review change and mirrors PASS

- **WHEN** 某活动 OpenSpec 变更未执行 `plan`（无 `board.md`），用户直接调用 `finish <change-id>` 实施涉及鉴权、安全、资金、数据完整性、跨系统契约、迁移或发布门禁的高敏改动，期间 `review change` Round 1 曾报出 `H` 级 `BLOCKER` 且实施者仅完成自检修复，随后再由独立 `review change` 完成修复后独立验证并输出 `PASS`
- **THEN** `finish` MUST 按 §1 风险下限将该边界判定为 `H`（不得降级为 `M` 或 `S`），写入 `finish.md` 并输出 `Command: review change <change-id>`；`H` 级 `BLOCKER` 修复后仅凭实施者自检不得自关或勾选 `tasks.md`；待独立 `review change` 完成修复后独立验证并输出 `PASS` 时，可直接勾选已满足的 `tasks.md` 条目（不改动产品/规范/配置/测试，且全变更收口时输出 `Command: none`）；仅当 `review change` 运行在只读沙箱未同步 `tasks.md` 时，再次调用 `finish <change-id>` 核对输入匹配后兜底镜像勾选并输出 `Command: none`

#### Scenario: Direct no-plan finish on empty-gate Risk S change closes directly

- **WHEN** 某活动 OpenSpec 变更未执行 `plan`（无 `board.md`），经评估整体 `Risk` 为 `S` 且无显式审查要求，用户调用 `finish <change-id>` 完成全部改动且必跑自检通过
- **THEN** `finish` 将评估依据、实际改动范围与通过的自检证据写入 `.ai/relay/<change-id>/finish.md`（`<= 60` 行），勾选已满足的 `tasks.md` 条目，并输出 `Command: none` 直接收口

#### Scenario: Finish after partial plan repairs upstream integration defect in place and closes board on PASS

- **WHEN** 已部分完成 WP 的变更在后续阶段选择 `finish <change-id>`，期间就地修复源自已标为 `[x] done` 的上游 WP 生产行为或既有验收缺陷（有别于仅同步更新下游新契约造成的过期测试夹具），随后可能进入 `Checkpoint` 暂停或交由 `review change <change-id>` 复核，且变更仍含 `M`/`H` 门禁
- **THEN** 在暂停断点或进入 `review change` 前，`finish` MUST 仅将受该缺陷及修复波及的映射验收从 `[x] done` 重开为 `[~] in_progress`，同步撤销受影响 `tasks.md` 勾选、将不再匹配的旧 `PASS` 标为已失效（严格保留历史累计计数与失败签名）并刷新 `board.md` 表格 `Status`、对应 Mermaid 节点、`Progress Ledger` 待验收门禁及顶部进度百分比（扣减重开 WP 权重），未受影响的其他 `[x] done` WP 保持关闭（若仅适配下游新契约所需的同仓旧测试夹具且不改上游生产逻辑与既定验收，则无需重开该上游 WP）；独立 `review change` 覆盖重开的上游修复及全部剩余任务并输出 `PASS` 时，可直接关闭 `board.md`（至 `100%`）并勾选 `tasks.md`（只读沙箱下才由 `finish` 按 §7.3 匹配输入后兜底镜像关闭）

#### Scenario: Finish refuses stale or partial review change PASS mirroring

- **WHEN** 独立 `review change <change-id>` 输出 `PASS`（在只读沙箱等场景尚未同步至 `tasks.md`/`board.md`）后产品代码又发生未复审修改（输入漂移），或该 `PASS` 仅明确覆盖部分剩余/已重开映射验收
- **THEN** 前者 `finish` MUST 拒绝镜像关闭与勾选 `tasks.md` 并重新路由 `review change <change-id>`；后者 `review change` 直闭或 `finish` 兜底镜像仅可闭合 `PASS` 明确覆盖且输入匹配的验收子集，严禁将未覆盖项勾选或将 `board.md` 强制刷新为 `100%`，并保留剩余待验收门禁与未完成状态

#### Scenario: Finish quota exhaustion writes lightweight checkpoint without triggering review

- **WHEN** 执行者在 `finish` 尚未完成时收到用户显式暂停/保存断点指示，或宿主返回真实的不可继续硬限制/终止信号（严禁模型在宿主可自动压缩且无硬限制报错时凭主观估算自判上下文耗尽）
- **THEN** 仅向 `.ai/relay/<change-id>/finish.md` 追加不超过 15 行的 `Checkpoint`（已完成、未完成、踩坑、下一步，含记录的触发依据/宿主信号），不启动审查轮次，另一平台可直接续跑 `finish <change-id>`

#### Scenario: Finish refuses unauthorized blocked acceptance with zero writes

- **WHEN** 目标变更在 `board.md`/`wp-XX.md` 或 `review-change.md` 中对剩余未完成映射验收已存在未授权 `[~] blocked`（或未核验恢复的 `harness` 阻塞），用户尝试通过 `finish <change-id>` 绕过执行
- **THEN** `finish` 必须严格零写入拒绝执行（包括保持 `.ai/relay/CURRENT` 原始字节或不存在状态及不改动任何产品或 `finish.md` 文件），列出 1–3 个带编号恢复/裁决选项并在 `Next Step` 输出 `Command: Wait` 与待决策说明

#### Scenario: Finish forbids premature checkpoint after discovery and advances local implementation despite unrelated environment gaps

- **WHEN** 某活动变更既存在未获外部/现场环境授权的延迟项，又存在可在当前工作区通过源码、DDL 或隔离测试完成的代码与校验任务，用户执行 `finish <change-id>`（且未要求保存断点、宿主也未返回硬限制信号）
- **THEN** 执行者 MUST 在同一会话内连续推进所有本地可实施代码与隔离/针对性测试（将无法于本机验证的外部环境项留作 `⚠️` 并保持其 `tasks.md` 未勾），严禁在仅做只读调研、或仅完成局部修改后凭主观估算自判上下文耗尽便以 `Checkpoint` 早退回指 `Command: finish <change-id>`

#### Scenario: Finish emits Wait with concrete owner options on true blocking ambiguity instead of looping

- **WHEN** `finish` 在关键实现路径上遇到无法从本地代码、OpenSpec 或测试推导出的业务语义冲突或必需外部前置缺失（且无法继续推进本地编码）
- **THEN** 执行者 MUST 列出 1–3 个带编号的具体待负责人拍板选项或确切缺失前置，并在 `Next Step` 输出 `Command: Wait` 暂停等待裁决，严禁以 `Checkpoint` 输出自指 `Command: finish <change-id>` 制造空转循环

#### Scenario: Finish supports explicit scope focus with fail-closed change-id parsing and partial closure

- **WHEN** 某变更同时包含可本机实施的 第 3 节与第 4 节（可另含无关外部环境项），用户运行强制带 `scope:` 前缀的 `finish A scope: section 3` 并经合法断点暂停及独立 `review change A` `PASS` 镜像闭合第 3 节；对比存在 `CURRENT=A`（含 `WP-04`）且同时存在活动变更 `WP-04` 时执行 `finish WP-04` vs `finish scope: WP-04`，以及执行未知裸标识 `finish WP-99` / `finish unknown-change-id`
- **THEN** （1）`finish A scope: section 3` 发生的合法断点推荐卡与只读沙箱待兜底镜像推荐卡 MUST 均携带 `Command: finish A scope: section 3`，跨会话复制任一卡片都仅执行或兜底闭合第 3 节；通常情况下独立 `review change A` 输出第 3 节 `PASS` 时即直接闭合第 3 节 `tasks.md`/`board.md`（绝不触碰范围外第 4 节、绝不强刷 `board.md` 为 `100%` 或误勾范围外/`⚠️` 条目，同时保留 `CURRENT=A` 及对第 3 节的阻塞继承与 Reopen-on-Edit）并单独推荐剩余本地第 4 节（`finish A`）或 `Wait`/`none`；（2）禁止裸 `WP-` 聚焦简写，所有不带 `scope:` 的单标识一律按 `<change-id>` 解析——活动变更 `WP-04` 存在时 `finish WP-04` 锁定变更 `WP-04`（仅 `finish scope: WP-04` 聚焦 `A` 的 `WP-04`），而未知裸标识 `finish WP-99` 或 `finish unknown-change-id` MUST 严格 Fail-Closed 零写入拒绝停机并列出可选变更或纠正操作，输出 `Command: Wait`
