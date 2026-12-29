# engrelay-v2-relay Specification

## Purpose

定义 EngRelay v2 极简跨平台协作协议：基于 OpenSpec 切分独立可闭环工作包（WP），提供独立风险分级与难度体量评估、平台原生连续执行、无仪式断点接力、两轮硬上限独立审查验证以及按变更隔离的运行态规范。

## Requirements

### Requirement: Lean principle-driven protocol and activation boundary

EngRelay v2 SHALL 提供分层精简协议：常驻 `docs/engrelay/RULES.md` 与 `docs/engrelay/skills/engrelay/SKILL.md` 合计 MUST NOT 超过 `14,336` 字节，且排除围栏代码块、表格行与独立 URL/引用行后单行正文 MUST NOT 超过 `300` 字符；低频细则 SHALL 按需置于 `docs/engrelay/references/` 并被常驻核心索引。拆分 SHALL 完整保留 `v2.6.0` 既有契约与 `AGENTS.md` 条件激活边界（默认 `optional`，OpenSpec 为唯一权威，不依赖 `full` 手册），全部原创遵循 MIT 许可。

#### Scenario: Combined core protocol stays within 150-line budget

- **WHEN** 检查规范包中的 `docs/engrelay/RULES.md` 与 `docs/engrelay/skills/engrelay/SKILL.md`（原 `<= 150` 行单门禁已被字节与单行长度双门禁取代）
- **THEN** 二者 UTF-8 字节总和不超过 `14,336` 字节，排除代码块/表格/独立 URL 行后单行长度不超过 `300` 字符，且不引用 `full` 手册作为前置必读

#### Scenario: Core protocol indexes on-demand references without losing v2.6.0 contracts

- **WHEN** 对常驻核心与 `docs/engrelay/references/*.md` 合集进行契约核对
- **THEN** `RULES.md` 与 `SKILL.md` 显式指向全部三份 `references/*.md`，且合集完整保留交审前预检与 `never pre-fill PASS`、审查后路由优先级与禁缩小聚焦、`do` 四态退出、`review proposal PASS` 路由、禁并行清单、复合任务勾选边界、正式记录白名单与链接逃逸防护及不可证明输入重开等既有契约

#### Scenario: Optional mode prevents unrequested activation

- **WHEN** 项目 `WorkflowMode` 为 `optional`，用户未在当前任务中显式选择 `EngRelay`
- **THEN** 即使存在 `.ai/relay/` 目录或已安装 `engrelay` Skill，Agent 也不得自动启用 v2 流程或写入运行态文件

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

### Requirement: Risk classification and independent review or verification

风险等级（`S|M|H`）与负责人或项目显式审查要求共同决定独立审查与验证门禁，SHALL NOT 由 `C1–C5` 难度单独触发。仅当适用独立审查/验证要求为空（保持 `S` 且无显式审查要求）时可自测关闭；`M` MUST 经独立代码审查及对 `BLOCKER` 修复的独立确认；`H` MUST 经独立代码审查及独立修复后验证（并入独立 `review` 模式）。独立性 MUST 满足（实施/修复者不可自任）；优先选用不同模型家族，异构不可用时允许同家族真正独立会话承接，仅更换模型家族不自动证明独立性。

#### Scenario: Low-difficulty change touching a high-risk boundary

- **WHEN** 某项标为 `C1` 且体量 `XS` 的小改动涉及权限校验、资金或共享契约边界
- **THEN** 其风险等级仍判定为 `H`，不得仅凭自测直接关闭，必须完成独立审查及必要的修复后独立验证

#### Scenario: Risk S with C4 difficulty vs Risk M with C1 difficulty

- **WHEN** `plan` 与 `do` 分别评估“风险 `S` + 难度 `C4`（无显式审查要求）”与“风险 `M` + 难度 `C1`”两个 WP
- **THEN** 前者在 `plan` 与 `do` 均判定为无需独立审查、自测通过即可关闭；后者均判定为必须经过独立代码审查后方可关闭

#### Scenario: High-risk blocker repair requires independent verification

- **WHEN** 风险为 `H` 的 WP 在实现或修复 `BLOCKER` 后仅完成实现者自测
- **THEN** 该 WP 不得标记为完成，必须由独立于实施与修复者的会话在 `review` 模式下完成独立验证

### Requirement: Two-axis difficulty and workload estimation

`plan` 模式 SHALL 在风险分级之外，为每个 WP 评定难度（`C1`–`C5`）、形态、体量（`XS|S|M|L`）、节奏（`可断点|建议连续`）与工作量占比（`Weight` / `占比`，整数百分比且总和恒为 `100%`，建议按 `5%` 步长粗估，仅累加 `[x] done` WP）。`L` 为单仓内聚可独立审查里程碑上限（`可断点` 可跨多额度窗口续跑）；跨仓、多阶段或超该上限 `> L` 范围 MUST 拆分，严禁改标为 `L` 规避；评估与占比均 SHALL NOT 触发审查门禁。

#### Scenario: Oversized scope triggers mandatory split

