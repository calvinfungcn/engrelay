## MODIFIED Requirements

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

### Requirement: Portable host stop-hook guardrail for explicit execution turns

v2 规范包 SHALL 提供零外部虚拟环境依赖的 `docs/engrelay/scripts/stop-hook.ps1`（适配 Codex、Agy、Grok 的 `Stop` Hook），并支持 `-Explain` 输出结构化诊断 JSON。仅对显式 `do`/`finish` 回合的缺交接或同目标/同范围自指回环最多拦截一次；`Trigger:` MUST 使用封闭白名单并按优先级核验断点鲜度。跨范围交接、合法出口、`triage`、二次守卫、不可核验轮次、`common.ps1` 缺失及异常输入 MUST fail-open。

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

## ADDED Requirements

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
