# Spec Delta

## MODIFIED Requirements

### Requirement: Platform-native continuous execution and lightweight checkpointing

在 `do` 模式下，当前平台 SHALL 在所属 WP 内连续完成设计、编码、针对性测试与自简 diff，退出时向 `.ai/relay/<change-id>/wp-XX.md` 写入 ≤60 行摘要并报告状态。仅空门禁且测试通过时可直接关闭；若实际风险升高 MUST 刷新门禁，禁以 `DONE_WITH_CONCERNS` 自关。遇上游 WP 缺陷须拒改越界并导向可执行命令，禁回指 `do <id> <WP-XX>`。`Checkpoint`（≤15 行）限用户暂停或真实额度告急，严禁仅调研早退回指 `do`；本地无法推导的真歧义/阻断须列选项并输出 `Command: Wait`。

#### Scenario: Quota exhaustion triggers lightweight checkpoint without review

- **WHEN** 执行者在 WP 尚未完成时收到保存断点指令
- **THEN** 仅向 `wp-XX.md` 追加不超过 15 行断点（已完成、未完成、踩坑、下一步），不启动审查轮次，另一平台可直接从断点继续执行 `do`

#### Scenario: Risk escalation during execution refreshes review gate

- **WHEN** 原标为 `S` 的 WP 在 `do` 阶段被发现触及安全或跨系统契约边界
- **THEN** 执行者将风险上调为 `H`（遵循 §1 风险分类下限），写入 `wp-XX.md` 并刷新必需的独立审查与修复后独立验证要求，不得直接将 WP 标为 `[x] done`

#### Scenario: Risk S with explicit review request cannot direct-close

- **WHEN** 风险为 `S` 的 WP 存在用户或项目显式要求的独立审查
- **THEN** 即使自测全部通过，执行者也不得在 `do` 阶段直接将 WP 标为 `[x] done`，必须转入 `review`

#### Scenario: Low-risk S WP with empty review gate closes directly

- **WHEN** 风险保持为 `S` 且无显式审查要求的 WP 完成编码与必跑验证且全部通过
- **THEN** 执行者记录精简摘要并将 `board.md` 中该 WP 状态更新为 `[x] done`，直接关闭而不派发独立审查

#### Scenario: Upstream WP defect in do refuses cross-WP edit without self-referential command

- **WHEN** 下游 `do <change-id> <WP-XX>` 在联调中定位到源自上游 `WP-YY` 的实现缺陷，且按范围边界拒绝越界修改上游代码
- **THEN** 执行者记录已取得证据与定位结论后停在未完成态，`Next Step` 严禁输出自指的 `Command: do <change-id> <WP-XX>`，而 MUST 根据上游预算分别路由至可执行的 `do <change-id> <WP-YY>`、`finish <change-id>`，或在 `WP-YY` 已阻塞时输出 `Command: Wait`

#### Scenario: Do forbids premature checkpoint after read-only discovery and uses Wait for real blockers

- **WHEN** 执行者在 `do <change-id> <WP-XX>` 中已完成代码/架构调查且本地源码、契约或隔离测试仍可推导实现，对比真正遇到无法从本地推导的关键业务歧义或关键外部前置缺失（且用户未要求保存断点、额度也未耗尽）
- **THEN** 前者 MUST 留在当前会话继续完成编码与针对性测试，严禁以零产品改动写入 `Checkpoint` 并自指输出 `Command: finish` 或 `Command: do <change-id> <WP-XX>`；后者遇真歧义或硬阻塞时 MUST 在回复中列明 1–3 个待拍板选项或确切缺失前置并在 `Next Step` 输出 `Command: Wait`，不得回吐可执行的 `do` 命令

### Requirement: Whole-change finish closeout and direct no-plan execution

