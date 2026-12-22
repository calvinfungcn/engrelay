## MODIFIED Requirements

### Requirement: Hard two-round circuit breaker and cumulative acceptance history

每个 WP、提案及变更级审查最多 2 轮自治复核。每个 `BLOCKER` MUST 声明有限可核验通过条件；第 2 轮核验原 `BLOCKER` 与修复影响面新实质 `BLOCKER`（禁升 `NOTE`）。首轮发现契约不可有限验证/无法闭合，或二轮/同签名 `design` 熔断时，MUST 标 `[~] blocked`（`failure_class: design`）并给出唯一 `triage <change-id> target: <WP-XX|proposal|change>`；预算内可闭合 `product` 走修复，未授权 `product` 与未核验 `harness` 仍 `Wait`。累计历史绑定未完成映射验收，SHALL NOT 清零。

#### Scenario: Round 2 rejects fix-introduced P1 regression

- **WHEN** 第 1 轮 `BLOCKER` 已修复，但修复代码在受影响范围内引入新的 P1 权限或契约缺陷
- **THEN** 第 2 轮复核不得判定 `PASS`，记录该新 `BLOCKER` 及有限通过条件后立即将 WP 标为 `[~] blocked` 并输出根因分诊（`product` 保持 `Command: Wait` 与 `(a)/(b)/(c)`，`design` 路由唯一 `triage` 命令），不自动开启第 3 轮

#### Scenario: Reviewer classifies unclosed or contradictory spec as design and routes to triage

- **WHEN** 独立审查在 WP `review`、`review proposal` 或 `review change` 中（无论是首轮发现原契约自相矛盾、拆包边界错误或自动化规则依赖无边界自由文本而无法闭合定义通过条件，还是第 2 轮/同一签名连续两轮不收敛触发 `design` 熔断，即使同轮混有可闭合 `product` 项）
- **THEN** 审查者 MUST 立即标为 `[~] blocked`、定性 `failure_class: design` 并给出 2–4 行根因分诊，给出唯一主推荐命令 `Command: triage <change-id> target: <WP-XX|proposal|change>`（WP 级用 `target: <WP-XX>`、提案级用 `target: proposal`、变更级用 `target: change`），严禁同时要求 `Command: Wait`、严禁对首轮不可验证契约走预算内 `fix proposal`/`fix change`/`do`，亦严禁继续推荐盲修代码的 `(a)` 或每轮临时构造新自由文本反例打地鼠

#### Scenario: Blocker states finite verifiable pass criteria

- **WHEN** 独立审查在 `review`、`review change` 或 `review proposal` 中提出任意 `BLOCKER`
- **THEN** 该 `BLOCKER` MUST 同时写明有限、可客观复核的通过条件，使修复者与下一轮复核有明确闭合边界；若在首轮即发现原契约无法闭合，则直接升级为 `[~] blocked`（`failure_class: design`）并路由唯一 `triage <change-id> target: <WP-XX|proposal|change>`，而非走预算内修复

#### Scenario: Re-planning or splitting does not reset cumulative ceiling

- **WHEN** 某 WP 经两轮失败进入 `[~] blocked` 后，用户或代理重新执行 `plan`、`triage`、改名 WP ID 或拆出子包处理同一未完成验收
- **THEN** 新条目继承原累计 verdict 与失败签名历史，不篡改或清零审计记录

#### Scenario: Change-level review inherits exhausted WP limits for the same unfinished acceptance

- **WHEN** 某 WP 已因特定未完成映射验收两轮失败进入 `[~] blocked` 且尚未获得对应类型的有效恢复授权，随后独立会话运行 `review change <change-id>`
- **THEN** 首次 `review change` 可按当前证据报告问题但须继承该未完成验收的累计历史与阻塞限制；未获对应有效授权（`product` 需 `(a)`、`design` 需 `triage` 阶段 2 确认修订、`harness` 需核验环境恢复）前，`fix change` 不得借新报告 `Round 1` 实施修复；与该阻塞项不同的独立验收及先前的提案阶段审查不因 `<change-id>` 相同而误累计

#### Scenario: WP execution cannot bypass a change-level blocked acceptance

- **WHEN** `review change <change-id>` 将某未完成映射验收标为 `[~] blocked` 且未获对应类型的有效恢复授权（或 `harness` 前置未核验恢复）
- **THEN** 返回或新开对应 WP 执行 `do <change-id> <WP-XX>` 时 MUST 继承该未完成验收的阻塞与累计历史，未获对应有效授权或未核验恢复前不得绕过执行

#### Scenario: Switching from blocked WP or change review to finish inherits cumulative history

- **WHEN** 某未完成映射验收已在 WP `review` 或 `review change` 中累计失败签名并进入 `[~] blocked`，操作者切往 `finish <change-id>`
- **THEN** `finish` MUST 继承该同一验收的原累计 verdict 计数与阻塞限制，不因更换为整单收口模式而清零或重获 2 轮自治修复预算

### Requirement: Explicit recovery from blocked state

从 `[~] blocked` 恢复执行 SHALL 严格匹配 `failure_class` 且互不可替代：`harness` 须核验环境已恢复；`product`/上限须负责人处置 `(a)/(b)/(c)`（仅此可由执行车道在会话内凭显式 `(a)` 直接受限修复）；`design` 须经 `triage` 阶段 2 获负责人确认最新 `Triage-ID` 修订，普通 `(a)` 严禁替代方案确认或环境核验。确认修订后保留历史，仅对同一验收授予跨车道合并 1 次修复+独立复验（提案级直接复验），消费后跨车道或重放确认 SHALL NOT 再授预算；有限接受不得伪记技术通过。