- **WHEN** 某候选 WP 跨越多仓库或独立运行边界、包含多个可独立交付与审查的阶段、混合可干净隔离的低风险 `S` 子集，或形成超出单一内聚里程碑且无法有界审查的巨型范围（`> L` / `XL`）
- **THEN** Orchestrator MUST 按真实边界拆分为多个 `<= L` 的独立或串联 WP，严禁通过改标为 `L` 规避拆分；反之单仓内同一高耦合内聚里程碑虽需跨越多个平台额度窗口，只要可在 `L` 内有界审查即保持为单一 `L / 可断点` WP 并靠断点续跑而非横切为串行碎包

#### Scenario: Estimation enables platform and reset-window selection

- **WHEN** 用户在执行前查看 `.ai/relay/<change-id>/board.md`
- **THEN** 每个 WP 均明确展示 `S/M/H` 风险、`C1`–`C5` 难度、`XS`–`L` 体量及 `可断点|建议连续` 标记，使用户可据此匹配订阅平台与等待重置时机，且 `S/C4` 无显式审查要求时不额外要求独立审查

#### Scenario: Workload weights sum to 100 percent and count only done WPs

- **WHEN** `plan` 生成 `board.md` 且随后某 WP 在 `do`、`review` 或 §7.3 镜像 `PASS` 下完成关闭
- **THEN** 所有 WP 的整数占比之和恒等于 `100%`（建议按 `5%` 步长粗估），且关闭时同步重算顶部 `进度估算`——仅累加 `[x] done` 的 WP 占比，不计入 `[~] in_progress`、`[~] blocked` 或待收口条目，占比也不影响任何 `S/M/H` 审查门禁

#### Scenario: Re-planning rebalances weights to 100 percent without changing review gates

- **WHEN** 实施过程中因范围调整对未完成 WP 进行拆分或合并重规划
- **THEN** 更新后的 WP 列表重新配平至合计 `100%`，同时保留既有累计审查历史与失败签名，且重分配后的占比不引入或免除独立审查门禁

### Requirement: Platform-native continuous execution and lightweight checkpointing

在 `do` 模式下，当前平台 SHALL 连续完成编码、针对性测试与自简 diff（含同会话续轮，且末尾仍须输出 5 行 `Next Step` 卡），退出向 `.ai/relay/<change-id>/wp-XX.md` 写 ≤60 行摘要并报状态。`do`/`finish` SHALL 先完成全部本机代码、构建与隔离测试，最后再运行依赖活服务或人工重启的冒烟检查（如 IIS Express）；中途活服务不可达时记 `⚠️` 并继续编码。空门禁且测试过可直关；风险升高 MUST 刷新门禁，禁 `DONE_WITH_CONCERNS`（或未完成摘要）用于半成品早退/自关。同仓过期测试夹具就地同步，真上游生产缺陷拒改并按状态分流（禁自指，已 `[x] done` 转 `finish`）。现代宿主自动压缩，禁主观自判额度耗尽；`Checkpoint`（≤15 行）仅限 `Trigger: user_pause` 或 `Trigger: host_hard_limit: <signal>`（首笔改动前亦豁免），无此触发禁零改动写断点或口头汇报并自指 `do`/`finish`。未恢复的写工具、补丁、只读/沙箱或执行策略阻塞 MUST 原样报工具与错误并报 `Command: Wait`（附 1–3 项编号选项）。

#### Scenario: Quota exhaustion triggers lightweight checkpoint without review

- **WHEN** 执行者在 WP 尚未完成时（含尚未产生首笔产品改动之前的调研阶段）收到用户显式暂停/保存断点指令，或宿主返回真实的不可继续硬限制/终止信号
- **THEN** 仅向 `wp-XX.md` 追加不超过 15 行断点（含结构化 `Trigger: user_pause[: <note>]` 或 `Trigger: host_hard_limit: <signal>`、已完成、未完成、踩坑、下一步），不启动审查轮次，另一平台可直接从断点继续执行 `do`

#### Scenario: Genuine pause or host hard stop before first edit is exempt from zero-edit prohibition

- **WHEN** 执行者在 `do` 或 `finish` 中尚无任何产品改动，对比以下两种情形：（a）用户显式要求暂停保存断点或宿主返回可核验硬限制/终止信号；（b）普通调研阶段无用户暂停亦无宿主硬限制信号且本地仍可继续实施
- **THEN** 情形（a）显式豁免零改动禁令，允许写入记录该触发依据或宿主信号的 ≤15 行 `Checkpoint` 并停在未触发审查态；情形（b）严禁写入 `Checkpoint` 或仅口头汇报未实施并自指 `Command: do/finish`，MUST 继续在当前会话完成本地实施与验证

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

#### Scenario: Local-first batching before live-server checks and no partial DONE_WITH_CONCERNS

- **WHEN** 执行者在 `do` 或 `finish`（含同会话续轮）中仍存在可在本机完成的代码、构建或隔离测试，且最终验收涉及依赖活服务或人工重启的运行时冒烟检查（如 IIS Express）
- **THEN** 执行者 MUST 先完成全部本机代码、构建与隔离测试，最后再执行活服务冒烟（编码中途若服务不可达或重启，记 `⚠️` 并继续编码而非停摆）；严禁以 `DONE_WITH_CONCERNS` 或“未完成现状摘要”在半成品阶段结束回合，同会话续轮仍须继续推进剩余本地工作并在结束时输出 5 行 `Next Step` 卡

