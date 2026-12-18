# Spec Delta

## MODIFIED Requirements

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

- **WHEN** 某 WP 标为 `[x] done`（或 `plan` 仅生成 1 个未完成 WP），且当前 `board.md` 仅剩最后 1 个依赖就绪、未阻塞的未完成 WP（`<WP-XX>`），且存在可执行的本地工作并无更具体的审查后交接
- **THEN** `Next Step` 推荐卡将主 `Command` 设为单一可复制命令 `finish <change-id>`，并将 `do <change-id> <WP-XX>` 设为 `Alternate`

#### Scenario: Next step after finish routes across checkpoint, review change, direct close, and Wait

- **WHEN** `finish <change-id>`（或 `finish <change-id> scope: <selector>`）因用户显式暂停或可核验宿主硬限制断点停止、部分或聚焦范围收口后仍余本地可执行工作、完成含 `M`/`H`/显式门禁待独立审查的实现、完成全变更空门禁 `S` 自关或全量闭合，或遇到未决业务歧义（`NEEDS_CONTEXT`）/未授权或未核验阻塞/仅余纯外部环境与授权项
- **THEN** `Next Step` 推荐卡始终保持五行正文且跨会话命令固定携带 `<change-id>`：聚焦模式在合法断点（或只读沙箱 `PASS` 兜底待镜像）时 MUST 保持完整 `Command: finish <change-id> scope: <selector>`（非聚焦时 `Command: finish <change-id>`；严禁在零代码调研停机、自判上下文耗尽或未决业务歧义时自指回吐）；一旦 `<selector>` 已闭合（含空门禁自关或 `review change PASS` 直接闭合）且其余部分仍有本地可执行工作，推荐 `Command: finish <change-id>`（或就绪 WP 的 `do`）；存在 `M`/`H` 或显式门禁输出 `Command: review change <change-id>`；全变更闭合输出 `Command: none`；未决业务歧义（`NEEDS_CONTEXT`）、未授权/未核验 `[~] blocked` 或仅余待外部环境/授权项时 MUST 输出 `Command: Wait`（并在正文列 1–3 个带编号可操作选项且在 `Gate` 写明具体拍板项或缺失外部前置）

#### Scenario: Next step for proposal review routes between fix proposal, re-review, and plan

- **WHEN** `review proposal <change-id>` 输出预算内 `FIX REQUIRED`、已确认 `(a)` 授权、未授权/未核验 `[~] blocked` 或 `PASS`，或 `fix proposal <change-id>` 完成修订后退出
- **THEN** `Next Step` 始终保持五行正文且命令固定携带 `<change-id>`：可修复分支推荐 `fix proposal <change-id>`，`fix proposal` 完成推荐切回同一审查会话执行 `review proposal <change-id>`，未授权/未核验 `[~] blocked` 使用 `Command: Wait`（禁止输出可执行 `fix`，且附带 `(a)/(b)/(c)` 或恢复编号选项），`review proposal PASS` 主 `Command` 为 `plan <change-id>` 且 `Alternate` 为 `finish <change-id>`

#### Scenario: Next step for change implementation review routes between fix change, re-review, and owner close-out

- **WHEN** `review change <change-id>` 输出预算内 `FIX REQUIRED`、已确认 `(a)` 授权、未授权/未核验 `[~] blocked` 或 `PASS`，或 `fix change <change-id>` 完成核对修复后退出
- **THEN** `Next Step` 始终保持五行正文且命令固定携带 `<change-id>`：可修复分支推荐 `fix change <change-id>`，`fix change` 完成推荐切回同一审查会话执行 `review change <change-id>`，未授权/未核验 `[~] blocked` 使用 `Command: Wait`（禁止输出可执行 `fix` 或原样重跑，且附带 `(a)/(b)/(c)` 或恢复编号选项）；`review change PASS` 先按正式记录白名单同步，再直接闭合已满足的 `tasks.md`/`board.md`（不强刷 `100%`）。仅在必需的正式记录目标不安全、无法确定或冲突时，按目标问题列编号选项并 Wait。全部验收完成用 none，仅余外部证据或授权用 Wait。只读环境未能写入 docs/reviews/<change-id>/、tasks.md 或 board.md 且执行者可补写时，与其他可执行本地工作采用同一 finish 路由。已有未闭合的聚焦范围优先，原样保留 finish <change-id> scope: <selector>，Gate 指明缺项。无聚焦或原范围已闭合时，唯一可定位事项使用限定范围的 finish，多项或无法缩小的本地工作用 finish <change-id>。有本地工作且恰有一个就绪未阻塞 WP 时，Alternate 为 do <change-id> <WP-XX>，否则为 none。