#### Scenario: Owner grants bounded extra cycle for blocked WP

- **WHEN** 负责人针对 `product` 类 `[~] blocked` 的 WP 明确授权一次有限修复与复核范围
- **THEN** 该 WP 在保留原累计 verdict 与失败记录的前提下恢复执行该有限范围，完成后仍须受该有限范围约束

#### Scenario: Design block recovers via Orchestrator triage with owner sign-off and single-use cross-lane budget

- **WHEN** 审查判定 `failure_class: design` 并路由 `triage <change-id> target: <WP-XX|proposal|change>`，Orchestrator 输出携带 `Triage-ID` 的主推荐方案 A 与备选方案 B 后，负责人明确确认最新 `Triage-ID` 的契约修订方案
- **THEN** Orchestrator 在既有归口记录中登记 `## Recovery / Owner disposition`（绑定该 `Triage-ID` 与映射验收并完整保留原全部累计计数与失败签名）、同步修订 OpenSpec（及已有 `board.md`），仅对该同一映射验收授予跨全部执行与审查车道合并 1 次受控修复 + 1 次独立复验预算（提案级直接路由 `review proposal <change-id>` 复验），不篡改既有审查历史；该 1 次预算消费后，切往其他执行车道或重放同一确认记录 MUST 零写入拒绝，不再授予额外预算

#### Scenario: Owner accepts known limitation distinctly

- **WHEN** 负责人明确决定接受某项已知非致命限制而非继续修复
- **THEN** 看板与归口记录标明“负责人有限接受（含具体未验证/限制范围）”，不得将其记为必需技术验证通过

#### Scenario: Execution session records explicit in-session (a) authorization and executes bounded fix directly

- **WHEN** 处于执行车道（`do`、`finish`、`fix proposal` 或 `fix change`）的会话遇到待授权的 **`product`/两轮上限** `[~] blocked`，随后负责人在该会话调用或同会话后续消息中明确授予有限追加 `(a)` 范围；对比针对 `failure_class: design` 或恢复条件尚未核验的 `failure_class: harness` 阻塞传入普通 `(a)`
- **THEN** 前者执行会话 MUST 在保留原累计 verdict 与失败签名历史的前提下记录该 `(a)` 授权，并在当前同一会话内立即完成该有限范围内的修复与对应自检，再输出指向独立 `review` 会话的推荐卡，不得仅写日志后空转退回等待下一轮人工重启；后者普通 `(a)` 严禁替代 `triage` 方案确认或 `harness` 环境恢复核验，执行会话 MUST 严格零写入拒绝（含保持 `CURRENT` 不变）并输出带编号恢复/分诊选项与 `Command: Wait`

#### Scenario: Inherited WP design block refuses before sign-off and blocks replay across lanes

- **WHEN** 某 WP 未完成映射验收因 `failure_class: design` 进入 `[~] blocked` 并被 `review change`、`fix change`、`finish` 或 `do` 继承，先后经历：（1）`triage` 阶段 2 确认前尝试执行（含带普通 `(a)`）；（2）经 `triage` 阶段 2 唯一确认修订契约后执行一次修复及独立复验；（3）该一次预算消费后切往另一执行车道（如 `do`↔`finish`↔`fix change`）或重放同一 `## Recovery / Owner disposition` 确认记录
- **THEN** （1）确认前所有执行车道均 MUST 零写入拒绝（含 `CURRENT` 不变）；（2）确认修订后仅该同一映射验收可执行一次受控修复及随后一次独立复验（无关阻塞验收保持拒绝）；（3）消费后跨车道切换或重放同一确认 MUST 零写入拒绝，不得再次授予修复或复验预算

### Requirement: Actionable next-step recommendation card

每次 `plan`、`triage`、`do`、`finish`、`review`、`review proposal|change` 与 `fix proposal|change` 结束时，Agent SHALL 输出固定五行正文（`Primary`、`Command`、`Axes`、`Gate`、`Alternate`）的 `Next Step` 推荐卡（仅建议，不自启会话或自授额度），跨会话命令携带固定 `<change-id>`（分诊命令携带 `target: <WP-XX|proposal|change>`）。审查优先级为：首轮不可验证或二轮 `design` → 唯一 `triage`；预算内 `product` → 修复；未授权 `product`/未恢复 `harness` → `Wait`（卡前列 1–3 编号选项，`Gate` 指明唯一卡点）。

#### Scenario: Next step after design block in WP, proposal, or change review routes uniquely to triage

- **WHEN** WP `review`、`review proposal` 或 `review change` 在首轮即发现契约不可有限验证/无法闭合，或在第 2 轮/同签名因 `failure_class: design` 或连续不收敛卡死触发熔断
- **THEN** `Next Step` 推荐卡将 `Primary` 设为 Orchestrator 分诊会话、`Command` 设为唯一显式目标命令 `triage <change-id> target: <WP-XX|proposal|change>`，绝不输出 `Command: Wait`，亦不对首轮不可验证契约输出预算内 `fix proposal` / `fix change` / `do`