#### Scenario: Same-repo test fixture adaptation for downstream contract change stays in current WP

- **WHEN** 下游 `do <change-id> <WP-XX>` 按 OpenSpec 合法变更公共契约（例如将公共字段从旧版双值切换为新版单值），导致同仓已 `[x] done` 上游 WP 所属测试文件中的既定测试夹具断言过期，且该问题不涉及修改任何上游生产代码或既定业务行为
- **THEN** 执行者 MUST 在当前 `WP-XX` 中直接同步更新该过期测试夹具并保留上游其余改动、运行全量测试通过、在 `wp-XX.md` 的 diff 范围与验证证据中明确记录该夹具适配，并按门禁输出 `review <change-id> <WP-XX>`（或空门禁直关）；不得以此为由重开已 `[x] done` 上游 WP，也不得输出自相矛盾的 `Command: Wait`

#### Scenario: Upstream WP defect in do refuses cross-WP edit without self-referential command

- **WHEN** 下游 `do <change-id> <WP-XX>` 在联调中定位到源自上游 `WP-YY` 的生产代码/业务行为缺陷（或需跨仓修改上游），且按范围边界拒绝越界修改上游代码
- **THEN** 执行者记录已取得证据与定位结论后停在未完成态，`Next Step` 严禁输出自指的 `Command: do <change-id> <WP-XX>`，而 MUST 按 `WP-YY` 当前状态路由：若 `WP-YY` 未关闭且在预算内 → `Command: do <change-id> <WP-YY>`（`Alternate: finish <change-id>`）；若 `WP-YY` 已 `[x] done` → `Command: finish <change-id>`（转整单收口按 §3b.3 仅重开受影响验收就地修复）；仅当 `WP-YY` 处于未授权或未核验 `[~] blocked` 时输出 `Command: Wait` 并附 1–3 个带编号可操作选项

#### Scenario: Do forbids premature checkpoint after read-only discovery and uses Wait for real blockers

- **WHEN** 执行者在 `do <change-id> <WP-XX>` 中已完成代码/架构调查且本地源码、契约或隔离测试仍可推导实现，对比真正遇到无法从本地推导的关键业务歧义或关键外部前置缺失（且用户未要求保存断点、宿主也未返回硬限制信号）
- **THEN** 前者 MUST 留在当前会话继续完成编码与针对性测试，严禁以零产品改动写入 `Checkpoint` 并自指输出 `Command: finish` 或 `Command: do <change-id> <WP-XX>`；后者遇真歧义或硬阻塞时 MUST 在回复中列明 1–3 个带编号的待拍板选项或确切缺失前置并在 `Next Step` 输出 `Command: Wait`，不得回吐可执行的 `do` 命令

#### Scenario: Zero-edit verbal status summary with self-referential command is forbidden

- **WHEN** 执行者在 `do <change-id> <WP-XX>` 或 `finish <change-id>` 中未修改任何产品或测试文件、未写入合法 `Checkpoint`，既未收到用户显式暂停指令、宿主也未返回可核验硬限制信号且本地仍可继续实施，却仅口头汇报“尚未实施/未做改动”并输出自指 `Command: do <change-id> <WP-XX>` 或 `Command: finish <change-id>`
- **THEN** 该退出违反连续实施规则；执行者 MUST 在当前会话继续落实本地代码与测试，不得把纯现状复述或自指五线卡当作合法回合终点

#### Scenario: Write tool or execution policy failure surfaces verbatim error with Wait

- **WHEN** 执行者在 `do` 或 `finish` 中因宿主只读/Plan 模式、沙箱拒绝、补丁脚本失败或脚本执行策略限制导致文件编辑或校验命令出现当前会话无法恢复的阻塞失败（有别于已通过合法回退或重试恢复、不阻断后续实施的临时工具报错）
- **THEN** 执行者 MUST 在回复中如实列出失败的工具/命令名称与原始错误摘要，并在 `Next Step` 前给出 1–3 个带编号解阻选项（例如切换到可写会话、修正本机脚本执行策略或补齐权限）且输出 `Command: Wait`，严禁掩盖阻塞并输出自指 `Command: do` 或 `Command: finish`；若临时工具报错已恢复且本地工作仍可继续，则 MUST 继续完成本地实施与验证而非误报 `Wait`

### Requirement: Portable host stop-hook guardrail for explicit execution turns

v2 规范包 SHALL 提供零外部虚拟环境依赖的 `docs/engrelay/scripts/stop-hook.ps1`（适配 Codex、Agy、Grok 的 `Stop` Hook），并支持 `-Explain` 输出结构化诊断 JSON（含 `turnStatus`、`userSource`、`injectedSkipped` 与 `sameScopeLoop`）。脚本 SHALL 与 `relay-ctl.ps1` 共享 `common.ps1` 卡片解析器与轮次定界提取器：在当前轮边界内跳过宿主注入信封（如 `<skill>`、`<environment_context>`），令同轮 transcript 真实用户事件覆盖过期内联 `user_prompt`；`Command: Wait` 须前置 1–3 条编号选项方可放行；仅当 `board.md` 证明 `<WP-XX>` 为唯一剩余未完成（`todo`/`in_progress`）WP 且卡片末尾 `Gate:` 行未声明封闭结构化 `Gate: Reopen-on-Edit: <WP-YY>`（`<WP-YY>` 已 `[x] done` 且异于 `<WP-XX>`）时，才将 `do <id> <WP-XX> <-> finish <id>` 改名回指判为自指回环（自由文本提及或否定句不豁免）。跨范围交接、合法出口、`triage`、二次守卫、`only_injected_user_events`、`turn_mismatch`、`<turn_aborted>`、不可核验轮次、`common.ps1` 缺失及异常输入 MUST fail-open。

