## MODIFIED Requirements

### Requirement: Platform-native continuous execution and lightweight checkpointing

在 `do` 模式下，当前平台 SHALL 连续完成编码、针对性测试与自简 diff，退出向 `.ai/relay/<change-id>/wp-XX.md` 写 ≤60 行摘要并报状态。空门禁且测试过可直关；风险升高 MUST 刷新门禁，禁 `DONE_WITH_CONCERNS` 自关。同仓过期测试夹具就地同步，真上游生产缺陷拒改并按状态分流（禁自指，已 `[x] done` 转 `finish`）。现代宿主自动压缩，禁主观自判额度耗尽；`Checkpoint`（≤15 行）仅限 `Trigger: user_pause` 或 `Trigger: host_hard_limit: <signal>`（首笔改动前亦豁免），无此触发禁零改动写断点或口头汇报并自指 `do`/`finish`。未恢复的写工具、补丁、只读/沙箱或执行策略阻塞 MUST 原样报工具与错误并报 `Command: Wait`（附 1–3 项编号选项）。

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

## ADDED Requirements

### Requirement: Portable host stop-hook guardrail for explicit execution turns

v2 规范包 SHALL 提供无外部虚拟环境依赖的 `docs/engrelay/scripts/stop-hook.ps1`，适配 Codex CLI、Agy 与 Grok CLI 的 `Stop` Hook。仅对显式 EngRelay `do`/`finish` 回合（含 `$engrelay`、`/engrelay` 与后置说明）在缺交接卡或同目标/同范围自指回环且无本轮目标匹配 `Checkpoint` 时最多拦截一次；`Trigger:` MUST 采用封闭白名单（`user_pause` 或非空非占位 `host_hard_limit: <signal>`），拒绝自由文本与空信号；断点鲜度按严格优先级判定（已核验身份/断点写入优先于无关编辑或 `mtime`）。跨范围交接、合法出口、二次守卫、不可核验轮次及异常输入 MUST fail-open。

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

#### Scenario: Legitimate exits, valid checkpoints, non-EngRelay turns, and malformed input fail open

- **WHEN** 回复包含 `Command: Wait`、`Command: review ...`、`Command: none`、`BLOCKED`、`NEEDS_CONTEXT`、绑定本轮且匹配目标并携带结构化 `Trigger:` 前缀（`user_pause` 或非空非占位 `host_hard_limit: <signal>`）的合法 `Checkpoint`（含首笔产品改动前），或回合不是显式 EngRelay `do`/`finish`，或输入 JSON/transcript 缺失损坏或无法核验断点轮次
- **THEN** 脚本不输出拦截指令（Codex/Grok 静默退出 `0`，Agy 输出 `{}`），绝不形成死循环或阻塞普通会话

### Requirement: Read-only environment and hook diagnostics in doctor

`docs/engrelay/scripts/doctor.ps1` SHALL 保持严格零写入，校验清单中全部已托管 `Stop` Hook 文件及 JSON 合并条目完整性，并在检测到 Windows PowerShell `ExecutionPolicy` 受限或 `SkillTarget=none` 时输出中性非阻塞提示。诊断输出 SHALL 明确静态文件校验不等于宿主信任授权或实际会话加载。

#### Scenario: Doctor verifies managed hook integrity without modifying files

- **WHEN** 在已启用任意 `-StopHookTarget` 组合的 v2 项目上运行 `doctor.ps1`
- **THEN** 脚本核验已托管 Hook 文件及 JSON 合并条目存在且未被篡改、不写入任何文件，并报告各目标状态；若某托管 Hook 缺失、被篡改或 JSON 损坏则返回非零退出码并指出具体路径

#### Scenario: Doctor emits non-blocking execution policy and discovery notices

- **WHEN** `doctor.ps1` 在 Windows 环境检测到当前进程/作用域 `ExecutionPolicy` 为 `Restricted` 或 `AllSigned`，或项目 `SkillTarget=none`
- **THEN** 脚本仍以正常状态完成已有完整性校验，并输出中性非阻塞提示（注明可能影响本地脚本工具及宿主信任需实机确认），不自动修改执行策略或宿主配置
