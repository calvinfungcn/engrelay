# Spec Delta

## ADDED Requirements

### Requirement: Whole-change finish closeout and direct no-plan execution

EngRelay v2 SHALL 在统一 `engrelay` Skill 中提供 `finish [<change-id>]`，支持规划后剩余任务与跨 WP 联调缺陷收口及无看板直出实施（写 `<= 60` 行摘要与 `<= 15` 行断点至 `.ai/relay/<change-id>/finish.md`）。无看板时 MUST 依既有 §1 下限（鉴权/安全/资金/数据/跨系统契约/迁移/发布门禁必为 `H`）评门禁并遵守 `> L` 边界引导；修补波及既有 `[x]` 验收时 MUST 于断点或转审前仅重开受影响验收（保历史计数）并刷新 `tasks.md`/`board.md`；仅空门禁可自关，否则转 `review change`，仅当其 `PASS` 输入匹配且覆盖对应验收时可镜像关闭；未授权阻塞零写入拒绝。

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

## MODIFIED Requirements

### Requirement: Platform-native continuous execution and lightweight checkpointing

在 `do` 模式下，当前平台 SHALL 在所属 WP 范围内连续完成局部设计、编码、针对性测试与自简 diff，退出时向 `.ai/relay/<change-id>/wp-XX.md` 写入不超过 60 行摘要并报告 `DONE|DONE_WITH_CONCERNS|NEEDS_CONTEXT|BLOCKED`。仅当该 WP 适用的独立审查/验证要求为空（风险保持 `S` 且无显式审查要求）时允许直接关闭；若发现实际风险高于计划，MUST 立即刷新风险与门禁，不得以 `DONE_WITH_CONCERNS` 自关。若联调发现源自上游 WP 的范围外缺陷，MUST 拒绝跨包越界修改并导向可执行命令，严禁回指自指 `do <change-id> <WP-XX>`。额度不足时追加 ≤15 行断点；遇 `BLOCKED` 必须换策略。

#### Scenario: Quota exhaustion triggers lightweight checkpoint without review

- **WHEN** 执行者在 WP 尚未完成时收到保存断点指令
- **THEN** 仅向 `wp-XX.md` 追加不超过 15 行断点（已完成、未完成、踩坑、下一步），不启动审查轮次，另一平台可直接从断点继续执行 `do`

#### Scenario: Risk escalation during execution refreshes review gate

- **WHEN** 原标为 `S` 的 WP 在 `do` 阶段被发现触及安全或跨系统契约边界
- **THEN** 执行者将风险上调为 `M` 或 `H`，写入 `wp-XX.md` 并刷新必需的独立审查或验证要求，不得直接将 WP 标为 `[x] done`

#### Scenario: Risk S with explicit review request cannot direct-close

- **WHEN** 风险为 `S` 的 WP 存在用户或项目显式要求的独立审查
- **THEN** 即使自测全部通过，执行者也不得在 `do` 阶段直接将 WP 标为 `[x] done`，必须转入 `review`

#### Scenario: Low-risk S WP with empty review gate closes directly

- **WHEN** 风险保持为 `S` 且无显式审查要求的 WP 完成编码与必跑验证且全部通过
- **THEN** 执行者记录精简摘要并将 `board.md` 中该 WP 状态更新为 `[x] done`，直接关闭而不派发独立审查

#### Scenario: Upstream WP defect in do refuses cross-WP edit without self-referential command

- **WHEN** 下游 `do <change-id> <WP-XX>` 在联调中定位到源自上游 `WP-YY` 的实现缺陷，且按范围边界拒绝越界修改上游代码
- **THEN** 执行者记录已取得证据与定位结论后停在未完成态，`Next Step` 严禁输出自指的 `Command: do <change-id> <WP-XX>`，而 MUST 根据上游预算分别路由至可执行的 `do <change-id> <WP-YY>`、`finish <change-id>`，或在 `WP-YY` 已阻塞时输出 `Command: Wait`

### Requirement: Hard two-round circuit breaker and cumulative acceptance history

每个 WP 及变更级审查最多允许 2 轮自治复核。第 2 轮核验原 `BLOCKER` 与修复影响面新引入的实质 `BLOCKER`（禁升 `NOTE`）；未解决或两次同一签名 MUST 立即标为 `[~] blocked`（`product|harness`）。累计计数与失败签名绑定未完成映射验收，SHALL NOT 因重 `plan`、拆分、改名、换平台或在 WP、`finish` 与 `review change`/`fix change` 间切换而清零，也不将不相关验收或阶段强行合并。

#### Scenario: Round 2 rejects fix-introduced P1 regression