#### Scenario: Explain flag prints structured diagnostic decision without mutating state

- **WHEN** 开发者将捕获的 Hook stdin JSON 喂给 `stop-hook.ps1 -HostFormat <codex|agy|grok> -ProjectRoot <root> -Explain`
- **THEN** 脚本退出码为 `0`，不写入任何文件，并向 stdout 输出包含 `host`、`decision`、`stage`、`reason`、`projectRoot`、`parsedCommand`、`replyAllowsExit` 与 `checkpointFresh` 的 JSON 诊断结果

#### Scenario: Missing common.ps1 still fails open cleanly

- **WHEN** `docs/engrelay/scripts/common.ps1` 缺失或损坏后触发 `stop-hook.ps1`
- **THEN** 脚本仍以退出码 `0` 严格 fail-open（Codex/Grok 不输出阻断 JSON，Agy 输出 `{}`；`-Explain` 输出 `stage: "common_load_failed"` 与 `decision: "allow"`）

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

- **WHEN** 目标 `wp-XX.md` 或 `finish.md` 中存在合法 `Checkpoint`，对比旧轮陈旧断点、混合证据陈旧断点、本轮新鲜暂停与不可核验轮次四种情形
- **THEN** 脚本按严格优先级判定（已核验断点身份 > 本轮可检查 `Checkpoint` 内容写入 > 文件 `mtime` 兜底 > 不可核验 fail-open）：陈旧情形最多拦截一次；本轮新鲜合法触发放行；不可核验 fail-open 放行

#### Scenario: Scoped finish handoff to unscoped finish passes while same-scope finish loop blocks once

- **WHEN** 显式回合执行 `finish A scope: section 3` 并输出 `Command: finish A`（或不同 `<selector>`）；对比无本轮新鲜 `Checkpoint` 时同变更同范围自指回环
- **THEN** 跨范围交接直接放行；同变更且同范围自指回环最多拦截一次

#### Scenario: Structured Trigger prefix allowlist replaces free-text semantics

- **WHEN** 最新 `Checkpoint` 携带匹配本轮的 `turn_id` 并分别包含合法结构化前缀或自由散文/否定句/空信号
- **THEN** 结构化合法前缀（`user_pause` 或非空非占位 `host_hard_limit: <signal>`，支持 `:` 或 `|`）放行；其余一律拦截

#### Scenario: Stop hook allows Command: triage handoff and ignores triage turns

- **WHEN** 显式 `do` 或 `finish` 回合输出 `Command: triage ...`，或用户直接运行 `triage` 回合
- **THEN** `stop-hook.ps1` 直接放行

#### Scenario: Legitimate exits, valid checkpoints, non-EngRelay turns, and malformed input fail open

- **WHEN** 回复含合法非回环出口、`BLOCKED`/`NEEDS_CONTEXT`、新鲜合法 `Checkpoint`，或回合为非 EngRelay/损坏输入
- **THEN** 脚本不输出拦截指令（Codex/Grok 退出 `0` 无阻断，Agy 输出 `{}`）

### Requirement: Read-only environment and hook diagnostics in doctor

`docs/engrelay/scripts/doctor.ps1` SHALL 保持严格零写入，校验清单中全部已托管 `Stop` Hook 文件及 JSON 合并条目完整性，分层报告 `managed` / `discovered_custom` / `observed_loading=unknown` 及非受管 Skill 副本（`hash=match|drifted`）且不执行、不回显自定义命令，并在检测到 Windows PowerShell `ExecutionPolicy` 受限或 `SkillTarget=none` 时输出中性非阻塞提示。诊断输出 SHALL 明确静态文件校验不等于宿主信任授权或实际会话加载。

#### Scenario: Doctor reports managed, discovered custom hooks, and unmanaged skills without echoing commands

- **WHEN** 在存在未托管自定义 Stop Hook（如 `.codex/hooks.json`）或非受管 `engrelay` Skill 副本的 v2 项目上运行 `doctor.ps1`
- **THEN** 脚本保持零写入，输出 `Stop hooks layers: managed=<N>; discovered_custom=<M>; official_script_deployed=<true|false>; observed_loading=unknown.` 及对应安全相对路径与计数，绝不执行自定义命令或回显原始命令行/密钥；非受管 Skill 副本标注 `hash=match` 或 `hash=drifted`

#### Scenario: Doctor verifies managed hook integrity without modifying files

