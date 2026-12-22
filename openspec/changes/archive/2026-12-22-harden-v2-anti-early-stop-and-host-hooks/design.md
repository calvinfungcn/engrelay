# Design

## Context

动机与范围见 [proposal.md](./proposal.md)。现行 EngRelay v2 基线（`2.5.0`）存在两个结构性缺口：
1. `RULES.md` §3.4 与 `SKILL.md` 的反早退禁令锚定在“禁止零改动写 `Checkpoint`”，模型若既不改代码也不写 `Checkpoint`、只口头汇报“尚未实施”并吐出五线自指 `Command: do <id> <WP-XX>`，会绕过字面规则。
2. 宿主写工具失败、只读/Plan 模式或 Windows PowerShell `ExecutionPolicy` 受阻时，无统一要求原样暴露错误并报 `Command: Wait`；同时仓库不随包提供可移植的宿主 `Stop` Hook 护栏，导致使用者需按项目手写硬编码脚本。

三种目标宿主的 `Stop` Hook 契约差异如下：

| 宿主 | 项目级配置路径 | JSON 顶层结构 | Stdin 关键字段 | 拦截输出 (stdout) | 防循环字段 |
| --- | --- | --- | --- | --- | --- |
| Codex CLI | `.codex/hooks.json` | `{"hooks":{"Stop":[{"hooks":[{...}]}]}}` | `stop_hook_active`, `turn_id`, `transcript_path`, `last_assistant_message` | `{"decision":"block","reason":"..."}`（放行时静默退出 `0`） | `stop_hook_active` |
| Agy (Antigravity) | `.agents/hooks.json` | `{"engrelay-stop":{"Stop":[{...}]}}`（扁平数组） | `continuationActive`, `terminationReason`, `lastUserInput`, `transcriptPath` | `{"decision":"continue","reason":"..."}`（放行时 `{}`，严格 protojson camelCase） | `continuationActive` + 仅 `terminationReason == "NO_TOOL_CALL"` |
| Grok CLI | `.grok/hooks/engrelay-stop.json` | `{"hooks":{"Stop":[{"matcher":"","hooks":[{...}]}]}}` | `stop_hook_active`/`stopHookActive`, `last_assistant_message`, `transcript_path`, `GROK_*` 环境变量 | `{"decision":"block","reason":"..."}`（放行时静默退出 `0`） | `stop_hook_active` / `stopHookActive` |

> **关键路径差异**：Agy Hook 进程的工作目录为 `hooks.json` 所在目录（`.agents/`），因此命令引用脚本需使用 `../docs/engrelay/scripts/stop-hook.ps1`；Codex CLI 与 Grok CLI 相对项目根引用 `docs/engrelay/scripts/stop-hook.ps1`。

## Goals / Non-Goals

**Goals:**
- 在不突破 `RULES.md` + `SKILL.md` 合计 `<= 150` 行硬预算的前提下，封死零改动纯汇报早退并强制工具/权限/策略失败显性报 `Command: Wait`。
- 提供零 Python venv 依赖、兼容 Windows PowerShell 5.1 与 PowerShell 7 的统一 `stop-hook.ps1`，支持 Codex CLI、Agy、Grok CLI 三种契约。
- 为 `manage.ps1` 增加显式可选的 `-StopHookTarget`，实现 JSON 安全合并、升级保留用户自定义 Hook、卸载精确剥离以及 `doctor.ps1` 只读体检。

**Non-Goals:**
- 不自动修改 `.codex/config.toml`、用户/系统级 PowerShell `ExecutionPolicy` 或内置特定版本宿主的 `apply_patch.ps1` 绕过脚本。
- 不引入常驻守护进程或后台任务调度器。
- 不改变 `full` / `lite` 行为、默认 `SkillTarget=none` 或未指定 `-StopHookTarget` 时的零 Hook 默认。

## Decisions