#### Scenario: Next step after triage Phase 1 waits with Option A and Option B while Phase 2 routes to execution

- **WHEN** `triage <change-id> target: <WP-XX|proposal|change>` 完成阶段 1 只读根因分析与方案起草，对比负责人按唯一匹配最新 `Triage-ID` 确认契约修订并完成阶段 2 修订后退出
- **THEN** 阶段 1 在推荐卡前列出带编号、显式包含目标与最新 `Triage-ID` 的主推荐方案 A（含精确改动摘要）与备选方案 B（或延后/有限接受）并输出 `Command: Wait`；阶段 2 在完成 OpenSpec（及已有 `board.md`）修订后，按归口范围输出 `Command: do <change-id> <WP-XX>`、`fix change <change-id>`、`finish <change-id>` 或 `review proposal <change-id>`

#### Scenario: Next step after do completion with active review gate

- **WHEN** `do` 完成具有独立审查门禁（`M`/`H`/显式要求）的 WP 并写入执行摘要
- **THEN** 回复末尾输出 `Next Step` 推荐卡，给出唯一首选动作（切往独立 `Review` 会话，可复用未改码审查会话），附显式携带提案名的可复制命令 `review <change-id> <WP-XX>` 及该 WP 的风险、难度、体量/节奏与必需验证说明，且不在当前会话执行审查

#### Scenario: Next step after FIX REQUIRED or confirmed bounded extra cycle directs back to fixer session

- **WHEN** `review` 在两轮预算内输出可闭合 `product` `FIX REQUIRED`，或已确认负责人针对 `product` 阻塞明确给出的 `(a)` 有限追加修复/复核授权并写入记录（保留原累计计数）
- **THEN** `Next Step` 推荐卡给出唯一首选动作：切回实施/修复会话执行固定提案身份的 `do <change-id> <WP-XX>`（提示修复后切回当前审查会话复核），不重复索要已经确认的 `(a)` 批准，也不在当前审查会话修改代码

#### Scenario: Next step for unauthorized product block or unverified harness block withholds repair command

- **WHEN** WP 进入未获负责人恢复授权的 `product`/两轮上限 `[~] blocked`，或进入恢复条件尚未满足/未核验的 `harness` `[~] blocked`（非 `failure_class: design` 分诊场景）
- **THEN** `Next Step` 推荐卡 SHALL NOT 为该受阻 WP 生成可执行的 `do` 修复或原样重跑命令（也不得自授新轮次），MUST 输出 `Command: Wait` 并紧邻卡前列 1–3 个带编号选项，首选动作分别标明“等待负责人决定 `(a)/(b)/(c)`”或“恢复并核验前置环境条件”，若另有依赖就绪且独立未受阻的 WP 可标为次要/条件备选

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

- **WHEN** `review proposal <change-id>` 输出首轮不可验证或二轮/同签名 `design` 阻塞、预算内可闭合 `product` `FIX REQUIRED`、已确认 `product` 适用 `(a)` 授权、未授权 `product` 熔断或未核验 `harness` `[~] blocked` 或 `PASS`，或 `fix proposal <change-id>` 完成修订后退出
- **THEN** `Next Step` 始终保持五行正文且命令固定携带 `<change-id>`：首轮不可有限验证或二轮/同签名 `design` 阻塞一律优先路由唯一 `Command: triage <change-id> target: proposal`（既不走预算内 `fix proposal` 也不输出 `Wait`）；普通预算内可闭合 `product` `FIX REQUIRED` 或已确认 `product` 适用 `(a)` 授权推荐 `fix proposal <change-id>`；`fix proposal` 完成推荐切回同一审查会话执行 `review proposal <change-id>`；未授权 `product`/上限 `[~] blocked` 或未核验 `harness` `[~] blocked` 使用 `Command: Wait`（禁止输出可执行 `fix`，且附带 `(a)/(b)/(c)` 或恢复编号选项）；`review proposal PASS` 主 `Command` 为 `plan <change-id>` 且 `Alternate` 为 `finish <change-id>`

#### Scenario: Next step for change implementation review routes between fix change, re-review, and owner close-out

- **WHEN** `review change <change-id>` 输出首轮不可验证或二轮/同签名 `design` 阻塞、预算内可闭合 `product` `FIX REQUIRED`、已确认 `product` 适用 `(a)` 授权、未授权 `product` 熔断或未核验 `harness` `[~] blocked` 或 `PASS`，或 `fix change <change-id>` 完成核对修复后退出
- **THEN** `Next Step` 始终保持五行正文且命令固定携带 `<change-id>`：首轮不可有限验证或二轮/同签名 `design` 阻塞一律优先路由唯一 `Command: triage <change-id> target: change`（既不走预算内 `fix change` 也不输出 `Wait`）；普通预算内可闭合 `product` `FIX REQUIRED` 或已确认 `product` 适用 `(a)` 授权推荐 `fix change <change-id>`；`fix change` 完成推荐切回同一审查会话执行 `review change <change-id>`；未授权 `product`/上限 `[~] blocked` 或未核验 `harness` `[~] blocked` 使用 `Command: Wait`（禁止输出可执行 `fix` 或原样重跑，且附带 `(a)/(b)/(c)` 或恢复编号选项）；`review change PASS` 先按正式记录白名单同步，再直接闭合已满足的 `tasks.md`/`board.md`（不强刷 `100%`）。仅在必需的正式记录目标不安全、无法确定或冲突时，按目标问题列编号选项并 Wait。全部验收完成用 none，仅余外部证据或授权用 Wait。只读环境未能写入 docs/reviews/<change-id>/、tasks.md 或 board.md 且执行者可补写时，与其他可执行本地工作采用同一 finish 路由。已有未闭合的聚焦范围优先，原样保留 finish <change-id> scope: <selector>，Gate 指明缺项。无聚焦或原范围已闭合时，唯一可定位事项使用限定范围的 finish，多项或无法缩小的本地工作用 finish <change-id>。有本地工作且恰有一个就绪未阻塞 WP 时，Alternate 为 do <change-id> <WP-XX>，否则为 none。