- **WHEN** 在已启用任意 `-StopHookTarget` 组合的 v2 项目上运行 `doctor.ps1`
- **THEN** 脚本核验已托管 Hook 文件及 JSON 合并条目存在且未被篡改、不写入任何文件，并报告各目标状态；若某托管 Hook 缺失、被篡改或 JSON 损坏则返回非零退出码并指出具体路径

#### Scenario: Doctor emits non-blocking execution policy and discovery notices

- **WHEN** `doctor.ps1` 在 Windows 环境检测到当前进程/作用域 `ExecutionPolicy` 为 `Restricted` 或 `AllSigned`，或项目 `SkillTarget=none`
- **THEN** 脚本仍以正常状态完成已有完整性校验，并输出中性非阻塞提示（注明可能影响本地脚本工具及宿主信任需实机确认），不自动修改执行策略或宿主配置

### Requirement: Read-only exit readiness check and v2 install preview

`docs/engrelay/scripts/relay-ctl.ps1` SHALL 提供只读 `-Action check-exit`，按优先级（用户暂停/硬限 → 本地阻塞 → 未完、缺摘要或陈旧探针映射验收 → 用户要求重启等待 → 按最高风险及显式审查门禁审查或直关（仅空、`none`、`-`、`无`、精确 `无（自测关闭）` 视为空门禁） → 零候选任务、缺少 `tasks.md` 证据且无通过探针的映射任务或缺证据返回 `unknown`）输出建议动作、`remainingTaskIds`、`firstGap` 及共享卡片校验结果（拒绝含重解析点的 `-ProbeResultsPath`，不写文件、不勾选任务、不启动审查）。`scripts/manage.ps1` SHALL 支持 v2 `Install`/`Upgrade` 的只读 `-Preview`，报告拟写入数与已发现的自定义 Stop Hook 且不修改任何文件。

#### Scenario: check-exit prioritizes local gaps and stale probes before restart wait or review

- **WHEN** 在包含未完映射验收或 `inputDigest != expectedInputDigest` 陈旧探针的 WP 上运行 `relay-ctl.ps1 -Action check-exit`
- **THEN** 输出 `decision="continue_local"`、`remainingTaskIds` 与 `firstGap`；传入 `-UserPaused` 时优先返回 `allow_checkpoint`；全部本地验收通过且传入 `-UserRequestedRestartWait` 时返回 `allow_wait_restart`；无可用 `board.md`/`tasks.md`/探针时返回 `unknown`

#### Scenario: v2 Install and Upgrade Preview report custom hooks without writing

- **WHEN** 在含自定义 `.codex/hooks.json` 的目录执行 `manage.ps1 -Action Install|Upgrade -WorkflowProfile v2 -Preview`
- **THEN** 输出 `plannedWrites` 与 `discoveredCustomStopHooks` 计数及重叠提示（如有），不写入或删除任何文件


### Requirement: Scoped entry points and consequence-sized independent review

在 `review` 模式下，独立于实施与修复者的会话（优先不同模型家族，不可用时允许同家族独立会话并记录工具/模型）SHALL 严禁修改产品源码、配置或测试文件，只允许写入 `.ai/relay/<change-id>/`、活动目标选择元数据 `.ai/relay/CURRENT`（仅限显式 `<change-id>` 或唯一看板合法回退）及验收完全满足时的 `tasks.md`，确保双会话长期复用；审查以 `board.md`、`wp-XX.md` 与完整 WP 变更范围为入口按需查阅 OpenSpec/源码，结论区分 `BLOCKER`、`NOTE` 与 `⚠️`。

#### Scenario: Same-family independent session proceeds when heterogeneous is unavailable

- **WHEN** 某需审查 WP 在不同模型家族额度不可用时，由同模型家族中与实施/修复者真正独立的另一会话执行 `review`
- **THEN** 审查正常继续并记录实际审查工具与模型；实施或修复者自审及自任必需 `H` 验证仍被禁止

#### Scenario: Review accurately covers untracked, staged, committed, and multi-repo changes

- **WHEN** 待审查 WP 包含新增未跟踪文件、已提交区间、跨多仓库修改，或与同工作树内其他 WP 共享文件边界
- **THEN** 审查者依据 WP 声明的仓库与变更范围获取完整 diff（而非仅无参数 `git diff`），准确识别属于本 WP 的全部改动后再下结论

#### Scenario: Reviewer checks authoritative OpenSpec when summary omits criteria

- **WHEN** `wp-XX.md` 摘要遗漏原始 OpenSpec 验收条件或模块约束
- **THEN** 审查者直接只读查阅对应的 OpenSpec 规范、设计与模块 `AGENTS.md` 核对规范符合性，不受“仅读三项”限制

#### Scenario: Reviewer separates blockers from non-blocking notes

- **WHEN** 独立审查者核对实际变更与当前输入匹配的测试证据
- **THEN** 仅将违背规范或安全/并发/契约/构建等实质缺陷列为 `BLOCKER`，样式或额外测试建议记为 `NOTE`，跨包未验证项记为 `⚠️`

#### Scenario: Review session refuses in-session product code fixes

