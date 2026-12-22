# Proposal

## Why

在真实项目中执行 EngRelay v2 的 `do` / `finish` 任务时，若遇到模型早退或宿主写工具、沙箱及脚本执行策略受阻，Agent 可能在零产品改动且未写 `Checkpoint` 的情况下，仅口头汇报“尚未实施”并输出自指 `Command: do <id> <WP-XX>` 造成空转，同时掩盖真实的底层工具错误。仅靠核心协议中的软提示词无法稳定约束所有模型；若让使用者在每个项目手工编写带硬编码路径的 `Stop` Hook 并自行排查环境，维护成本高且容易失效。

## What Changes

- **Core 协议收紧（零改动早退与工具失败显性化）**：更新 `payload/docs/ai-collaboration/v2/RULES.md`、`payload/docs/ai-collaboration/v2/skills/engrelay/SKILL.md` 与 `payload/docs/ai-collaboration/v2/templates/wp.md`（继续严守核心规则合计 `<= 150` 行预算，并完整保留既有摘要路径、状态报告、门禁刷新、禁 `DONE_WITH_CONCERNS` 自关及所有 `Wait` 附编号选项要求）：
  - 在**无用户显式暂停或可核验宿主硬限制信号**时，将反早退禁令扩展为同时禁止“零产品改动写 `Checkpoint`”与“零产品改动 + 纯口头状态汇报 + 自指 `Command: do/finish`”；同时明确**用户显式暂停或可核验宿主硬限制信号即使发生在首笔产品改动之前亦获豁免**（写入含结构化 `Trigger: user_pause` 或 `Trigger: host_hard_limit: <signal>` 的 `<= 15` 行 `Checkpoint` 且不触发审查）。
  - 明确规定 `do` / `finish` 在文件编辑、补丁脚本或 shell 命令因只读/Plan 模式、沙箱、权限或执行策略出现**当前会话无法恢复的阻塞失败**（有别于已通过合法回退或重试恢复的临时工具报错）时，MUST 原样报告失败工具与错误摘要并输出 `Command: Wait`（附 1–3 个编号解阻选项），严禁掩盖阻塞并自指回环。
- **可选可移植的宿主 `Stop` Hook 护栏（首批支持 Codex CLI、Agy、Grok CLI）**：
  - 在 v2 包内新增无外部 Python 虚拟环境依赖的统一脚本 `payload/docs/ai-collaboration/v2/scripts/stop-hook.ps1`，适配 Codex CLI、Agy、Grok CLI 三种 stdin/stdout 契约，按解析后的命令与 `scope` 识别缺交接卡或同目标/同范围自指回环（放行诸如 `finish A scope: section 3` 闭合后转交 `finish A` 的跨范围合法交接），仅认**绑定本轮且匹配目标**并携带结构化 `Trigger:` 封闭前缀（`user_pause` 或非空非占位 `host_hard_limit: <signal>`）的合法 `Checkpoint`（按固定优先级判定且已核验断点身份优先于无关文件写入，拒绝自由文本/否定句/主观估计及陈旧断点，无法核验轮次或输入异常时严格 fail-open），单回合最多拦截一次。
  - 在 `scripts/manage.ps1` 为 v2 增加显式可选参数 `-StopHookTarget`（默认 `none`，支持 `codex`、`agy`、`grok` 单选/多选组合或 `all`），安全管理 `.codex/hooks.json`、`.agents/hooks.json` 与 `.grok/hooks/engrelay-stop.json` 的安装、结构化 JSON 安全合并、升级与卸载，完整纳入 manifest v2 归属保护与备份恢复。未指定 `-StopHookTarget` 时保持默认零 Hook 安装与既有 `full` / `lite` 隔离。
- **只读环境与 Hook 体检**：增强 `payload/docs/ai-collaboration/v2/scripts/doctor.ps1`（保持严格零写入），核验已托管 `Stop` Hook 文件与合并条目完整性，并在 Windows PowerShell `ExecutionPolicy` 受限或 `SkillTarget=none` 时输出中性非阻塞提示，明确宿主信任与实际加载需在真实会话核验。
- **边界与非目标**：不自动改写 `.codex/config.toml`、用户/系统级 PowerShell `ExecutionPolicy` 或特定宿主版本的 `apply_patch.ps1` 绕过脚本；不引入常驻调度器；不改变 `full` / `lite` 行为与既有 `S|M|H` 独立审查门禁。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

- `engrelay-v2-relay`：收紧 `do` / `finish` 零改动纯汇报早退禁令与写工具失败显性报 `Wait` 要求，新增统一 `stop-hook.ps1` 护栏契约及 `doctor.ps1` 只读环境与 Hook 体检要求。
- `workflow-profiles`：扩展 v2 部署集合与可选多宿主 `-StopHookTarget`（`none` / `codex` / `agy` / `grok` / `all`）的受保护安装、结构化 JSON 安全合并、升级与卸载归属契约，保持默认向后兼容与 `full` / `lite` 隔离。

## Impact

- **受影响文件**：`payload/docs/ai-collaboration/v2/{RULES.md,skills/engrelay/SKILL.md,templates/wp.md,scripts/stop-hook.ps1,scripts/doctor.ps1,README.md,README.zh-CN.md}`、`scripts/manage.ps1`、`scripts/test-v2-workflow.ps1`、根目录 `README.md` / `README.zh-CN.md` 及一次性夹具验证。
- **兼容性**：未传 `-StopHookTarget` 的既有安装与 `Upgrade` / `SetMode` 流程保持向后兼容；`full` 与 `lite` 拒绝非 `none` 的 `-StopHookTarget`；不改写历史快照或真实项目。
- **验证限制**：若当前机器缺少某宿主 CLI（如 `grok`），对应契约通过合成夹具验证并如实记录未实机加载限制。