#### Scenario: Every Wait card pairs with numbered actionable owner options and explicit unblock instructions

- **WHEN** 任意 EngRelay v2 模式（`do`、`finish`、`triage`、`review`、`review proposal|change`、`fix proposal|change`）因真歧义、`triage` 阶段 1 待方案拍板、未授权 `product` 阻塞、未核验 `harness` 阻塞、缺失外部前置或参数/确认歧义与过期拒写而输出 `Command: Wait`
- **THEN** 回复正文紧邻 `Next Step` 推荐卡前 MUST 给出 `1.`–`3.` 带编号的可操作选项或解除步骤（每项写明操作者应回复的具体授权/拍板内容或应执行的后续命令），`Gate` 字段写明当前唯一阻塞点；严禁只输出空泛的 `Command: Wait` 与 `Alternate: none` 而无后续行动指引

### Requirement: Change-level proposal and implementation review relay

EngRelay v2 SHALL 提供 `review|fix proposal|change [<change-id>]`，固定追加读写 `review-proposal.md` 与 `review-change.md`；与 `board.md`/`wp-XX.md`/`finish.md` 对同一未完成验收双向继承累计计数与 `product|design|harness` 限制。`fix` 准入严格匹配故障类型（普通 `(a)` 禁代 `design` 确认或 `harness` 核验；`triage` 确认修订仅授同一验收单次跨车道修复+复验且不可重放），拒绝均零写入。

#### Scenario: Cross-platform proposal review and reconcile preserves planning boundary

- **WHEN** 独立审查会话执行 `review proposal <change-id>` 发现提案一致性或可闭合边界问题（输出可闭合 `product` `FIX REQUIRED` 并写入 `.ai/relay/<change-id>/review-proposal.md`），随后另一规划会话执行 `fix proposal <change-id>`
- **THEN** `review proposal` 仅写入 `review-proposal.md`（及获准 `CURRENT` 元数据），只读核对相关代码与规范而不改动提案；`fix proposal` 仅修订 `openspec/changes/<change-id>/*` 并在 `review-proposal.md` 末尾追加修订反馈（严禁改产品源码/测试），复审可沿用同一未污染审查会话直接核对新增修订

#### Scenario: Cross-platform implementation review and reconcile uses fixed append-only report

- **WHEN** 独立审查会话执行 `review change <change-id>` 审查整项变更（涵盖完整 diff、OpenSpec 符合性与实测证据）并将发现写入 `.ai/relay/<change-id>/review-change.md`，随后实施会话执行 `fix change <change-id>`
- **THEN** `fix change` 逐条核对发现、仅修复确认成立的问题、运行针对性验证并在 `review-change.md` 末尾追加核对与验证反馈（保留原审查正文不变，不自动提交、归档或发布）；Round 2 通过后 `review change` 在 `review-change.md` 写入 `PASS` ，按约定同步正式记录后直接勾选完全满足的 `tasks.md` 与刷新 `board.md`（如有；不强刷 `100%`，不勾 `⚠️`/范围外项）后停止；仅当处于只读沙箱无法写入时由后续 `finish`/WP 兜底镜像

#### Scenario: Change-level reviewer stays read-only after FIX REQUIRED or in-session (a)

- **WHEN** 处于 `review proposal` 或 `review change` 模式的会话判定 `FIX REQUIRED` 或 `[~] blocked`，随后用户在当前审查会话直接要求顺手修改提案或代码（含回复 `(a)` 有限追加授权）
- **THEN** 该审查会话 SHALL NOT 修改 `docs/reviews/<change-id>/` 下的正式记录、任何 OpenSpec 文件、产品源码、配置或测试文件，仅将结论或保留原累计计数的 `(a)` 授权追加写入对应 `review-*.md` 并停止

#### Scenario: Change-level review enforces two-round cap and refuses unauthorized fix bypass

- **WHEN** `review proposal` 或 `review change` 因首轮不可有限验证、第 2 轮未解决或连续同签名进入 `[~] blocked`（`product|design|harness`），或 `review change` 处理的未完成映射验收在既有 `board.md`/`wp-XX.md` 中已进入 `[~] blocked`
- **THEN** `review change` 继承该同一未完成验收的累计计数、故障类型与恢复限制（不得因新建 `review-change.md` 重新获得自治修复预算，也不将无关验收或提案阶段混并）；`fix proposal`、`fix change`、`do` 与 `finish` 均 MUST 按故障类型校验准入——`product` 阻塞需明确 `(a)`、`harness` 阻塞需核验环境恢复（普通 `(a)` 拒放）、`design` 阻塞需 `triage` 阶段 2 写入的未消费 `## Recovery / Owner disposition` 契约修订确认（普通 `(a)` 拒放）——未满足前严格零写入拒绝；`triage` 阶段 2 确认后仅该同一验收允许跨车道合计执行 1 次受控修复与 1 次独立复验，预算一经消费，跨车道切换或重放同一确认记录 MUST 严格零写入拒绝