- **WHEN** 第 1 轮 `BLOCKER` 已修复，但修复代码在受影响范围内引入新的 P1 权限或契约缺陷
- **THEN** 第 2 轮复核不得判定 `PASS`，记录该新 `BLOCKER` 后立即将 WP 标为 `[~] blocked` 并交由人工裁决，不自动开启第 3 轮

#### Scenario: Re-planning or splitting does not reset cumulative ceiling

- **WHEN** 某 WP 经两轮失败进入 `[~] blocked` 后，用户或代理重新执行 `plan`、改名 WP ID 或拆出子包处理同一未完成验收
- **THEN** 新条目继承原累计 verdict 与失败签名历史，不自动获得新的 2 轮自治修复预算

#### Scenario: Change-level review inherits exhausted WP limits for the same unfinished acceptance

- **WHEN** 某 WP 已因特定未完成映射验收两轮失败进入 `[~] blocked` 且负责人尚未授权 `(a)`，随后独立会话运行 `review change <change-id>`
- **THEN** 首次 `review change` 可按当前证据报告问题但须继承该未完成验收的累计历史与阻塞限制；未获 `(a)` 授权的 `fix change` 不得借新报告 `Round 1` 实施修复，仅在负责人明确给出 `(a)` 后才可保留累计计数执行受限修复；与该阻塞项不同的独立验收及先前的提案阶段审查不因 `<change-id>` 相同而误累计

#### Scenario: WP execution cannot bypass a change-level blocked acceptance

- **WHEN** `review change <change-id>` 将某未完成映射验收标为 `[~] blocked` 且未获 `(a)` 授权（或 `harness` 前置未恢复）
- **THEN** 返回或新开对应 WP 执行 `do <change-id> <WP-XX>` 时 MUST 继承该未完成验收的阻塞与累计历史，未获明确 `(a)` 授权或未核验恢复前不得绕过执行

#### Scenario: Switching from blocked WP or change review to finish inherits cumulative history

- **WHEN** 某未完成映射验收已在 WP `review` 或 `review change` 中累计失败签名并进入 `[~] blocked`，操作者切往 `finish <change-id>`
- **THEN** `finish` MUST 继承该同一验收的原累计 verdict 计数与阻塞限制，不因更换为整单收口模式而清零或重获 2 轮自治修复预算

### Requirement: Explicit recovery from blocked state

从 `[~] blocked` 恢复执行 SHALL 遵循可核查授权：`harness` 类环境或工具故障在确认恢复条件已真实满足后，可恢复执行受阻检查；`product` 缺陷或达到两轮上限的阻塞 MUST 经负责人明确处置（有限追加一次修复/复核额度、明确延后并保留 OpenSpec 未勾选，或有限接受已知限制）。审查会话收到 `(a)` 后仍只记录并停机；执行车道会话（`do`/`finish`/`fix`）在会话内获显式 `(a)` 授权时，MUST 保留原累计计数记录该授权并在同会话直接完成受限修复。有限接受已知限制 MUST 独立记录限制条件，SHALL NOT 伪记为必需技术验证已通过。

#### Scenario: Owner grants bounded extra cycle for blocked WP

- **WHEN** 负责人针对 `[~] blocked` 的 WP 明确授权一次有限修复与复核范围
- **THEN** 该 WP 在保留原累计 verdict 与失败记录的前提下恢复执行该有限范围，完成后仍须受该有限范围约束

#### Scenario: Owner accepts known limitation distinctly

- **WHEN** 负责人明确决定接受某项已知非致命限制而非继续修复
- **THEN** 看板与 WP 记录标明“负责人有限接受（含具体未验证/限制范围）”，不得将其记为必需技术验证通过

#### Scenario: Execution session records explicit in-session (a) authorization and executes bounded fix directly

- **WHEN** 处于执行车道（`do`、`finish`、`fix proposal` 或 `fix change`）的会话遇到待授权 `[~] blocked`，随后负责人在该会话调用或同会话后续消息中明确授予有限追加 `(a)` 范围
- **THEN** 执行会话 MUST 在保留原累计 verdict 与失败签名历史的前提下记录该 `(a)` 授权，并在当前同一会话内立即完成该有限范围内的修复与对应自检，再输出指向独立 `review` 会话的推荐卡，不得仅写日志后空转退回等待下一轮人工重启

### Requirement: Isolated per-change state and optional diagnostics

EngRelay v2 运行态（含 `board.md`、`wp-XX.md`、`finish.md`、`review-proposal.md` 与 `review-change.md`）SHALL 排除在 Git 外并隔离于 `full`/`lite`；`docs/engrelay.config.md` 留空不阻塞也不跳过验收。v2 SHALL 先按活动变更身份解析并锁定单行 `.ai/relay/CURRENT`（`finish` 与变更级命令使用活动 `openspec/changes/<id>/` 或 `board.md`，不以报告过滤），仅准入通过后写 `CURRENT`，缺失/失效且多候选停机，不自动激活流程，`doctor.ps1` 严格零写入。