- **WHEN** 处于 `review` 模式的会话判定 `FIX REQUIRED` 或 `[~] blocked`，随后用户在当前审查会话中回复普通确认、直接要求顺手修改产品代码，或针对 `product`/两轮上限阻塞明确回复 `(a)` 授权有限额外修复与复核轮次
- **THEN** 该 `review` 会话 SHALL NOT 修改任何产品源码、配置或测试文件。仅当阻塞类型为 `product`/两轮上限且负责人明确授予 `product` `(a)` 时，MUST 将未消费的 `## Recovery / Owner disposition`（`product (a)`、受限范围、1 次修复 + 1 次独立复核，保留原累计计数）持久化写入 `wp-XX.md`（若另有独立 `review-wp-XX*.md` 一并写入）及 `board.md` `Progress Ledger` 后停止，并输出 `Command: do <change-id> <WP-XX>`（非 `Wait`；若只读沙箱无法写入 `.ai/relay/<change-id>/`，MUST 明确警告操作者 `(a)` 未落盘并提示其在修复会话重述 `(a)`）；普通确认或要求顺手改码严禁生成未消费 `(a)` 授权（预算内 `FIX REQUIRED` 仅记录结论并路由 `do`，未授权 `product` 阻塞维持 `Command: Wait`）；`design` 阻塞仍须走 `triage` 阶段 2（`Command: triage <change-id> target: <WP-XX>`），`harness` 阻塞仍须核验环境恢复（`Command: Wait`），普通 `(a)` 均不得替代

#### Scenario: Two-lane session reuse preserves reviewer independence

- **WHEN** 会话 A（实施/修复车道）完成 `do <change-id> <WP-XX>` 并根据 `wp-XX.md` 最新 `BLOCKER` 完成修复，全程未触碰产品代码的独立会话 B（审查/验证车道）承接 Round 1 与 Round 2 `review` 及所需 `H` 级修复后独立验证
- **THEN** 会话 B 因从未修改任何产品源码、配置或测试文件而持续保持独立性，无需为第 2 轮或追加轮次重新开设第 3 个全新会话

#### Scenario: Review write allowlist covers CURRENT metadata without expanding write scope

- **WHEN** 独立会话执行显式 `review <change-id> <WP-XX>`、或在 `CURRENT` 缺失/失效且仅存在唯一有效看板时执行简写 `review <WP-XX>`，对比未激活的 `optional` 任务或只读 `doctor.ps1`
- **THEN** 显式 `review` 与合法唯一回退 `review` 允许更新 `.ai/relay/CURRENT` 活动目标选择元数据（不得写入其他共享运行态或产品文件）；未激活任务与 `doctor.ps1` 严格禁止写入 `.ai/relay/CURRENT`

### Requirement: Review pass vs acceptance completion and deferred item handoff

v2 SHALL 明确区分“代码审查通过（`review PASS`）”与“OpenSpec 成果验收完成”。`⚠️ Cannot verify from diff` 仅在完全不影响本 WP 自身必需验收、且于 `board.md` 中具名映射到下游承接 WP（含依赖与负责人）时，才允许本 WP 审查判定 `PASS` 并标为 `[x] done`。若缺少下游联调承接、下游 WP 或环境无法完成验证，相关 OpenSpec `tasks.md` 条目与父变更 MUST 保持未完成，而独立 WP 可继续推进。可选配置留空不得用于跳过必需验收。

#### Scenario: Deferred item has an explicit downstream integration owner

- **WHEN** 审查仅余非阻塞 `NOTE` 与一项明确映射到已建下游联调 WP 的 `⚠️` 跨端验证项，且本 WP 自身必需单测已通过
- **THEN** 当前 WP 可判定 `review PASS` 并标为 `[x] done`，但关联的跨端 OpenSpec 验收条目保持未勾选，直至下游联调 WP 验证通过

#### Scenario: Missing downstream owner or unavailable verification environment

- **WHEN** 存在未验证 `⚠️` 项却无下游承接 WP，或最终联调 WP 因环境不可用无法执行必需验证
- **THEN** 相关 OpenSpec 验收条目与父变更不得宣称全部完成；不依赖该项的独立 WP 仍可正常继续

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

- **WHEN** 负责人针对 `product` 类 `[~] blocked` 的 WP 明确授权一次有限修复与复核范围（包括已在 `review` 会话授予并作为未消费记录持久化到 `.ai/relay/<change-id>/` 与 `board.md` `Progress Ledger`、且晚于最新已消费审查结论的情形）
- **THEN** 执行车道（`do`/`finish`/`fix`）读取到该未消费持久化 `(a)` 后 MUST 直接恢复执行该有限范围并在完成时标记消费，不得重复向负责人索要 `(a)` 授权；全过程保留原累计 verdict 与失败记录且仍受该有限范围约束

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

- **WHEN** `plan` 完成初始化，或某 WP 标为 `[x] done` 后看板仍余 2 个及以上未完成 WP 需要推进（即使串行依赖链上当前仅有 1 个 WP 满足依赖并就绪）
- **THEN** `Next Step` 推荐卡给出依赖已全部 `[x] done` 的唯一首选 WP（携带显式 `Command: do <change-id> <WP-XX>` 命令与四轴决策字段，而非 `finish <change-id>`），其余并行就绪 WP 标为可选备选（无则 `none`）；若全部 WP 已收口或均因未决阻塞等待裁决，则如实汇报收口或待决定状态