### 1. Core 协议两处精准收紧（保持 `<= 150` 行）
- **决策**：在 `RULES.md`（§3.4 与 §3b.1）和 `SKILL.md`（`do` 与 `finish`）中完整保留既有摘要路径（`.ai/relay/<change-id>/wp-XX.md`）、状态报告、风险升高刷新门禁、禁 `DONE_WITH_CONCERNS` 自关及所有 `Wait` 路径附 1–3 项编号选项等义务，并精准收紧两点：
  1. **暂停优先于零改动禁令**：当且仅当**无用户显式暂停且无宿主可核验硬限制/终止信号**时，同时禁止“零产品改动后写 `Checkpoint`”与“零产品改动仅口头汇报未实施并自指 `Command: do/finish`”；若用户显式暂停或宿主返回可核验硬限制信号（即使发生在首笔产品改动之前），显式豁免并允许写入记录结构化 `Trigger:` 前缀（`user_pause` 或 `host_hard_limit: <signal>`）的 `<= 15` 行 `Checkpoint` 而不触发审查。
  2. **区分未恢复阻塞与已恢复工具报错**：若写工具、补丁脚本、只读/Plan 模式、沙箱或执行策略出现**当前会话无法恢复的阻塞失败**，MUST 原样报告失败工具/命令与错误摘要并输出 `Command: Wait`（附 1–3 个编号解阻选项）；若工具报错已在当前会话通过合法替代操作或重试恢复且本地工作仍可继续，则不得借机 `Wait`，MUST 继续本地实施。
- **理由**：当前两文件合计 132/150 行，仍有 18 行余量，可精准消除语义漏洞且对全宿主生效。
- **替代方案**：另写独立反早退文档 → 放弃，因为会增加必读体积且削弱执行入口即时约束力。