#### Scenario: Multiple OpenSpec changes stay isolated

- **WHEN** 同一项目并行推进两个不同的 OpenSpec 变更
- **THEN** 各自运行态分别保存在 `.ai/relay/<change-id-a>/` 与 `.ai/relay/<change-id-b>/`，互不覆盖且不干扰既有 `.ai/handoff.md` 历史

#### Scenario: Blank personal quota calibration does not block planning

- **WHEN** `docs/engrelay.config.md` 中的平台额度手感备忘或命令栏位留空
- **THEN** `plan`、`do`、`review` 正常启动规划与执行，但必需的成果验收不得因配置留空而被跳过

#### Scenario: Plan and explicit change-id commands update CURRENT pointer

- **WHEN** 用户执行 `plan <change-id>`，或在已激活的 `do` / `review` 命令中显式传入有效的 `<change-id>`
- **THEN** 本次调用固定锁定该 `<change-id>`（不受其他会话并发修改 `CURRENT` 影响），并将单行 `<change-id>` 写入 `.ai/relay/CURRENT`，同时在回复首行回显生效的 `Change: <change-id>`

#### Scenario: Shorthand command resolves active change from CURRENT pointer

- **WHEN** 用户手工省略提案名发送 `do WP-XX` 或 `review WP-XX`，且 `.ai/relay/CURRENT` 指向有效的 `.ai/relay/<change-id>/board.md`（即使项目内同时存在多个有效看板）
- **THEN** Agent 按 `.ai/relay/CURRENT` 解析并在本次调用全程锁定该 `<change-id>` 执行对应模式，在回复首行显式回显 `Change: <change-id>`

#### Scenario: Missing or stale CURRENT falls back only when unambiguous

- **WHEN** 用户省略提案名发送 `do WP-XX` 或 `review WP-XX`，且前提为 `.ai/relay/CURRENT` 缺失或指向不存在的 `board.md`
- **THEN** 若 `.ai/relay/` 下仅存在唯一有效 `board.md` 则自动选用并补写 `CURRENT`；若存在两个及以上有效 `board.md` 或零个有效 `board.md` 则 MUST 列出候选目录（或提示先执行 `plan`）并停止，禁止盲猜执行

#### Scenario: CURRENT pointer never auto-activates workflow and doctor inspects it read-only

- **WHEN** 项目存在 `.ai/relay/CURRENT`（包括有效、指向已归档目录的失效指针，或含路径穿越/非法字符的损坏指针）且在 `optional` 模式下执行只读 `doctor.ps1` 或处理未选择 EngRelay 的普通任务
- **THEN** 非 EngRelay 任务保持不自动激活且不写 `CURRENT`；`doctor.ps1` 严格零写入，对有效指针输出活动提案状态（退出 0），对目标缺失的失效指针给出非致命提示（退出 0），对含路径分隔符、`..`、重解析点或非法字符的损坏指针拒绝（退出 1）

#### Scenario: Change-level commands resolve active change without requiring board.md

- **WHEN** 变更尚处于 `plan` 前仅存在 `openspec/changes/<change-id>/`（或含 `board.md`），用户执行显式 `review|fix proposal|change <change-id>` 或省略提案名简写
- **THEN** 目标身份解析只核验活动变更身份（`openspec/changes/<id>/` 排除 `archive/`，或 `change` 命令可用的 `board.md`），绝不以 `review-*.md` 是否存在作为筛选门槛；显式 `<change-id>` 仅在变更身份合法且命令准入（对 `fix` 含前置检查）通过后才锁定并写 `CURRENT`；简写优先按有效 `CURRENT` 锁定该变更身份，仅当 `CURRENT` 本身缺失或指向非活动变更时按唯一活动变更回退，多候选或零候选 MUST 列候选停止；并发切走 `CURRENT` 不影响已有单次调用锁

#### Scenario: Valid CURRENT without review report stops instead of falling back to another change

- **WHEN** 存在两个活动变更 A 与 B，`.ai/relay/CURRENT` 指向有效的活动变更 A 且 A 尚无 `review-proposal.md`（或 `review-change.md`），而 B 存在 `FIX REQUIRED` 报告，用户发送简写 `fix proposal`（或 `fix change`）
- **THEN** Agent MUST 先锁定当前活动变更 A，随后在只读前置检查中因 A 缺失对应报告而严格零写入停止（提示先执行 `review proposal A` / `review change A`），严禁回退或改选 B，也不得修改 A、B 或 `.ai/relay/CURRENT`