EngRelay v2 SHALL 提供 `finish [<change-id>] [scope: ...]`，支持整单/聚焦收口与无看板直出（`finish.md` ≤60 行摘要/≤15 行断点）。须连续推进本地编码与测试，禁仅调研早退或借无关外部缺项停工（外部缺 `⚠️` 留未勾）；真歧义报选项且 `Wait`。聚焦强制带 `scope:`，无前缀单标识均作 `<change-id>`（未知 Fail-Closed）；断点与待镜像卡须续携 `scope: <selector>`。无看板守 §1 `H` 下限（`> L` 前置建议 `plan`）；波及 `[x]` 先重开；仅空门禁自关，否则转 `review change`（聚焦不强刷 `100%`）；未授权阻塞零写入。

#### Scenario: Direct no-plan finish on M or H change routes to review change and mirrors PASS

- **WHEN** 某活动 OpenSpec 变更未执行 `plan`（无 `board.md`），用户直接调用 `finish <change-id>` 实施涉及鉴权、安全、资金、数据完整性、跨系统契约、迁移或发布门禁的高敏改动，期间 `review change` Round 1 曾报出 `H` 级 `BLOCKER` 且实施者仅完成自检修复，随后再由独立 `review change` 完成修复后独立验证并输出 `PASS`
- **THEN** `finish` MUST 按 §1 风险下限将该边界判定为 `H`（不得降级为 `M` 或 `S`），写入 `finish.md` 并输出 `Command: review change <change-id>`；`H` 级 `BLOCKER` 修复后仅凭实施者自检不得自关或镜像勾选 `tasks.md`；待独立 `review change` 对 `tasks.md` 保持只读完成修复后独立验证并输出 `PASS` 且当前输入匹配时，再次调用 `finish <change-id>` 方可镜像该 `PASS`（不动产品代码、不触发二次审查）、勾选已满足的 `tasks.md` 条目并输出 `Command: none`

#### Scenario: Direct no-plan finish on empty-gate Risk S change closes directly

- **WHEN** 某活动 OpenSpec 变更未执行 `plan`（无 `board.md`），经评估整体 `Risk` 为 `S` 且无显式审查要求，用户调用 `finish <change-id>` 完成全部改动且必跑自检通过
- **THEN** `finish` 将评估依据、实际改动范围与通过的自检证据写入 `.ai/relay/<change-id>/finish.md`（`<= 60` 行），勾选已满足的 `tasks.md` 条目，并输出 `Command: none` 直接收口

#### Scenario: Finish after partial plan repairs upstream integration defect in place and closes board on PASS

- **WHEN** 已部分完成 WP 的变更在后续阶段选择 `finish <change-id>`，期间就地修复源自已标为 `[x] done` 的上游 WP 跨包集成缺陷，随后可能进入 `Checkpoint` 暂停或交由 `review change <change-id>` 复核，且变更仍含 `M`/`H` 门禁
- **THEN** 在暂停断点或进入 `review change` 前，`finish` MUST 仅将受该缺陷及修复波及的映射验收从 `[x] done` 重开为 `[~] in_progress`，同步撤销受影响 `tasks.md` 勾选、将不再匹配的旧 `PASS` 标为已失效（严格保留历史累计计数与失败签名）并刷新 `board.md` 表格 `Status`、对应 Mermaid 节点、`Progress Ledger` 待验收门禁及顶部进度百分比（扣减重开 WP 权重），未受影响的其他 `[x] done` WP 保持关闭；独立 `review change` 须覆盖重开的上游修复及全部剩余任务并输出当前输入匹配的 `PASS` 后，`finish <change-id>` 方可按 §7.3 镜像关闭 `board.md`（至 `100%`）并勾选 `tasks.md`

#### Scenario: Finish refuses stale or partial review change PASS mirroring

- **WHEN** 独立 `review change <change-id>` 输出 `PASS` 后产品代码又发生未复审修改（输入漂移），或该 `PASS` 仅明确覆盖部分剩余/已重开映射验收
- **THEN** 前者 `finish` MUST 拒绝镜像关闭与勾选 `tasks.md` 并重新路由 `review change <change-id>`；后者 `finish` 仅可闭合 `PASS` 明确覆盖且输入匹配的验收子集，严禁将未覆盖项勾选或将 `board.md` 强制刷新为 `100%`，并保留剩余待验收门禁与未完成状态