### 2. 统一单脚本 `payload/docs/ai-collaboration/v2/scripts/stop-hook.ps1`（零 Python venv 依赖）
- **决策**：使用 PowerShell 编写单一脚本，通过 `-HostFormat codex|agy|grok` 参数区分协议适配器，共享核心判定函数：
  - **显式触发与目标/范围解析**：解析当轮用户指令，支持 `$engrelay` 与 `/engrelay` 前缀，识别 `do [<change-id>] <WP-XX>` 与 `finish [<change-id>] [scope: <selector>]`（允许命令后附带补充说明）；非显式回合直接放行。将用户指令与助手回复中的 `Command:` 统一规范化为 `(mode, resolvedChangeId, targetOrScope)`：省略 `<change-id>` 时读取 `.ai/relay/CURRENT` 补全；`do` 规范化 `<WP-XX>`（不区分大小写）；`finish` 规范化 `scope: <selector>`（去首尾空白并折叠内部连续空白，无 `scope:` 时为空）。若任一侧无法唯一解析 `<change-id>` 则 fail-open。
  - **Agy 消息提取**：读取 `transcriptPath`（UTF-8），定位最后一条 `type == "USER_INPUT"`，提取其后最后一条 `type == "PLANNER_RESPONSE"` 的 `content` 字段作为助手回复；若 `lastUserInput` 存在则优先用于显式命令识别。
  - **结构化 `Trigger:` 前缀封闭白名单（零自然语言正则）**：`Checkpoint` 块必须包含显式 `Trigger:` 行（支持 `- **Trigger**:`、`- Trigger:`、`Trigger:`），经去首尾空白与外层成对反引号/引号清洗后，仅接受以下两种大小写不敏感的封闭枚举前缀：
    1. `user_pause`：匹配 `(?i)^user_pause(?:\s*[:|]\s*(.*))?$`，可单独填写或以 `:` / `|` 附带可选说明（说明不得为占位符 `^<[^>]+>$`）；
    2. `host_hard_limit`：匹配 `(?i)^host_hard_limit\s*[:|]\s*(.+)$`，必须以 `:` / `|` 附带非空、非占位符（且小写不属于 `none`、`n/a`、`na`、`tbd`、`todo`、`-`、`null`、`empty`）的宿主信号原文或错误摘要。
    - 其余一切输入（缺少 `Trigger:` 行、无前缀中英文自由散文、带任意修饰语的否定句、主观额度估计、错误前缀如 `user_pause_extra:`、空信号 `host_hard_limit:`）一律判定为无合法断点并拒绝豁免，从根源消除自然语言正则绕过与误杀。
  - **绑定本轮与目标的 `Checkpoint` 鲜度核验（严格分级优先级，首命中即定案）**：若已解析目标文件（`do` 对应 `.ai/relay/<change-id>/wp-XX.md`；`finish` 对应 `.ai/relay/<change-id>/finish.md`，聚焦时须与当前目标兼容）不存在或末尾不存在通过上述结构化 `Trigger:` 白名单校验的合法 `Checkpoint` 块，则直接判定为“无合法断点”（不予豁免）。当末尾存在合法最新 `Checkpoint` 块时，**按以下互斥顺序逐级判定，高优先级结论严格覆盖低优先级信号，禁止并列 `OR` 导致冲突**：
    1. **优先级 1 — 已核验断点自身身份（最高优先级，严格覆盖无关文件编辑与文件 `mtime`）**：
       - **1a（`turn_id` 核验）**：若 Hook 输入/transcript 提供本轮 `current_turn_id` 且最新 `Checkpoint` 块载有 `turn_id`——相等则判定**本轮新鲜（放行）**；不等则直接判定**旧轮陈旧（拦截一次）**，即使本轮曾编辑该文件其他段落/标题导致文件 `LastWriteTimeUtc >= T_turn_start` 或产生本轮写入事件亦不得放行。
       - **1b（断点时间戳核验）**：仅当 1a 不适用，且存在本轮起始时间戳 `T_turn_start` 及最新 `Checkpoint` 块内可解析 UTC/ISO 时间戳 `T_ckpt`——`T_ckpt >= T_turn_start` 判定**本轮新鲜（放行）**；`T_ckpt < T_turn_start` 直接判定**旧轮陈旧（拦截一次）**，同样严格覆盖本轮对该文件的无关编辑与 `mtime` 更新。
    2. **优先级 2 — 本轮 transcript 断点内容写入核验（仅在优先级 1 未定案时使用）**：
       - 若本轮 transcript 中针对该目标文件的写入/编辑工具调用包含可检查的写入内容或 diff：只要任一写入新增或更新了 `Checkpoint` 块（含暂停/硬限制依据），判定**本轮新鲜（放行）**；若该目标文件在本轮所有可检查写入均仅改动非 `Checkpoint` 内容（例如仅改标题/备注），判定**旧轮陈旧（拦截一次）**；若写入内容不可见/被截断，则进入优先级 3。
    3. **优先级 3 — 文件修改时间兜底（仅在优先级 1、2 均未定案时使用）**：
       - 若存在可解析的 `T_turn_start` 且目标文件 `LastWriteTimeUtc` 可读：`LastWriteTimeUtc < T_turn_start` 判定**旧轮陈旧（拦截一次）**；`LastWriteTimeUtc >= T_turn_start` 判定**本轮新鲜（放行）**。
    4. **优先级 4 — 鲜度不可核验（严格 fail-open）**：
       - 当优先级 1–3 均无法定案（例如缺失/不可读/无时间戳 transcript 且无可用 `turn_id` 或可检查写入内容）时，严格**放行（fail-open）**，绝不误拦。
  - **放行条件（满足任一即 fail-open）**：
    1. 二次守卫激活（Codex/Grok `stop_hook_active` 或 `stopHookActive` 为真；Agy `continuationActive` 为真）；
    2. Agy `terminationReason` 存在且不等于 `"NO_TOOL_CALL"`；
    3. 回复包含合法非回环交接或终止出口：`Command: Wait`、`Command: review ...`、`Command: none`，或显式 `BLOCKED` / `NEEDS_CONTEXT` 状态（未恢复的工具/权限/执行策略阻塞须走 `Command: Wait` 退出，普通正文中提及已恢复工具报错但仍回指同目标/同范围命令时不放行）；或 `Command:` 已合法路由至不同目标/模式/范围（例如 `do A WP-01` → `Command: do A WP-02` / `Command: finish A`，或 `finish A scope: section 3` 闭合第 3 节后转交剩余工作 `Command: finish A` / `Command: finish A scope: section 4`）；
    4. 对应目标文件按上述优先级 1–4 判定为**本轮新鲜断点**或**鲜度不可核验（fail-open）**（含首笔产品改动前的真实暂停/硬限制）；
    5. JSON 解析失败、transcript 不可读、字段缺失或 `<change-id>` 不可解析。
  - **拦截条件**：显式 `do`/`finish` 回合未命中上述放行条件，且出现以下任一情况：
    - 回复缺失 `Command:` 行；
    - 回复的 `Command:` 与本轮用户指令解析出完全相同的 `(mode, resolvedChangeId, targetOrScope)`（即 `do <同change> <同WP>`、无聚焦 `finish <同change>` → 无聚焦 `finish <同change>`，或同范围 `finish <同change> scope: <同selector>` → `finish <同change> scope: <同selector>`），且目标文件按上述优先级 1–4 判定为**无合法断点**或**旧轮陈旧断点**（含本轮仅改文件无关段落但最新断点仍属旧轮的混合证据情形）。
  - **输出格式**：
    - Codex / Grok：退出码 `0`，拦截时 stdout 输出单行 JSON `{"decision":"block","reason":"..."}`，放行时无输出。
    - Agy：退出码 `0`，拦截时 stdout 输出 `{"decision":"continue","reason":"..."}`，放行时输出 `{}`（严格符合 protojson，不带未知键）。
  - **Windows 调用命令**：使用 `powershell -NoProfile -ExecutionPolicy Bypass -File <relpath> -HostFormat <host>`，避免本机 `Restricted` 执行策略阻塞 EngRelay 自身的 Hook（不修改用户/系统全局策略）。文档注明非 Windows 环境可改用 `pwsh`，且缺失解释器时按各宿主规范 fail-open。