#### Scenario: Doctor recognizes active pre-plan change review pointer read-only

- **WHEN** `.ai/relay/CURRENT` 格式安全合法且尚无 `.ai/relay/<id>/board.md`，对比“存在 `openspec/changes/<id>/` 与 `.ai/relay/<id>/review-proposal.md`（或 `review-change.md`）”与“缺少活动变更目录或报告均不存在”以及“路径含重解析点/穿越”执行 `doctor.ps1`
- **THEN** 前者输出有效的 `plan` 前变更审查指针状态（退出 0，严格零写入）；缺少对应活动锚点仍输出非致命失效提示 `board.md missing`（退出 0，零写入）；若 `.ai/relay/CURRENT`、`openspec/changes/<id>` 或报告路径触发 `Safe-Path` 重解析点/越界检查则立即拒绝（退出 1，零写入）

#### Scenario: Doctor inspects finish.md and recognizes direct no-plan CURRENT pointer read-only

- **WHEN** `.ai/relay/CURRENT` 格式安全合法且无 `.ai/relay/<id>/board.md`，对比“存在 `openspec/changes/<id>/`（非 `archive/`）与 `.ai/relay/<id>/finish.md`”与“缺少活动变更目录”以及“`.ai/relay/*/finish.md` 或相关路径含重解析点/连接点/符号链接”执行 `doctor.ps1`
- **THEN** 前者只读巡检 `finish.md` 计数并输出有效的无 `plan` 直出指针状态（退出 0，严格零写入）；缺少对应活动锚点输出非致命失效提示（退出 0，零写入）；任何路径触发 `Safe-Path` 重解析点或越界检查均立即拒绝（退出 1，零写入）

#### Scenario: Change-level review files never auto-activate workflow

- **WHEN** 项目 `WorkflowMode` 为 `optional`，工作区已存在 `.ai/relay/<change-id>/review-proposal.md`、`review-change.md`、`finish.md` 或 `.ai/relay/CURRENT`，用户运行未显式选择 EngRelay 的任务
- **THEN** Agent 不得自动激活 EngRelay，也不得改写上述文件或 `.ai/relay/CURRENT`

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

- **WHEN** `finish <change-id>` 因额度断点停止、完成含 `M`/`H`/显式门禁待独立审查的实现、完成空门禁 `S` 自关或镜像 `review change PASS` 收口，或因未授权阻塞停机
- **THEN** `Next Step` 推荐卡始终保持五行正文且跨会话命令固定携带 `<change-id>`：断点续跑输出 `Command: finish <change-id>`（不启动审查）；存在 `M`/`H` 或显式门禁输出 `Command: review change <change-id>`；空门禁 `S` 直关或已按 §7.3 镜像 `PASS` 收口输出 `Command: none`；未授权/未核验 `[~] blocked` 输出 `Command: Wait`

#### Scenario: Next step for proposal review routes between fix proposal, re-review, and plan

- **WHEN** `review proposal <change-id>` 输出预算内 `FIX REQUIRED`、已确认 `(a)` 授权、未授权/未核验 `[~] blocked` 或 `PASS`，或 `fix proposal <change-id>` 完成修订后退出
- **THEN** `Next Step` 始终保持五行正文且命令固定携带 `<change-id>`：可修复分支推荐 `fix proposal <change-id>`，`fix proposal` 完成推荐切回同一审查会话执行 `review proposal <change-id>`，未授权/未核验 `[~] blocked` 使用 `Command: Wait`（禁止输出可执行 `fix`），`review proposal PASS` 主 `Command` 为 `plan <change-id>` 且 `Alternate` 为 `finish <change-id>`

#### Scenario: Next step for change implementation review routes between fix change, re-review, and owner close-out

- **WHEN** `review change <change-id>` 输出预算内 `FIX REQUIRED`、已确认 `(a)` 授权、未授权/未核验 `[~] blocked` 或 `PASS`，或 `fix change <change-id>` 完成核对修复后退出
- **THEN** `Next Step` 始终保持五行正文且命令固定携带 `<change-id>`：可修复分支推荐 `fix change <change-id>`，`fix change` 完成推荐切回同一审查会话执行 `review change <change-id>`，未授权/未核验 `[~] blocked` 使用 `Command: Wait`（禁止输出可执行 `fix` 或原样重跑），`review change PASS` 若仍有 `board.md` 或 `tasks.md` 待镜像收口则输出 `Command: finish <change-id>`，均已收口则输出 `Command: none` 并交由负责人决定是否执行 OpenSpec 归档/提交/发版