#### Scenario: Finish quota exhaustion writes lightweight checkpoint without triggering review

- **WHEN** 执行者在 `finish` 尚未完成时收到保存断点或额度不足指示
- **THEN** 仅向 `.ai/relay/<change-id>/finish.md` 追加不超过 15 行的 `Checkpoint`（已完成、未完成、踩坑、下一步），不启动审查轮次，另一平台可直接续跑 `finish <change-id>`

#### Scenario: Finish refuses unauthorized blocked acceptance with zero writes

- **WHEN** 目标变更在 `board.md`/`wp-XX.md` 或 `review-change.md` 中对剩余未完成映射验收已存在未授权 `[~] blocked`（或未核验恢复的 `harness` 阻塞），用户尝试通过 `finish <change-id>` 绕过执行
- **THEN** `finish` 必须严格零写入拒绝执行（包括保持 `.ai/relay/CURRENT` 原始字节或不存在状态及不改动任何产品或 `finish.md` 文件），仅在 `Next Step` 输出 `Command: Wait` 与待决策说明

#### Scenario: Finish forbids premature checkpoint after discovery and advances local implementation despite unrelated environment gaps

- **WHEN** 某活动变更既存在未获外部/现场环境授权的延迟项，又存在可在当前工作区通过源码、DDL 或隔离测试完成的代码与校验任务，用户执行 `finish <change-id>`（且未要求保存断点、额度也未耗尽）
- **THEN** 执行者 MUST 在同一会话内连续推进所有本地可实施代码与隔离/针对性测试（将无法于本机验证的外部环境项留作 `⚠️` 并保持其 `tasks.md` 未勾），严禁在仅做只读调研或调查笔记后便以 `Checkpoint` 早退回指 `Command: finish <change-id>`

#### Scenario: Finish emits Wait with concrete owner options on true blocking ambiguity instead of looping

- **WHEN** `finish` 在关键实现路径上遇到无法从本地代码、OpenSpec 或测试推导出的业务语义冲突或必需外部前置缺失（且无法继续推进本地编码）
- **THEN** 执行者 MUST 列出 1–3 个具体待负责人拍板的选项或确切缺失前置，并在 `Next Step` 输出 `Command: Wait` 暂停等待裁决，严禁以 `Checkpoint` 输出自指 `Command: finish <change-id>` 制造空转循环

#### Scenario: Finish supports explicit scope focus with fail-closed change-id parsing and partial closure

- **WHEN** 某变更同时包含可本机实施的 第 3 节与第 4 节（可另含无关外部环境项），用户运行强制带 `scope:` 前缀的 `finish A scope: section 3` 并经断点暂停及独立 `review change A` `PASS` 镜像闭合第 3 节；对比存在 `CURRENT=A`（含 `WP-04`）且同时存在活动变更 `WP-04` 时执行 `finish WP-04` vs `finish scope: WP-04`，以及执行未知裸标识 `finish WP-99` / `finish unknown-change-id`
- **THEN** （1）`finish A scope: section 3` 发生的额度断点推荐卡与聚焦第 3 节的 `review change A` `PASS` 待镜像推荐卡 MUST 均携带 `Command: finish A scope: section 3`，跨会话复制任一卡片都仅执行或纯镜像闭合第 3 节（绝不触碰范围外第 4 节、绝不强刷 `board.md` 为 `100%` 或误勾范围外/`⚠️` 条目，同时保留 `CURRENT=A` 及对第 3 节的阻塞继承与 Reopen-on-Edit）；仅在第 3 节完成闭合后，才单独输出下一张卡推荐剩余本地第 4 节（`finish A`）或 `Wait`/`none`；（2）禁止裸 `WP-` 聚焦简写，所有不带 `scope:` 的单标识一律按 `<change-id>` 解析——活动变更 `WP-04` 存在时 `finish WP-04` 锁定变更 `WP-04`（仅 `finish scope: WP-04` 聚焦 `A` 的 `WP-04`），而未知裸标识 `finish WP-99` 或 `finish unknown-change-id` MUST 严格 Fail-Closed 零写入拒绝停机并输出 `Command: Wait`