- **替代方案**：使用 Python 脚本 → 放弃，因为不同项目 Python 路径与虚拟环境差异极大（本机案例即依赖特定 venv），而 Windows 仓库管理器与 `doctor.ps1` 已天然基于 PowerShell。

### 3. Manifest v2 扩展与结构化 JSON 归属保护
- **决策**：
  - 保持 manifest `version = 2`，新增可选字段 `stopHookTargets`（规范化有序数组，默认 `@()`，对应 CLI `-StopHookTarget none`）。当 `stopHookTargets` 为空时，不改变既有 `deploymentFingerprint` 计算逻辑，确保与 `2.5.0` 安装/检查完全向后兼容。
  - 为 `manage.ps1` 增加 `[string[]]$StopHookTarget` 参数（支持 `'none'`、`'codex'`、`'agy'`、`'grok'`、`'all'` 及逗号分隔组合，规范化去重排序并禁止 `'none'` 与其他值混用）。`full` / `lite` 传入非 `none` 直接拒绝。
  - **三宿主文件归属模型**：
    - `.grok/hooks/engrelay-stop.json`：独立受管文件，沿用 `kind = 'file'` 归属校验；若目标已存在内容不同的未受管文件则拒绝安装。
    - `.codex/hooks.json` 与 `.agents/hooks.json`：新增 `kind = 'hook-json'` 记录，保存 `preexisting`、`beforeHash`、`backup`、`hookFormat`（`codex` / `agy`）、`managedKey`（Agy 为 `"engrelay-stop"`，Codex 为受管命令标识串）及 `managedEntryHash`（仅哈希受管条目规范化 JSON，而非整个文件），允许用户在文件其他位置合法新增或修改自定义 Hook 而不触发误报漂移。
  - **安全合并与冲突拒绝**：
    - 读取既有 JSON 失败或顶层/事件字段类型不符 → 写入前 fail-closed 零写入；
    - Agy 若已存在非受管同名顶层键 `"engrelay-stop"` → 拒绝覆盖；
    - Codex 若已存在指向相同 `stop-hook.ps1` 的非受管条目 → 拒绝重复接管；
    - `Upgrade`：仅替换/校验受管条目与 `stop-hook.ps1`，保留用户后续新增的全部自定义 Hook；
    - `SetMode`：保留 `stopHookTargets` 与 Hook 文件不变；
    - `Uninstall`：仅移除受管条目；若 JSON 移除后仍含用户键/条目则回写保留文件，若彻底为空且 `preexisting=false` 则删除文件并仅清理安装新建的空父目录。
    - 在已激活安装上再次运行 `Install` 并传入不同 `-StopHookTarget` → 写入前拒绝，提示先执行受保护 `Uninstall`。
  - **受管包文件更新**：`Get-BasePlan` 的 v2 文件清单新增 `scripts/stop-hook.ps1`（即安装到 `docs/engrelay/scripts/stop-hook.ps1`）。