#### Scenario: Fix command stops cleanly when review file is missing or already passed

- **WHEN** 锁定目标变更后发现 `.ai/relay/<change-id>/review-proposal.md`（或 `review-change.md`）不存在，或最新已完结轮次状态为 `PASS` 无待修复项，用户执行 `fix proposal`（或 `fix change`）
- **THEN** Agent MUST 严格零写入停止执行（包括不得新建、改写或回退更新 `.ai/relay/CURRENT` 到另一提案），提示先运行对应的 `review` 命令（或进入下一步规划/归档）

#### Scenario: Rejected fix preserves CURRENT pointer bytes and absent state

- **WHEN** `.ai/relay/CURRENT` 指向提案 A，提案 B 的报告已为 `PASS` 或未获适用恢复授权的 `[~] blocked`（含未确认 `design`、未核验 `harness` 或已消费的 `triage` 恢复确认），用户显式执行 `fix change B`；或 `.ai/relay/CURRENT` 不存在且仅有唯一活动变更 B 但其报告不可修复时用户执行简写 `fix change`
- **THEN** 上述失败准入均 MUST 严格保持 `.ai/relay/CURRENT` 的原始字节或不存在状态及所有项目文件完全不变；只有通过目标身份解析与全部准入校验的 `fix` 才允许按约定更新 `.ai/relay/CURRENT`

### Requirement: Whole-change finish closeout and direct no-plan execution

EngRelay v2 SHALL 提供 `finish [<change-id>] [scope: <selector>]`，支持整单/聚焦收口与无看板直出（`finish.md` ≤60 行摘要/≤15 行断点），连续推进本地实施并守 §1 `H` 下限。聚焦强制带 `scope:`，无前缀单标识均作 `<change-id>`；仅改变已 `[x] done` 上游行为时先重开；仅空门禁自关，否则转 `review change`。继承阻塞准入严格匹配故障类型，禁以普通 `(a)` 绕过 `design`/未核验 `harness` 或跨车道重放已消费 `triage` 确认（拒绝均零写入）。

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

- **WHEN** 目标变更在 `board.md`/`wp-XX.md` 或 `review-change.md` 中对剩余未完成映射验收存在未授权 `product` `[~] blocked`、未核验恢复的 `harness` 阻塞（含传入普通 `(a)`）、未经 `triage` 阶段 2 确认修订的 `design` 阻塞（含传入普通 `(a)`），或该映射验收的 `triage` 阶段 2 恢复预算已在 `do`/`fix change`/`finish` 中消费完毕后再次尝试切回 `finish <change-id>` 重放
- **THEN** `finish` MUST 严格零写入拒绝执行（包括保持 `.ai/relay/CURRENT` 原始字节或不存在状态及不改动任何产品或 `finish.md` 文件），列出 1–3 个带编号恢复/分诊/裁决选项并在 `Next Step` 输出 `Command: Wait` 与待决策说明；仅当该映射验收持有未消费的 `triage` 阶段 2 确认修订（或有效 `product` `(a)` / 已核验 `harness` 恢复）时才允许在限定范围内执行该 1 次受控修复并标记消费

#### Scenario: Finish forbids premature checkpoint after discovery and advances local implementation despite unrelated environment gaps

- **WHEN** 某活动变更既存在未获外部/现场环境授权的延迟项，又存在可在当前工作区通过源码、DDL 或隔离测试完成的代码与校验任务，用户执行 `finish <change-id>`（且未要求保存断点、宿主也未返回硬限制信号）
- **THEN** 执行者 MUST 在同一会话内连续推进所有本地可实施代码与隔离/针对性测试（将无法于本机验证的外部环境项留作 `⚠️` 并保持其 `tasks.md` 未勾），严禁在仅做只读调研、或仅完成局部修改后凭主观估算自判上下文耗尽便以 `Checkpoint` 早退回指 `Command: finish <change-id>`

#### Scenario: Finish emits Wait with concrete owner options on true blocking ambiguity instead of looping

- **WHEN** `finish` 在关键实现路径上遇到无法从本地代码、OpenSpec 或测试推导出的业务语义冲突或必需外部前置缺失（且无法继续推进本地编码）
- **THEN** 执行者 MUST 列出 1–3 个带编号的具体待负责人拍板选项或确切缺失前置，并在 `Next Step` 输出 `Command: Wait` 暂停等待裁决，严禁以 `Checkpoint` 输出自指 `Command: finish <change-id>` 制造空转循环

#### Scenario: Finish supports explicit scope focus with fail-closed change-id parsing and partial closure