### Requirement: Actionable next-step recommendation card

每次 `plan`、`do`、`finish`、`review`、`review proposal|change` 与 `fix proposal|change` 结束时，Agent SHALL 输出固定五行正文（`Primary`、`Command`、`Axes`、`Gate`、`Alternate`）的 `Next Step` 推荐卡（仅作建议，SHALL NOT 自动启动下一会话、越权执行或自授额度），给出唯一单命令首选动作（备选或 `none`），跨会话命令 MUST 携带固定 `<change-id>` 且严格区分已授权恢复与待决定阻塞。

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

- **WHEN** `finish <change-id>`（或 `finish <change-id> scope: <selector>`）因真实额度/上下文断点停止、部分或聚焦范围收口后仍余本地可执行工作、完成含 `M`/`H`/显式门禁待独立审查的实现、完成全变更空门禁 `S` 自关或全量镜像 `review change PASS` 收口，或遇到未决业务歧义（`NEEDS_CONTEXT`）/未授权或未核验阻塞/仅余纯外部环境与授权项
- **THEN** `Next Step` 推荐卡始终保持五行正文且跨会话命令固定携带 `<change-id>`：聚焦模式在真实额度断点时 MUST 保持完整 `Command: finish <change-id> scope: <selector>`（非聚焦时 `Command: finish <change-id>`；严禁在零代码调研停机或未决业务歧义时自指回吐）；仅当聚焦 `<selector>` 本身已完成自关或镜像闭合且其余部分仍有本地可执行工作时，另行推荐 `Command: finish <change-id>`（或就绪 WP 的 `do`）；存在 `M`/`H` 或显式门禁输出 `Command: review change <change-id>`；全变更空门禁 `S` 直关或全量镜像 `PASS` 收口输出 `Command: none`；未决业务歧义（`NEEDS_CONTEXT`）、未授权/未核验 `[~] blocked` 或仅余待外部环境/授权项时 MUST 输出 `Command: Wait`（并在 `Gate` 写明 1–3 个具体拍板项或缺失外部前置）

#### Scenario: Next step for proposal review routes between fix proposal, re-review, and plan

- **WHEN** `review proposal <change-id>` 输出预算内 `FIX REQUIRED`、已确认 `(a)` 授权、未授权/未核验 `[~] blocked` 或 `PASS`，或 `fix proposal <change-id>` 完成修订后退出
- **THEN** `Next Step` 始终保持五行正文且命令固定携带 `<change-id>`：可修复分支推荐 `fix proposal <change-id>`，`fix proposal` 完成推荐切回同一审查会话执行 `review proposal <change-id>`，未授权/未核验 `[~] blocked` 使用 `Command: Wait`（禁止输出可执行 `fix`），`review proposal PASS` 主 `Command` 为 `plan <change-id>` 且 `Alternate` 为 `finish <change-id>`

#### Scenario: Next step for change implementation review routes between fix change, re-review, and owner close-out

- **WHEN** `review change <change-id>` 输出预算内 `FIX REQUIRED`、已确认 `(a)` 授权、未授权/未核验 `[~] blocked` 或 `PASS`，或 `fix change <change-id>` 完成核对修复后退出
- **THEN** `Next Step` 始终保持五行正文且命令固定携带 `<change-id>`：可修复分支推荐 `fix change <change-id>`，`fix change` 完成推荐切回同一审查会话执行 `review change <change-id>`，未授权/未核验 `[~] blocked` 使用 `Command: Wait`（禁止输出可执行 `fix` 或原样重跑），`review change PASS` 若仍有 `board.md` 或 `tasks.md` 待镜像收口则输出 `Command: finish <change-id>`（若本次被审工作来自 `finish` 聚焦范围且尚余未选中的本地工作，则 MUST 原样保留 `Command: finish <change-id> scope: <selector>`），均已收口则输出 `Command: none` 并交由负责人决定是否执行 OpenSpec 归档/提交/发版