- **替代方案**：对 `hooks.json` 使用整文件 SHA256 校验 → 放弃，因为用户日后添加自己的 lint/safety hook 会立刻导致 `Upgrade` / `Uninstall` / `doctor.ps1` 误判漂移。

### 4. `doctor.ps1` 只读体检扩展
- **决策**：保持严格零写入。在既有 `manifest.json` 校验后：
  - 若 `stopHookTargets` 非空，逐项校验 `.grok/hooks/engrelay-stop.json` 整文件哈希及 `.codex/hooks.json` / `.agents/hooks.json` 的 JSON 语法与受管条目存在性/规范化哈希（忽略用户额外新增的其他 Hook）。
  - 在 Windows 上通过 `Get-ExecutionPolicy`（异常时跳过不报错）读取当前作用域策略；若为 `Restricted` 或 `AllSigned`，输出中性非阻塞 `Notice:` 提示可能影响本地辅助脚本（如项目自定义 `apply_patch.ps1`）。
  - 若 `SkillTarget=none`，输出中性提示当前未部署宿主 Skill 发现副本。
  - 所有宿主均附加说明：静态文件校验不证明宿主已完成首次信任授权（Codex TUI 信任、Grok `--trust` 或 `/hooks-trust`）或实际会话加载。

## Risks / Trade-offs

- **[宿主协议演进]** Codex / Agy / Grok CLI 更新可能调整 stdin/stdout 字段名或信任机制 → 适配器集中于 `stop-hook.ps1` 单文件且全路径严格 fail-open，降低升级破坏面。
- **[合法 `Checkpoint` 误拦 vs 陈旧断点/自由文本误放]** 若用自然语言正则判断 `Trigger:`，自由散文、否定修饰语或主观估计会不断绕过或误杀；若仅检查文件里是否存在历史 `Checkpoint` 或盲信文件 `mtime`/通用写入事件又会在本轮仅改动文件无关段落时放过携带旧轮断点的新空转回环 → 采用封闭结构化 `Trigger:` 前缀白名单（`user_pause[: <note>]` / `host_hard_limit: <signal>`，支持 `:` 或 `|`）彻底取代自然语言正则，并结合严格四级鲜度优先级（断点自身 `turn_id`/时间戳身份 > 本轮可检查 `Checkpoint` 内容写入 > 文件 `LastWriteTimeUtc` 兜底 > 不可核验严格 fail-open），同时 `stop_hook_active` / `continuationActive` 确保最多拦截 1 次。
- **[Windows 命令行与非 Windows 运行时差异]** 仅凭 `powershell` 命令在纯 Linux/macOS 环境下可能不可用 → 当前仓库面向 PowerShell 5.1/7 维护，文档显式说明非 Windows 需 `pwsh` 且缺解释器时宿主会 fail-open。
- **[本机实机覆盖限制]** 若开发机缺少 `grok` CLI 或 `codex` CLI 可执行文件，Grok / Codex 契约通过合成 JSON + transcript 夹具验证，并在验证记录中明确标注未完成实机宿主加载。
- **[Agy `hooks.json` 路径基准]** Agy 以 `hooks.json` 所在目录为工作目录，使用相对路径 `../docs/engrelay/scripts/stop-hook.ps1` 依赖标准 `.agents/hooks.json` 布局；若用户手工移动文件则需同步调整路径，已在 `doctor.ps1` 校验并提示。