#### Scenario: Every Wait card pairs with numbered actionable owner options and explicit unblock instructions

- **WHEN** 任意 EngRelay v2 模式（`do`、`finish`、`review`、`review proposal|change`、`fix proposal|change`）因真歧义、未授权阻塞、缺失外部前置或未知标识拒写而输出 `Command: Wait`
- **THEN** 回复正文紧邻 `Next Step` 推荐卡前 MUST 给出 `1.`–`3.` 带编号的可操作选项或解除步骤（每项写明操作者应回复的具体授权/拍板内容或应执行的后续命令），`Gate` 字段写明当前唯一阻塞点；严禁只输出空泛的 `Command: Wait` 与 `Alternate: none` 而无后续行动指引

### Requirement: Change-level proposal and implementation review relay

EngRelay v2 SHALL 在统一 `engrelay` Skill 内提供 `review proposal [<change-id>]`、`fix proposal [<change-id>]`、`review change [<change-id>]` 与 `fix change [<change-id>]`，固定读写追加式 `.ai/relay/<change-id>/review-proposal.md` 与 `review-change.md`；`review change`/`fix change` 与既有 `board.md`/`wp-XX.md` 对同一未完成映射验收双向继承累计计数与恢复限制；`fix` 须先锁定变更身份并通过前置准入，任何拒绝均严格零写入（含 `CURRENT`）。

#### Scenario: Cross-platform proposal review and reconcile preserves planning boundary

- **WHEN** 独立审查会话执行 `review proposal <change-id>` 发现提案一致性或边界问题（输出 `FIX REQUIRED` 并写入 `.ai/relay/<change-id>/review-proposal.md`），随后另一规划会话执行 `fix proposal <change-id>`
- **THEN** `review proposal` 仅写入 `review-proposal.md`（及获准 `CURRENT` 元数据），只读核对相关代码与规范而不改动提案；`fix proposal` 仅修订 `openspec/changes/<change-id>/*` 并在 `review-proposal.md` 末尾追加修订反馈（严禁改产品源码/测试），复审可沿用同一未污染审查会话直接核对新增修订

#### Scenario: Cross-platform implementation review and reconcile uses fixed append-only report

- **WHEN** 独立审查会话执行 `review change <change-id>` 审查整项变更（涵盖完整 diff、OpenSpec 符合性与实测证据）并将发现写入 `.ai/relay/<change-id>/review-change.md`，随后实施会话执行 `fix change <change-id>`
- **THEN** `fix change` 逐条核对发现、仅修复确认成立的问题、运行针对性验证并在 `review-change.md` 末尾追加核对与验证反馈（保留原审查正文不变，不自动提交、归档或发布）；Round 2 通过后 `review change` 在 `review-change.md` 写入 `PASS` ，按约定同步正式记录后直接勾选完全满足的 `tasks.md` 与刷新 `board.md`（如有；不强刷 `100%`，不勾 `⚠️`/范围外项）后停止；仅当处于只读沙箱无法写入时由后续 `finish`/WP 兜底镜像

#### Scenario: Change-level reviewer stays read-only after FIX REQUIRED or in-session (a)

- **WHEN** 处于 `review proposal` 或 `review change` 模式的会话判定 `FIX REQUIRED` 或 `[~] blocked`，随后用户在当前审查会话直接要求顺手修改提案或代码（含回复 `(a)` 有限追加授权）
- **THEN** 该审查会话 SHALL NOT 修改docs/reviews/<change-id>/ 下的正式记录、任何 OpenSpec 文件、产品源码、配置或测试文件，仅将结论或保留原累计计数的 `(a)` 授权追加写入对应 `review-*.md` 并停止

#### Scenario: Change-level review enforces two-round cap and refuses unauthorized fix bypass