- **WHEN** 某变更同时包含可本机实施的 第 3 节与第 4 节（可另含无关外部环境项），用户运行强制带 `scope:` 前缀的 `finish A scope: section 3` 并经合法断点暂停及独立 `review change A` `PASS` 镜像闭合第 3 节；对比存在 `CURRENT=A`（含 `WP-04`）且同时存在活动变更 `WP-04` 时执行 `finish WP-04` vs `finish scope: WP-04`，以及执行未知裸标识 `finish WP-99` / `finish unknown-change-id`
- **THEN** （1）`finish A scope: section 3` 发生的合法断点推荐卡与只读沙箱待兜底镜像推荐卡 MUST 均携带 `Command: finish A scope: section 3`，跨会话复制任一卡片都仅执行或兜底闭合第 3 节；通常情况下独立 `review change A` 输出第 3 节 `PASS` 时即直接闭合第 3 节 `tasks.md`/`board.md`（绝不触碰范围外第 4 节、绝不强刷 `board.md` 为 `100%` 或误勾范围外/`⚠️` 条目，同时保留 `CURRENT=A` 及对第 3 节的阻塞继承与 Reopen-on-Edit）并单独推荐剩余本地第 4 节（`finish A`）或 `Wait`/`none`；（2）禁止裸 `WP-` 聚焦简写，所有不带 `scope:` 的单标识一律按 `<change-id>` 解析——活动变更 `WP-04` 存在时 `finish WP-04` 锁定变更 `WP-04`（仅 `finish scope: WP-04` 聚焦 `A` 的 `WP-04`），而未知裸标识 `finish WP-99` 或 `finish unknown-change-id` MUST 严格 Fail-Closed 零写入拒绝停机并列出可选变更或纠正操作，输出 `Command: Wait`

### Requirement: Portable host stop-hook guardrail for explicit execution turns

v2 规范包 SHALL 提供无外部虚拟环境依赖的 `docs/engrelay/scripts/stop-hook.ps1`，适配 Codex CLI、Agy 与 Grok CLI 的 `Stop` Hook。仅对显式 EngRelay `do`/`finish` 回合（含 `$engrelay`、`/engrelay` 与后置说明）在缺交接卡或同目标/同范围自指回环且无本轮目标匹配 `Checkpoint` 时最多拦截一次；`Trigger:` MUST 采用封闭白名单（`user_pause` 或非空非占位 `host_hard_limit: <signal>`），拒绝自由文本与空信号；断点鲜度按严格优先级判定（已核验身份/断点写入优先于无关编辑或 `mtime`）。跨范围交接、合法出口（含 `Command: triage`）、`triage` 回合、二次守卫、不可核验轮次及异常输入 MUST fail-open。

#### Scenario: Codex CLI explicit do turn without handoff or with self-referential loop blocks once

- **WHEN** Codex CLI 的 `Stop` Hook 输入 `stop_hook_active=false`，当轮用户消息包含显式 `$engrelay do <change-id> WP-01` 或 `/engrelay do WP-01`（可带后置说明），且助手回复缺失 `Command:` 或回指同一 `WP-01` 的 `do` 命令（且对应 `wp-01.md` 无绑定本轮并含暂停/硬限制信号的合法 `Checkpoint`）
- **THEN** 脚本退出码为 `0` 并向 stdout 输出 `{"decision":"block","reason":"..."}` 提示继续完成本地实施与交接；若同一回合再次触发且 `stop_hook_active=true`，脚本 MUST 直接放行

#### Scenario: Agy Stop hook uses strict camelCase continue contract and NO_TOOL_CALL filter

- **WHEN** Agy 的 `Stop` Hook 传入 `continuationActive=false`、`terminationReason="NO_TOOL_CALL"` 及包含 `USER_INPUT` 与 `PLANNER_RESPONSE` 的 `transcriptPath`，且检测到显式 EngRelay `do` / `finish` 回合提前结束
- **THEN** 脚本仅在 `terminationReason == "NO_TOOL_CALL"` 时向 stdout 输出符合 protojson 严格字段要求的 `{"decision":"continue","reason":"..."}`；当 `continuationActive=true` 或 `terminationReason` 为 `USER_CANCELED`、`ERROR`、`MAX_INVOCATIONS` 等其他值时输出 `{}` 并放行

#### Scenario: Grok CLI Stop hook supports snake_case and camelCase active guards

- **WHEN** Grok CLI 的 `Stop` Hook 传入 `stop_hook_active` 或 `stopHookActive`（以及 `last_assistant_message`、`transcript_path` 或 `GROK_*` 上下文）并触发显式 `do` / `finish` 早退判定
- **THEN** 首次触发输出 `{"decision":"block","reason":"..."}`，已激活二次守卫时直接放行

#### Scenario: Stale checkpoint from earlier pause blocks a new loop while fresh pause and unverifiable freshness pass

- **WHEN** 目标 `wp-XX.md` 或 `finish.md` 中存在合法 `Checkpoint`，对比四种情形：（a）纯旧轮陈旧断点——后续续跑回合未写入新断点且文件修改时间早于本轮起始时间（或最新断点 `turn_id`/时间戳属更早轮次），助手却再次输出同目标/同范围自指 `Command:`；（b）混合证据陈旧断点——后续回合 `T2` 仅编辑了目标文件的标题或无关段落（因此更新了文件 `mtime` 并产生 `T2` 文件写入事件），但末尾最新 `Checkpoint` 仍携带 `T1` 的 `turn_id` 或早于 `T2` 起始的时间戳（或本轮可检查写入仅含非 `Checkpoint` 改动），助手却输出自指 `Command:`；（c）本轮 `T2` 因用户显式暂停或宿主硬限制（即使尚未产生首笔产品改动）向匹配目标写入绑定 `T2` 的新鲜 `Checkpoint`；（d）目标文件虽含 `Checkpoint` 但缺少可用断点身份、可检查写入内容与轮次时间戳导致无法核验其所属轮次
- **THEN** 脚本按严格优先级判定（已核验断点身份 > 本轮可检查 `Checkpoint` 内容写入 > 文件 `mtime` 兜底 > 不可核验 fail-open）：情形（a）与混合证据情形（b）均由更高优先级判定为旧轮陈旧断点，无关文件写入与 `mtime` 不得覆盖该结论，MUST 执行最多一次拦截；情形（c）放行；情形（d）严格 fail-open 放行