#### Scenario: Last remaining WP recommends finish as primary command with do as alternate

- **WHEN** 某 WP 标为 `[x] done`（或 `plan` 仅生成 1 个未完成 WP），且当前 `board.md` 总未完成 WP 数量恰好为 1（而非仍有下游未完成 WP 的串行中间节点），该唯一未完成 WP（`<WP-XX>`）依赖就绪且未阻塞，且存在可执行的本地工作并无更具体的审查后交接
- **THEN** 若该唯一未完成 WP 尚未动工（`[ ] todo`）且体量为 `M`/`L` 或带有 `M`/`H`/显式审查门禁，`Next Step` 将主 `Command` 设为 `do <change-id> <WP-XX>` 并将 `finish <change-id>` 设为 `Alternate`；仅当其已处于 `[~] in_progress` 或属小体量空门禁 `S`（`XS`/`S`）收口时，将主 `Command` 设为 `finish <change-id>` 并将 `do <change-id> <WP-XX>` 设为 `Alternate`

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
- **THEN** `review proposal` 仅写入 `review-proposal.md`（及获准 `CURRENT` 元数据；仅在记录明确会话内 `product` `(a)`/`(b)`/`(c)` 处置且 `board.md` 已存在时，允许并必须向已有 `board.md` 追加对应 `Progress Ledger` 处置行，绝不新建 `board.md`，不改动产品、OpenSpec 或 `docs/reviews/<change-id>/`），只读核对相关代码与规范而不改动提案；`fix proposal` 仅修订 `openspec/changes/<change-id>/*` 并在 `review-proposal.md` 末尾追加修订反馈（严禁改产品源码/测试），复审可沿用同一未污染审查会话直接核对新增修订

#### Scenario: Cross-platform implementation review and reconcile uses fixed append-only report

- **WHEN** 独立审查会话执行 `review change <change-id>` 审查整项变更（涵盖完整 diff、OpenSpec 符合性与实测证据）并将发现写入 `.ai/relay/<change-id>/review-change.md`，随后实施会话执行 `fix change <change-id>`
- **THEN** `fix change` 逐条核对发现、仅修复确认成立的问题、运行针对性验证并在 `review-change.md` 末尾追加核对与验证反馈（保留原审查正文不变，不自动提交、归档或发布）；Round 2 通过后 `review change` 在 `review-change.md` 写入 `PASS` ，按约定同步正式记录后直接勾选完全满足的 `tasks.md` 与刷新 `board.md`（如有；不强刷 `100%`，不勾 `⚠️`/范围外项）后停止；仅当处于只读沙箱无法写入时由后续 `finish`/WP 兜底镜像

#### Scenario: Change-level reviewer stays read-only after FIX REQUIRED or in-session (a)

- **WHEN** 处于 `review proposal` 或 `review change` 模式的会话判定 `FIX REQUIRED` 或 `[~] blocked`，随后用户在当前审查会话回复普通确认、直接要求顺手修改提案或代码，或针对 `product`/两轮上限阻塞明确回复 `(a)` 有限追加授权
- **THEN** 该审查会话 SHALL NOT 修改 `docs/reviews/<change-id>/` 下的正式记录、任何 OpenSpec 文件、产品源码、配置或测试文件。仅当阻塞类型为 `product`/两轮上限且负责人明确授予 `product` `(a)` 时，MUST 将未消费的 `## Recovery / Owner disposition`（保留原累计计数与失败签名）追加写入 `review-proposal.md` / `review-change.md`，且若 `board.md` 已存在则对 `review proposal` 与 `review change` 均须同步追加 `Progress Ledger` 处置行（绝不新建 `board.md`），随后输出 `Command: fix proposal <change-id>` / `Command: fix change <change-id>`（非 `Wait`）使后续 `fix` 会话直接准入而无需重复索要授权（若只读沙箱阻止写入，MUST 明确提示操作者在修复会话重述 `(a)`）；普通确认或要求顺手改提案/代码严禁产生未消费 `(a)` 授权；`design` 阻塞仍须经 `triage` 阶段 2 确认，`harness` 阻塞仍须核验环境恢复，普通 `(a)` 严禁替代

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
- **THEN** 执行者 MUST 在同一会话内连续推进所有本地可实施代码与隔离/针对性测试（将无法于本机验证的外部环境项留作 `⚠️` 并保持其 `tasks.md` 未勾），严禁在只做状态检查、跑前置冒烟、只做局部配置编辑或仅做只读调研后早退停机（包括省略推荐卡或凭主观估算自判上下文耗尽便以 `Checkpoint` 回指 `Command: finish <change-id>`）

#### Scenario: Finish emits Wait with concrete owner options on true blocking ambiguity instead of looping

- **WHEN** `finish` 在关键实现路径上遇到无法从本地代码、OpenSpec 或测试推导出的业务语义冲突或必需外部前置缺失（且无法继续推进本地编码）
- **THEN** 执行者 MUST 列出 1–3 个带编号的具体待负责人拍板选项或确切缺失前置，并在 `Next Step` 输出 `Command: Wait` 暂停等待裁决，严禁以 `Checkpoint` 输出自指 `Command: finish <change-id>` 制造空转循环