- **WHEN** `review proposal` 或 `review change` 在第 2 轮仍有未解决实质阻塞或连续两次出现相同失败签名进入 `[~] blocked`（`product|harness`），或 `review change` 处理的未完成映射验收在既有 `board.md`/`wp-XX.md` 中已两轮 `[~] blocked` 且未获 `(a)` 授权
- **THEN** `review change` 继承该同一未完成验收的累计计数与恢复限制（不得因新建 `review-change.md` 重新获得自治修复预算，也不将无关验收或提案阶段混并）；在未记录明确 `(a)` 授权（或未核验 `harness` 已恢复）前，对应 `fix` 命令 MUST 严格零写入拒绝绕过，切回 WP `do` 同样不得绕过变更级阻塞

#### Scenario: Fix command stops cleanly when review file is missing or already passed

- **WHEN** 锁定目标变更后发现 `.ai/relay/<change-id>/review-proposal.md`（或 `review-change.md`）不存在，或最新已完结轮次状态为 `PASS` 无待修复项，用户执行 `fix proposal`（或 `fix change`）
- **THEN** Agent MUST 严格零写入停止执行（包括不得新建、改写或回退更新 `.ai/relay/CURRENT` 到另一提案），提示先运行对应的 `review` 命令（或进入下一步规划/归档）

#### Scenario: Rejected fix preserves CURRENT pointer bytes and absent state

- **WHEN** `.ai/relay/CURRENT` 指向提案 A，提案 B 的报告已为 `PASS` 或未授权 `[~] blocked`，用户显式执行 `fix change B`；或 `.ai/relay/CURRENT` 不存在且仅有唯一活动变更 B 但其报告不可修复时用户执行简写 `fix change`
- **THEN** 上述失败准入均 MUST 严格保持 `.ai/relay/CURRENT` 的原始字节或不存在状态及所有项目文件完全不变；只有通过目标身份解析与全部准入校验的 `fix` 才允许按约定更新 `.ai/relay/CURRENT`

### Requirement: Whole-change finish closeout and direct no-plan execution

EngRelay v2 SHALL 提供 `finish [<change-id>] [scope: <selector>]`，支持整单/聚焦收口与无看板直出（`finish.md` ≤60 行摘要/≤15 行断点）。须连续推进本地编码与测试，禁仅调研早退、禁主观自判上下文/额度耗尽或借无关外部缺项停工（外部缺 `⚠️` 留未勾）；真歧义或阻塞报 1–3 个编号选项且 `Wait`。聚焦强制带 `scope:`，无前缀单标识均作 `<change-id>`（未知 Fail-Closed）；聚焦断点及只读兜底卡续携 `scope: <selector>`。无看板守 §1 `H` 下限（`> L` 前置建议 `plan`）；仅在改变或修复已 `[x] done` 上游生产行为/验收时先重开；仅空门禁自关，否则转 `review change`（`PASS` 由其直勾收口，`finish` 仅在只读时兜底镜像已满足项，也可续办未完成的本地事项）；未授权阻塞零写入。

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

## ADDED Requirements

### Requirement: 正式评审记录同步与独立性

EngRelay v2 SHALL 仅在独立 review change 已保存 PASS 后，允许将本轮结论同步至以 OpenSpec 变更所在主仓根目录为基准、当前变更明确要求且可安全定位的 docs/reviews/<change-id>/ 索引与轮次记录。MUST 保留人工内容和历史，只写范围、输入、结论、验证摘要、证据引用和未决项。此例外不适用于其他审查模式、修复授权或非 PASS 结论。

#### Scenario: 仅剩正式记录
- **WHEN** 全部其他条件满足且项目明确指定索引和本轮文件
- **THEN** 审查者先写轮次再同步索引，回读一致后直接关闭满足项、刷新已有看板并输出 `Command: none`，不再交接 finish

#### Scenario: 无授权或目标不安全
- **WHEN** 未要求正式记录、结论为 FIX REQUIRED 或 blocked，或要求的路径越界、链接逃逸、混用或存在冲突
- **THEN** 不写该档案，不修改产品、测试、配置、架构、事故报告或需求设计；无记录要求时正常路由，非 PASS 沿用修复或阻塞规则，必需目标无法安全确定时保留未勾并 Wait