#### Scenario: Scoped finish handoff to unscoped finish passes while same-scope finish loop blocks once

- **WHEN** 显式回合执行 `finish A scope: section 3` 并在第 3 节闭合后输出 `Command: finish A`（或 `Command: finish A scope: section 4`）以交接剩余本地工作；对比无本轮新鲜 `Checkpoint` 时 `finish A scope: section 3` 输出 `Command: finish A scope: section 3` 或无聚焦 `finish A` 输出 `Command: finish A`
- **THEN** 脚本比较规范化解析后的 `(mode, change-id, scope)`：跨范围交接（`finish A scope: section 3` → `Command: finish A` 或不同 `<selector>`）MUST 直接放行；同变更且同范围的自指回环 MUST 最多拦截一次

#### Scenario: Structured Trigger prefix allowlist replaces free-text semantics

- **WHEN** 本轮 `do` 或 `finish` 目标 `wp-XX.md` / `finish.md` 的最新 `Checkpoint` 携带匹配本轮的 `turn_id`，对比以下输入：（a）结构化合法前缀 `Trigger: user_pause`、`Trigger: user_pause: explicit pause before first edit`、`Trigger: user_pause | 用户要求暂停，未收到任何宿主硬限制信号`、`Trigger: host_hard_limit: HTTP 429 quota exceeded` 或 `Trigger: host_hard_limit | 触发 429 限流`；（b）无前缀自由散文、带修饰语否定句、主观额度估计（如 `ordinary research`、`explicit user pause`、`未收到任何宿主硬限制信号`、`未收到任何用户暂停指令`、`我估计额度耗尽，未收到任何硬限制信号`）、缺失 `Trigger:` 行、错误前缀或空/占位 `host_hard_limit` 信号
- **THEN** 情形（a）作为合法触发放行；情形（b）一律视为无合法断点，对同目标/同范围自指回环执行最多一次拦截

#### Scenario: Stop hook allows Command: triage handoff and ignores triage turns

- **WHEN** 显式 `do` 或 `finish` 回合输出合法交接 `Command: triage <change-id> target: change`（或 `Command: triage <change-id>`），或用户直接运行 `$engrelay triage <change-id> target: change` / `/engrelay triage <change-id>`
- **THEN** `stop-hook.ps1` 均直接放行（Codex/Grok 静默退出 `0`，Agy 输出 `{}`），绝不误拦 Orchestrator 分诊交接或 `triage` 回合

#### Scenario: Legitimate exits, valid checkpoints, non-EngRelay turns, and malformed input fail open

- **WHEN** 回复包含 `Command: Wait`、`Command: review ...`、`Command: triage ...`、`Command: none`、`BLOCKED`、`NEEDS_CONTEXT`、绑定本轮且匹配目标并携带结构化 `Trigger:` 前缀（`user_pause` 或非空非占位 `host_hard_limit: <signal>`）的合法 `Checkpoint`（含首笔产品改动前），或回合不是显式 EngRelay `do`/`finish`，或输入 JSON/transcript 缺失损坏或无法核验断点轮次
- **THEN** 脚本不输出拦截指令（Codex/Grok 静默退出 `0`，Agy 输出 `{}`），绝不形成死循环或阻塞普通会话

## ADDED Requirements

### Requirement: Orchestrator triage mode for blocked and non-convergent reviews

EngRelay v2 SHALL 提供 `triage [<change-id>] [target: proposal|change|<WP-XX>]` 异常接管模式：`target:` 前缀强制（裸单标识仅作 `<change-id>`），多归口、歧义或过期确认均零写入并 `Wait`。阶段 1 只读分析并在唯一归口追加含 `Target` 与 `Triage-ID` 的 `## Triage`（方案 A/B + `Wait`）；阶段 2 仅在确认唯一匹配目标与最新未替换 `Triage-ID` 后保留历史修订 OpenSpec 及已有 `board.md`（不强建看板、不改产品码），仅对该验收授单次跨车道修复+复验。

#### Scenario: Triage Phase 1 diagnoses root cause and presents Target-and-ID-bound Option A and Option B without editing specs or code

- **WHEN** 某 WP、提案或变更因 `failure_class: design` 或连续两轮不收敛进入 `[~] blocked`，操作者调用 `triage <change-id> target: <WP-XX|proposal|change>`（或仅存在唯一未决归口时调用 `triage <change-id>`）且尚未给出方案确认
- **THEN** Orchestrator 遵循 Target lock 读取 OpenSpec、审查报告、运行态与相关源码，仅在唯一归口记录追加 `## Triage`（显式记录 `Target`、递增 `Triage-ID`、依赖轮次/输入基线、根因、主推荐方案 A 的精确改动清单与备选方案 B），不修改 OpenSpec、`board.md` 或任何产品/测试代码，并在 `Next Step` 前列出 1–3 个包含明确目标与 `Triage-ID` 的可复制编号确认选项且输出 `Command: Wait`