#### Scenario: Finish supports explicit scope focus with fail-closed change-id parsing and partial closure

- **WHEN** 某变更同时包含可本机实施的 第 3 节与第 4 节（可另含无关外部环境项），用户运行强制带 `scope:` 前缀的 `finish A scope: section 3` 并经合法断点暂停及独立 `review change A` `PASS` 镜像闭合第 3 节；对比存在 `CURRENT=A`（含 `WP-04`）且同时存在活动变更 `WP-04` 时执行 `finish WP-04` vs `finish scope: WP-04`，以及执行未知裸标识 `finish WP-99` / `finish unknown-change-id`
- **THEN** （1）`finish A scope: section 3` 发生的合法断点推荐卡与只读沙箱待兜底镜像推荐卡 MUST 均携带 `Command: finish A scope: section 3`，跨会话复制任一卡片都仅执行或兜底闭合第 3 节；通常情况下独立 `review change A` 输出第 3 节 `PASS` 时即直接闭合第 3 节 `tasks.md`/`board.md`（绝不触碰范围外第 4 节、绝不强刷 `board.md` 为 `100%` 或误勾范围外/`⚠️` 条目，同时保留 `CURRENT=A` 及对第 3 节的阻塞继承与 Reopen-on-Edit）并单独推荐剩余本地第 4 节（`finish A`）或 `Wait`/`none`；（2）禁止裸 `WP-` 聚焦简写，所有不带 `scope:` 的单标识一律按 `<change-id>` 解析——活动变更 `WP-04` 存在时 `finish WP-04` 锁定变更 `WP-04`（仅 `finish scope: WP-04` 聚焦 `A` 的 `WP-04`），而未知裸标识 `finish WP-99` 或 `finish unknown-change-id` MUST 严格 Fail-Closed 零写入拒绝停机并列出可选变更或纠正操作，输出 `Command: Wait`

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

### Requirement: Deterministic v2 state helper (relay-ctl.ps1)

v2 规范包 SHALL 提供与 `doctor.ps1`、`stop-hook.ps1` 共享 `docs/engrelay/scripts/common.ps1` 的零外部依赖工具 `docs/engrelay/scripts/relay-ctl.ps1`（兼容 Windows PowerShell 5.1 与 PowerShell 7），提供四个可选原子子命令：`resolve`、`sync-board`、`checkpoint` 与 `validate-card`，用于减少手工 Markdown 编辑漂移且不替代“文件系统即状态”的透明契约。

#### Scenario: resolve handles explicit, CURRENT, and fallback while failing closed on corrupt CURRENT or reparse points

- **WHEN** 调用 `relay-ctl.ps1 -Action resolve` 处理有效显式 `-ChangeId`、有效 `.ai/relay/CURRENT`、缺失或失效但候选唯一的 `CURRENT`、多候选歧义、未知裸 ID（如 `WP-01`）、损坏的 `CURRENT`（如 `../escape` 或多行）或候选目录含重解析点/junction
- **THEN** 有效显式/指针/唯一失效回退返回退出码 `0` 与 JSON；未知 ID、多候选歧义、损坏 `CURRENT`（`status: "invalid_current"`）及重解析点/junction 一律退出码 `1` 并 Fail-Closed 拒绝，不静默回退

#### Scenario: sync-board updates Markdown table safely, validates 100 percent weights, and appends ledger chronologically

- **WHEN** 调用 `relay-ctl.ps1 -Action sync-board` 更新指定 WP 的 `Status`（含表格单元格含反引号包裹 `|` 的情形，如 `` `S|M` ``）及可选 `-LedgerNote`
- **THEN** 脚本按表头动态定位 `Weight`/`占比` 与 `Status`/`状态` 列，校验整数权重之和等于 `100%`，同步更新对应 Mermaid 节点标记与顶部 `Progress` 百分比，并在 `Progress Ledger` 小节内替换 `(none yet)` 或按时间顺序追加新条目（拒绝内嵌换行）

#### Scenario: checkpoint enforces active anchor, trigger allowlist, and true 15-line cap

- **WHEN** 调用 `relay-ctl.ps1 -Action checkpoint` 传入无效 `Trigger`、不存在的 `<change-id>` 锚点、内嵌换行的控制字段或超过 15 个真实序列化行的 `-Done`/`-Remaining`/`-NextStep`
- **THEN** 脚本一律退出码 `1` 且零写入；仅当活动锚点存在、`Trigger` 符合封闭白名单且序列化后的完整 `## Checkpoint` 块不超过 15 行时追加落盘并返回退出码 `0`

#### Scenario: validate-card validates five-line Next Step card, Command grammar, and Wait option pairing

- **WHEN** 调用 `relay-ctl.ps1 -Action validate-card` 校验标准 5 行卡片、带 1–3 条编号选项的合法 `Command: Wait` 卡片、缺选项的 `Command: Wait` 卡片、非 `Wait` 却携带编号选项的卡片或含非法 `Command:` 语法的卡片
- **THEN** 合法标准 5 行卡与带 1–3 编号选项的合法 `Wait` 卡返回退出码 `0`；其余均返回退出码 `1` 并指出具体校验错误