#### Scenario: 部分同步后恢复
- **WHEN** 原始 PASS 已保存但索引写入失败，执行会话可补写
- **THEN** 明示缺项并交接限定范围的 finish，相关任务保持未勾；按变更、轮次和输入核对后只补缺项，重复恢复不得重复追加、覆盖历史或消耗审查轮次

### Requirement: 审查后按剩余验收交接

EngRelay v2 SHALL 在 finish 交审前预检本地文档和正式记录目标，交审后按最新有效 PASS 逐项匹配输入和覆盖范围。审查后路由 MUST 优先于最后一个就绪 WP 的通用推荐，保持五行卡片与原有阻塞限制。

#### Scenario: 交审前核对目标
- **WHEN** finish 准备提交独立审查且任务要求正式记录
- **THEN** 核对本地文档、主仓内的索引和轮次目标，禁止预填 PASS，必需目标不安全或冲突时列出编号选项并 Wait

#### Scenario: 聚焦范围优先于单项缩小
- **WHEN** 当前 scope: section 4 未闭合，只读审查仅缺 4.2 的正式记录同步，执行者可补写
- **THEN** 保持 Command 为 finish demo scope: section 4，Gate 明示仅补 4.2，不改为 scope: 4.2

#### Scenario: 多项工作可直接执行
- **WHEN** 无聚焦或原范围已闭合，尚余多个本地事项且只有 WP-05 就绪未阻塞
- **THEN** 输出 Command 为 finish demo，Alternate 为 do demo WP-05，不因事项多而 Wait

#### Scenario: 仅剩外部证据
- **WHEN** 正式记录已同步，最后一个就绪 WP 仅缺现场验证或外部授权
- **THEN** 保留未勾和实际权重进度，列出 1–3 个编号选项，Gate 指明缺项，Command 为 Wait，Alternate 为 none

#### Scenario: 尚有实质文档修正
- **WHEN** 4.2 尚需修正架构描述，4.1 仅缺现场证据，当前没有其他聚焦约束
- **THEN** 审查者保留 4.2 未勾并输出 `Command: finish demo scope: 4.2`（变更名为 demo），Gate 说明继承结果及修订内容。新修订的实质文档须独立判断门禁。仅在 Risk S、无显式审查、不受未解除的 M/H WP 门禁约束且未触及 §1 H 下限时，执行者才可在检查通过、全部子项满足后自关。否则保持未勾，交接 review change <change-id> 复审该未审项及受影响范围，H 修复须独立复验。输入匹配且未受影响的旧项继续继承 PASS。
#### Scenario: 原有门禁仍约束实质修订
- **WHEN** 4.2 所属 H 级 WP 门禁未解除，执行者修订架构描述但验收语义未变
- **THEN** 4.2 保持未勾，输出 review change demo，不能以自检代替独立验证或直接 Wait

#### Scenario: 空门禁的文档修订
- **WHEN** 4.2 为 S 且无显式审查、未受 M/H 门禁约束、未触及 H 下限，检查通过且全部子项满足，仅剩 4.1 的现场证据
- **THEN** 关闭 4.2，保留 4.1 未勾并 Wait

#### Scenario: 记录差异不使结论失效
- **WHEN** 实际差异仅为忠实转录、索引、任务勾选、进度或既有证据引用
- **THEN** 沿用对应 PASS，不因这些差异重跑全量测试或再次交审；已有聚焦范围未闭合时交接原样保留选择器

#### Scenario: 实质漂移或无法证明匹配
- **WHEN** 产品行为、配置、测试逻辑或验收语义改变，或无法确认所涉输入一致
- **THEN** 禁止对受影响项继承 PASS，按原规则重开及独立复审，保留累计历史和未受影响项；不得仅按文件名豁免文档

### Requirement: 按责任和证据映射验收

EngRelay v2 SHALL 在提案评审提示可独立验收的职责拆分，在 plan 中映射相应证据，保持 tasks.md 为唯一实施清单。

#### Scenario: 旧任务合并多种职责
- **WHEN** 同一任务含独立验证、正式记录、业务文档修正及外部验证
- **THEN** 分别记录证据与缺口，仅全部满足后勾选，不擅改提案、增加 WP 或拆分权重