#### Scenario: Triage Phase 2 applies owner-confirmed contract revision while preserving history and without creating board.md for direct finish

- **WHEN** 负责人在同会话或续跑 `triage` 会话中确认方案 A，且该确认唯一匹配归口目标并匹配磁盘最新未消费、未替换的 `Triage-ID`（且底层输入未漂移），变更无 `board.md`（直出 `finish` 流程）或有 `board.md`（WP 流程）
- **THEN** Orchestrator 在唯一归口记录追加 `## Recovery / Owner disposition`（登记该 `Triage-ID`、映射验收与单次预算标记，完整保留既有累计计数与失败签名）、同步修订 `openspec/changes/<change-id>/*`（仅在已存在 `board.md` 时同步调整且维持 `100%` 权重，无看板时不新建 `board.md`），不修改产品源码或测试，仅对该同一映射验收授予跨全部执行与审查车道合并 1 次受控修复 + 1 次独立复验预算（提案级已修订 OpenSpec，直接路由 `review proposal <change-id>`），并输出指向对应车道的五行推荐卡

#### Scenario: Triage disambiguates dual reports, multiple blocked WPs, WP-shaped change-id vs CURRENT, and replaced proposals fail-closed

- **WHEN** 分别出现以下四种情形：（a）同一变更下 `review-proposal.md` 与 `review-change.md` 同时存在未决阻塞或未消费 `## Triage`，操作者调用省略 `target:` 的 `triage <change-id>` 或续跑确认“方案 A”；（b）同一变更下 `wp-01.md` 与 `wp-02.md` 同时阻塞，操作者省略 `target:` 调用 `triage <change-id>`；（c）`.ai/relay/CURRENT` 指向变更 `A`（其含阻塞 `WP-01`），同时存在活动变更 `WP-01`（或无活动变更 `WP-99`），操作者分别执行 `triage WP-01`、`triage target: WP-01`、`triage WP-99` 或无 `target:` 双裸参 `triage A WP-01`；（d）阶段 1 曾产出 `Triage-ID: change-T1`（方案 A）并随后被新的阶段 1 `Triage-ID: change-T2` 替换，操作者续跑时引用旧 `change-T1` 或在跨会话续跑中省略 `Triage-ID` 仅写“确认 A”
- **THEN** （1）情形（a）与（b）因归口不唯一 MUST 严格零写入拒绝（含 `CURRENT` 不变），列出精确带 `target:` 的 1–3 个编号消歧命令并输出 `Command: Wait`；（2）情形（c）遵循强制 `target:` 词法规则——`triage WP-01` 仅锁定活动变更 `WP-01`（绝不回退 `CURRENT=A`），`triage target: WP-01` 才解析 `A` 的 `WP-01`，未知裸标识 `triage WP-99` 与无 `target:` 双裸参 `triage A WP-01` 均严格零写入拒绝（含 `CURRENT` 不变）并输出消歧指引与 `Command: Wait`；（3）情形（d）中引用已替换 `change-T1` 或跨会话省略最新 `Triage-ID` 的确认均 MUST 严格零写入拒绝（含 `CURRENT` 不变），指明当前最新 `Triage-ID: change-T2` 并列出重新确认选项与 `Command: Wait`；仅唯一匹配目标且精确匹配最新未替换 `Triage-ID` 的确认方可获授权落盘

#### Scenario: Triage refuses zero-write when no open blocker or stall exists

- **WHEN** 目标变更及指定归口不存在未决 `[~] blocked`、设计类阻塞或连续不收敛审查发现，操作者误调用 `triage <change-id>`（或 `triage <change-id> target: <target>`）
- **THEN** Orchestrator 严格零写入（含 `CURRENT`），说明当前无需异常分诊并按实际状态路由正常命令或 `Command: Wait`

#### Scenario: Triage preserves independent review separation

- **WHEN** Orchestrator 通过 `triage` 完成 OpenSpec 契约修订并交回执行车道完成代码修复
- **THEN** `triage` 会话与执行车道均不得自任独立审查或自勾受门禁约束的 `tasks.md`，修订后的契约与修复实现 MUST 经过独立审查会话验证通过后方可闭合

### Requirement: Proposal finite-verifiability check

在 `review proposal [<change-id>]` 模式下，独立审查者 SHALL 核查提案中的自动化校验或机器验收规则是否具备有限、可客观验证的契约边界；对依赖无边界自由文本语义理解或启发式黑名单的机器规则，SHALL 在首轮即定性 `failure_class: design`（`[~] blocked`）并路由唯一 `Command: triage <change-id> target: proposal`，建议改为封闭结构化字段/枚举或显式退回人工审查。

#### Scenario: Proposal review flags unbounded natural-language regex rule before implementation

- **WHEN** 某提案要求自动化脚本通过正则表达式判断自由中英文自然语言文本的正负语义或主观意图
- **THEN** `review proposal` 在首轮即 MUST 指出该规则不可有限验证且存在实施期打地鼠风险，标为 `[~] blocked`（`failure_class: design`）并输出唯一 `Command: triage <change-id> target: proposal`（不走预算内 `fix proposal`，亦不输出 `Wait`），建议改为封闭结构化枚举/前缀或明确移交人工/独立审查把关
