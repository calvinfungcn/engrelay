# EngRelay · AI 编程协作工具包

**小任务从简，交接可续，交付可查。**

[English](README.md) · [快速上手](docs/quickstart.zh-CN.md) · [角色规则](payload/docs/ai-collaboration/README.md) · [来源与许可](THIRD-PARTY-NOTICES.zh-CN.md)

EngRelay 取自 Engineering + Relay，意为工程接力。它为已有代码库中的 AI 编程
Agent 提供角色提示词、任务和交接模板、按风险引入的独立审查，以及检查交付
证据的工具。

**版本 2.6.0** · [下载完整发行包](https://github.com/calvinfungcn/engrelay/releases/tag/v2.6.0) · [MIT 许可证](LICENSE)

## 工作流配置（默认 v2，2.0）

`scripts/manage.ps1` 支持 `-WorkflowProfile v2|full|lite`。
未安装项目现在默认安装 **v2**（`WorkflowMode=optional`、`SkillTarget=none`）；
已安装 `full` 或 `lite` 的项目在执行省略 `-WorkflowProfile` 的 `Upgrade`、`SetMode`、`Status` 或 `CheckVersion` 时，继续保留各自既有配置，不隐式转换。

- **v2（新安装默认）**：面向 OpenSpec 与多平台小额度订阅的极简接力协议（`docs/engrelay/RULES.md` + 单一统一 `engrelay` Skill，核心正文硬上限 ≤ 150 行），包含 WP 三动作闭环（`plan` 拆 2–5 个粗粒里程碑附 `100%` `占比` 与 `mermaid flowchart LR` 拓扑图 / `do` / `review`）、整单收口与无 `plan` 直出 `finish [<change-id>] [scope: <selector>]`（`.ai/relay/<change-id>/finish.md`，无看板沿用 §1 `H` 下限、波及已完成项前先重开并保留历史、聚焦强制 `scope:` 前缀且裸标识 Fail-Closed 解析、本机连续推进并将无关外部缺项记为 `⚠️` 而非提前 `Checkpoint`）、变更级 `review|fix proposal|change` 与固定 `review-proposal.md` / `review-change.md` 报告（其中 `review change PASS` 可直接勾选已满足 `tasks.md` 并同步刷新 `board.md`，不碰产品代码，仅只读沙箱保留 `finish` 兜底镜像）、执行车道一步 `(a)` 授权即修对比审查车道只读停机、`do` 遇上游缺陷防自指路由、正交的**风险门禁（`S|M|H`）**与**难度×体量评估（`C1–C5` × `XS|S|M|L` × `可断点|建议连续`）**、≤15 行无仪式断点、2 轮硬断路器、按变更隔离的 `.ai/relay/<change-id>/`、单行 `.ai/relay/CURRENT` 简写指针、固定五行 `Next Step` 推荐卡（仅剩最后 1 个 WP 时主荐 `finish <change-id>`）、项目自有 `docs/engrelay.config.md`、可选单一宿主 `SkillTarget` 复制，以及可选可移植宿主 `Stop` Hook 护栏（`-StopHookTarget none|codex|agy|grok|all`，默认 `none`，内置无 Python venv 依赖的 `scripts/stop-hook.ps1`）。详见 [EngRelay v2](payload/docs/ai-collaboration/v2/README.zh-CN.md)。
- **整单收口门禁与反早退**：独立 `review change PASS` 直接闭合其覆盖且满足的 `tasks.md` 与 `board.md` 验收（全单闭合直接输出 `Command: none`，若仍有本地工作输出 `finish <change-id>`，仅余外部/授权项输出 `Wait`；仅只读沙箱无法回写时由 `finish` 兜底镜像）；M/H 风险或显式审查要求仍须转交独立审查，H 风险仍须独立审查及修复后独立验证。调用 `do`/`finish` 即授权在同一会话内连续完成本机可实施编码与隔离/针对性测试：无用户显式暂停或可核验宿主硬限制信号（首笔改动前亦获豁免）时，严禁零改动写 `Checkpoint`，也严禁零改动纯口头汇报“尚未实施”并输出自指 `Command: do/finish`，且不得主观自判上下文/额度耗尽。因只读/Plan 模式、沙箱、权限、补丁脚本或执行策略导致的**当前会话不可恢复阻塞**（区别于已恢复的临时工具报错，后者须继续本地实施），必须原样报告失败工具/命令与错误摘要，附 1–3 个编号解阻选项并输出 `Command: Wait`。`Checkpoint` 仅用于用户显式暂停或断点中记录的宿主硬限制信号。仅因本 WP 契约变更而过期的同仓测试夹具在当前 WP 内更新，不重开已 `[x] done` 的上游 WP；已 `[x] done` 上游的真生产缺陷路由到 `finish <change-id>`，`Command: Wait` 只留给未授权或未核验的阻塞。任意 `Command: Wait` 都在推荐卡前列出 1–3 个带编号的可操作选项，且 `Gate` 写明唯一卡点。真实 `NEEDS_CONTEXT` 或关键前置缺失也使用同一形式。聚焦 `scope:` 运行仅闭合范围内验收、绝不强刷 `100%`，且额度断点卡（及只读兜底卡）原样续携该选择器。`PASS` 是审查结论：变更要求正式记录时，审查者同步 `docs/reviews/<change-id>/` 后只关闭已满足的验收。`Command: none` 表示全部验收已经闭合。`Command: Wait` 表示只剩现场证据、外部授权，或必需的正式记录目标不安全，相关任务保持未勾。`finish <change-id> scope: <selector>` 继续一项本地剩余工作，或原样保持尚未闭合的聚焦范围；它不能代替仍开放的 `M`/`H` 审查。上述检查与虚构演练不证明外部宿主加载。
- **Full 与 Lite（冻结兼容配置）**：若新项目明确需要 v1 角色链（`docs/ai-collaboration/`）或 v1 Lite 顺序队列（`docs/engrelay-lite/`），可在安装时显式传入 `-WorkflowProfile full` 或 `-WorkflowProfile lite`。

```powershell
# 新项目默认安装（v2、optional 模式、SkillTarget none）
& ./scripts/manage.ps1 -Action Install -ProjectRoot $engrelayProject
# 为 v2 同时部署单一宿主发现副本
& ./scripts/manage.ps1 -Action Install -ProjectRoot $engrelayProject -WorkflowProfile v2 -SkillTarget cursor
# 为 v2 启用可选可移植 Stop Hook 护栏（none | codex | agy | grok | all）
& ./scripts/manage.ps1 -Action Install -ProjectRoot $engrelayProject -WorkflowProfile v2 -StopHookTarget codex,agy
# 显式安装冻结版 Full 或 Lite
& ./scripts/manage.ps1 -Action Install -ProjectRoot $engrelayProject -WorkflowProfile lite -SkillTarget none
```

检查使用隔离的完整工作树测试包；开发检出不是安装源。本机验证已在 Windows PowerShell 5.1
与 PowerShell 7.6.10 下运行 `test-v2-workflow.ps1`、`test-workflow-profiles.ps1`、
`test-human-doc-lifecycle.ps1`、`test-public-package.ps1`（及 PS 5.1 下的 `test-lite-state.ps1`），
并完成一次性虚构 `v2` 演练（含独立第二会话断点 `do` 续跑与独立两轮 `review`）。后续 v2 手感修订在 Windows PowerShell 5.1.26100.9818 与 PowerShell 7.6.10 上，用一次性工作树包重跑了 `test-v2-workflow.ps1` 与 `test-workflow-profiles.ps1`，并完成双会话复用、`Next Step` 推荐卡与 `.ai/relay/CURRENT` 的虚构演练。外部宿主加载仍待实际环境确认。这次源码修订没有重写根目录 `snapshot.json`。新安装采用 v2 清单，可信 v1 Full 只在 Upgrade 转换。原 v1.9.6 管理器
拒绝 v2；保留对应完整包、管理器和原恢复材料。Upgrade、重复 Install、SetMode
不切换配置：明确要求切换时先保存证据、协调项目入口，再受保护卸载／安装。
Lite 项目配置和运行态在升级／卸载后仍保留；普通包文件继续拒绝漂移。私人 Lite
不自动 Adopt，未完成任务不自动迁移。既有入口文件基准显示 Lite 的 AGENTS.md
静态字节少 86.3%，不代表总上下文、token 或延迟减少。单工件任务／审查记录是协议设计，
不证明运行时遵从。第三期有界 S/M/H 与队列演练已有调用证据，结果和审查状态记录在
源码审查历史中。本次 context/feedback 改进另有一个 S 接续和一个正常 M 实施接受独立审查；
固定输入证据仅使用文本。这些证据不证明全宿主遵从或 token 节省。安装前核对对应完整包清单。

## 提供哪些功能

| 功能 | 帮助你完成什么 |
| --- | --- |
| 需求澄清与任务分流 | 从明确目标开始；有重要业务歧义时先澄清，再进入设计 |
| 按风险协作 | 按任务需要安排设计、实现、独立审查和验证 |
| 可接续的交接 | 通过已记录的范围、下一动作和证据，在另一 Agent 会话继续工作 |
| 四个 CE 方法 Skill | 代码审查（`ce-code-review`）、根因调试（`ce-debug`）、范围内简化（`ce-simplify-code`）及可复用经验沉淀（`ce-compound`） |
| 只读检查与经验检索 | 诊断安装状态、校验交接结构、搜索已记录的解决经验 |
| 受保护的包管理 | 安装、升级和卸载时检查文件归属，保护项目内容并报告冲突 |

例如，一项功能需求可以按下面的路径推进：

```text
提出需求 → 必要时澄清需求 → 必要时设计
        → 实现并检查 → 按要求独立审查
        → 交接剩余工作或附证据关闭
```

风险允许时，小任务由一个负责 Agent 连续处理。角色表示职责，示例中的每一步
无需单独开启会话。入口选择和交接方式详见[操作指南](payload/docs/ai-collaboration/operator-guide.zh-CN.md)。

## 如何协作

- 普通小任务由一个负责 Agent 连续处理。角色表示职责，不要求每个步骤新开对话。
- 每项任务使用一个主流程。安装默认 `optional`，存放工具包不会启动角色流程。
- 中风险工作需要独立代码审查；高风险工作按规则增加所需独立验证。
- 下一步只选 `continue`、`dispatch` 或 `close`。派发提供完整指令，下一位 Agent
  无需读取之前的聊天即可接续。新 Full 任务在正式 Agent 派发时默认采用跨平台人工接力：
  Agent 保存、回读并预期核对交接，在交接顶部增加人工转交提示引用块，说明下一角色、建议能力档位
  （C1–C5）与 Operator Command 所在位置，并结束本轮由操作者转交；不得通过子代理、CLI 或 API
  自行启动下一角色。若任务约束中明确授权跨角色自动推进且宿主支持，则按授权自动前进。同角色微步骤
  及已启动的可执行 `continue` 直接继续，不强制每步暂停。Lite 保留已批准队列默认顺序接续，
  支持在任务约束或项目配置中明确选择人工接力。
  当前角色须先准备并保存派发交接，再停止。真正等待负责人决定时，状态为 `awaiting-owner-decision`，
  `Human Action Required` 为 `awaiting-decision`，决定说明须描述同一项待决定事项。
- 责任角色在授权范围内围绕约定的可观察成果连续实施，在复核节点前执行直接相关的开发检查并聚合修复。
  明确区分开发检查、受控试用与最终验收：受控试用说明已支持范围与未验证事项，不自动视为通过，也不增加负责人审批门槛；
  触及真实设备、资金、生产数据或外部部署的危险路径须先修复、禁用或在获授权隔离条件下限制；H 级所需独立审查与修复后独立验证不能被跳过。
- 针对同一未完成的映射验收，连续两轮实际修复与独立复核后若仍计划开展下一次正式修复或复核，责任角色在进入下一轮前在既有记录内简短整理
  已确认改善、剩余阻碍及最小聚合修复与证据计划。整理不构成 verdict，不递增 Review round，不改写审查历史，也不增加默认审查上限或自动停工；
  一旦记录，在发生两次新的实际往返前不重复触发；与停滞分析重叠时合并满足；有限授权上限与人工接力保持适用。
- 缺陷分流区分阻断缺陷、未验证缺口与可延后建议：真实风险（安全、身份、并发、数据、资金、业务契约）不得降级或假称通过。
  无显式提前或立即独立复核要求的项目机械格式修正与相关修复及后续检查合并，不单独制造正式往返。改动影响输入或覆盖行为时使旧证据失效，未受影响的相符证据继续复用。
- 目标型指令（如“实现某功能”）授权在范围内实现成果，但不跳过明确要求的独立审查、规则规定的独立复核或人工接力。
  当显式指定单角色执行时，该角色完成授权工作后停止，不自动执行下一角色；向后继角色派发时准备并保存交接并附人工转交提示，保留干净关闭与负责人等待路径。
- 归档前完整审查覆盖全部授权验收、最终差异、兼容性、证据对应、文档及交付隐私，一次聚合发现。
  换名继续同一未完成验收保留累计计数，不重置额度；到限或关闭后授权的单次审查不授予新的修复循环。
  证据须对应声称的入口与结果（不足记未验证）。聚焦复核复用未变输入的相符证据；共享契约变化或
  证据失效时沿影响扩大检查。审查产物遵守交付隐私，有界归档核对聚焦规范同步与完整性，通过即结束。
- 交接中的 `Human Action Required` 直观显示当前是否需要人类操作；远期环境预告
  无需当前行动或回复。在人工接力派发下字段为 `none`，表示无业务决定或环境阻塞，不排除人工转交
  派发指令；旧机器消费者可能误读，顶部提示与回复明确说明转交操作。非共享工作区采用最小资料与响应
  交接指纹核对，更换平台或模型标签不构成独立审查。可执行的 `continue` 附自包含接续指令；有能力的活跃 Agent
  应在已有授权内直接继续，自行选择本地 CLI 或 IDE 宿主。执行器结束单次运行
  不代表环境阻塞。工具包提供接续规范，不会自动唤醒进程；详见
  [自主接续规则](payload/docs/ai-collaboration/handoff-schema.md#autonomous-continuation)。
- 恢复过期交接时只读取索引链接的审查记录，或 live 交接（含 Next output files）与当前任务点名的结果或响应路径；新容器须有真实 SHA256 指纹，只有旧版索引链接审查记录与旧版响应交接可省略。一个批次最多恢复一个待应用转移，任何冲突都会阻止恢复。比较动作段落后才判定为已应用。接管可执行 continue 时会递增 `State revision`。计划结束同一角色的会话也是交接边界；长检查可保留一个外置日志检查点，并说明检查尚未通过。
- 块外的项目自有历史声明在项目内协调；安装或升级包不会改写这些内容。
- Agent 派发须在交接 `Current Status` 下给出一行能力建议（`Recommended capability
  tier: C1`–`C5`），仅供为下一项工作选择模型与推理强度时参考；详见
  [能力档位说明](payload/docs/ai-collaboration/handoff-schema.md#capability-tier-guidance)。
  它不是阻塞条件，也不代表模型资格认证；旧交接缺少该行仍有效。
- 环境不可用或真实入口未验证时记为缺口并附恢复条件，不作为实施者的低分依据；环境、输入及相关代码或配置未变化时不重复派发已记录的依赖验证；相关变化先触发就绪核对，模拟结果不能替代真实入口。工具、模型与推理强度仍由你选择。
- 参考复用仅限同一会话中已读且已知未变的资料；新 Agent、上下文缺失、输入变化或规则疑问时须重新读取。
- 实施或修复交付的独立审查默认在既有审查记录中附一行建议性 1–5 分（或 `not scored`），最终回复简短复述；它不改变验收、路由或审查计数。
- 进展以既有交接区块中的可观察成果、证据与剩余工作表示。粗略规模与人工投入均为可选，
  不作为路由门槛，也不是完成百分比。
- 检查覆盖实际受影响的行为。结构检查成功不代表业务正确或宿主接入有效。
- 真实交接边界会落盘、回读，并按已决定的批次、动作、下一角色和审查计数做预期核对。
  只读子代理结果由仍活跃的可写 Agent 直接发布或先落盘，并在回复中说明发现；若没有获准写入者，则保留完整响应交接。
  恢复时按指纹匹配，不重新计数审查结论。这些检查不唤醒进程，也不证明真实性；
  详见[预期状态校验](payload/docs/ai-collaboration/handoff-schema.md#expected-state-validation)。
- 普通 `accepted` 关闭须对**最终**交接输入完成结构校验，并将命令、退出码、
  诊断与输入对应关系记录在被检交接之外；详见
  [关闭校验依据](payload/docs/ai-collaboration/handoff-schema.md#accepted-closure-validation)。
  源码仓库的后续事项（例如延后的演示样例、试用与路线图）在 GitHub 的
  [OpenSpec 导航](https://github.com/calvinfungcn/engrelay/blob/main/openspec/README.zh-CN.md)
  维护，安装导出包内不含该导航。

角色流程以 OpenSpec 为需求和任务权威。安装包不会安装或初始化 OpenSpec，
也不会串联另一套编排器。详见[完整角色规则](payload/docs/ai-collaboration/README.md)。

## 安装或升级

使用可信完整包，放在业务项目以外的独立目录。先备份目标项目规则，读取其
现有 Agent 指令。新项目示例：

从发行页面下载 `engrelay-2.6.0.zip`，解压后进入 `engrelay-2.6.0` 目录执行命令。
保留完整包原样；额外工具文件或字节修改会使它与清单不匹配。仓库源码仅在
实际文件集合和字节与 `snapshot.json` 完全一致时，也可作为安装源。

```powershell
$engrelayProject = 'E:\Projects\your-project'
& .\scripts\manage.ps1 -Action CheckVersion -ProjectRoot $engrelayProject
# 默认 SkillTarget 为 none：只安装规范 Skill（在目标项目内直接读取）。
& .\scripts\manage.ps1 -Action Install -ProjectRoot $engrelayProject -WorkflowMode optional
# Codex 新安装需要宿主发现副本时，首次 Install 显式选择一个目标，例如：
# & .\scripts\manage.ps1 -Action Install -ProjectRoot $engrelayProject -SkillTarget agents -WorkflowMode optional
& .\scripts\manage.ps1 -Action Status -ProjectRoot $engrelayProject
& .\payload\docs\ai-collaboration\scripts\doctor.ps1 -WorkspaceRoot $engrelayProject -PackageRoot $PWD.Path
```

首次 Install 成功后，管理器仍在 PowerShell 成功流输出原有成功行，并在信息流
追加简短指引（所选目标、规范读取路径，以及适用时的发现目录）。宿主是否加载
仍须在实际会话中确认。若只需隐藏指引，可在 Install 调用中使用 `6>$null` 重定向
第 6 路输出；合并流或捕获原生进程屏幕文本时可能包含附加行。

已有有效受管清单时使用官方 `Upgrade`。只有无清单且匹配已知旧布局时，才先
`Adopt -Preview`、再 `Adopt`。冲突会报告具体路径；保留本地修改，解决后再重试。
管理器没有强制覆盖模式。下面的命令覆盖常用操作。

脚本面向 Windows 上的 Windows PowerShell 5.1 和 PowerShell 7。
未声称验证其他系统的安装。执行策略受限时使用组织允许的运行方式；工具包
不会更改全局执行策略。

### 升级、接管或卸载

在可信包根目录执行，使用上面的目标变量：

```powershell
# 已有有效受管安装
& .\scripts\manage.ps1 -Action Upgrade -ProjectRoot $engrelayProject

# 无清单，且匹配已知旧布局；Preview 只读
& .\scripts\manage.ps1 -Action Adopt -Preview -ProjectRoot $engrelayProject -WorkflowMode optional
& .\scripts\manage.ps1 -Action Adopt -ProjectRoot $engrelayProject -WorkflowMode optional

# 仅撤销本包新增且未改动的内容
& .\scripts\manage.ps1 -Action Uninstall -ProjectRoot $engrelayProject
```

这些是不同的处理方式，不要全部依次运行。升级保留模式、SkillTarget、原始
备份、项目规则、OpenSpec、审查、经验与 `.ai` 证据。卸载保留项目内容和管理
块外后续编辑。`.ai-collaboration-install/` 中的恢复资料须保留并排除公开 Git。
不删除无效清单来强行安装或接管；先协调具体冲突。计划回退时保留可信旧包。

对 **v2**，可选参数 `-StopHookTarget` 会部署无 Python venv 依赖的 `docs/engrelay/scripts/stop-hook.ps1`，并安全合并受管条目至 `.codex/hooks.json`、`.agents/hooks.json`（具名键 `engrelay-stop`，引用 `../docs/engrelay/scripts/stop-hook.ps1`）及独立文件 `.grok/hooks/engrelay-stop.json`。默认 `none`；`full`/`lite` 拒绝非 `none`。豁免早退拦截的 `Checkpoint` 须使用封闭结构化前缀（`Trigger: user_pause` 或非空 `Trigger: host_hard_limit: <signal>`，支持 `:` 或 `|` 分隔）。用户自定义 Hook 在 `Install`、`Upgrade`、`SetMode`、`Uninstall` 全周期保留；变更目标组合须先受保护 `Uninstall` 再重装。受管条目固定绑定 Windows `powershell`（直接改写受管条目或文件会触发 `manage.ps1`/`doctor.ps1` 归属漂移）；非 Windows 环境请保持 `-StopHookTarget none`，如需使用请手动配置非受管 `pwsh` Hook（缺解释器时按各宿主规范 fail-open）。首次宿主信任（Codex TUI 信任、Grok `--trust`/`/hooks-trust`、Agy 运行时加载）须在真实会话确认。EngRelay 不会自动修改 `.codex/config.toml`、系统/用户级 `ExecutionPolicy`，也不内置特定宿主版本的 `apply_patch.ps1` 绕过脚本。

`doctor.ps1` 保持严格零写入，核验已托管 Hook 条目完整性（忽略用户在 `hooks.json` 其他位置新增的 Hook），并在 `SkillTarget=none` 或 Windows `ExecutionPolicy` 受限（`Restricted`/`AllSigned`）时输出中性非阻塞提示。静态检查不代表宿主信任授权或实际加载。

`CheckVersion` 仅与指定本地包比较，不搜索网上最新版本。`doctor` 只读，不启动
应用、宿主或安装器；exit0 时仍须阅读警告和未知的宿主加载结果。

### 模式与 Skill 副本

| 模式 | 行为 |
| --- | --- |
| `optional` | 新安装默认；当前任务明确选择时启动流程 |
| `default` | 项目默认使用；当前任务可明确选择其他流程 |
| `disabled` | 保留资料，使用前须明确重新启用 |

```powershell
& .\scripts\manage.ps1 -Action SetMode -ProjectRoot $engrelayProject -WorkflowMode optional
```

默认安装规范 Skill，不部署本包管理的宿主发现副本（`none`）。在默认 **v2** 安装中，直接读取
`docs/engrelay/skills/engrelay/SKILL.md`（配合 `docs/engrelay/RULES.md`）；在显式安装的
`-WorkflowProfile full` 项目中，直接读取 `docs/ai-collaboration/skills/ai-collab-start/SKILL.md`
等规范 Skill。两者都是有效安装，不必为使用流程而重装。

仅在**首次** Install 需要发现副本时，显式传入一个 `-SkillTarget`。Codex 新安装
优先使用 `-SkillTarget agents`（`.agents/skills`）；`-SkillTarget codex` 保留
`.codex/skills` 兼容路径。其他值：`claude`、`cursor`、`opencode`、`antigravity`、
`gemini`、`iflow`、`qwen`。`v2` 仅复制统一 `engrelay` Skill，`full` 复制七个
`full` Skill，`lite` 仅允许 `SkillTarget=none`。重复 Install 与 Upgrade 不会追加或切换目标；确需调整
须走官方卸载/重装，管理器不会自动迁移或删除你手工维护的副本。不覆盖无关同名
Skill，不运行继承的全目标安装器。文件放入发现目录不等于宿主已加载。

## 首次交接试用（Full 配置）

源码仓库在 `examples/handoff-demo/` 提供一个固定的、仅限源码的样例。它不在安装包中，也不在
GitHub 自动生成的源码 ZIP 中，因此请使用包含它的提交的 Git 检出。按[快速上手](docs/quickstart.zh-CN.md)
显式使用 `-WorkflowProfile full` 完成三目录划分与会话 A 到会话 B 的步骤。样例源码提交
`304aa95702f106da262bcc741576293dfbeddc8d` 已从 GitHub 取得，八个 fixture 文件已核对；
这不证明宿主加载或外部十分钟目标。

## 对 Agent 说什么

### 默认 v2 流程（`plan` / `do` / `review` + 变更级审查）

完整用法、实战剧本与命令链流程图见 [EngRelay v2](payload/docs/ai-collaboration/v2/README.zh-CN.md)
（[English](payload/docs/ai-collaboration/v2/README.md)）。在 Antigravity / Cursor / Claude 用 `/engrelay ...`，在 Codex CLI 用 `$engrelay ...`（无宿主副本时要求直接读取 `docs/engrelay/RULES.md` 与 `docs/engrelay/skills/engrelay/SKILL.md`）：

| 命令 | 阶段与角色 | 典型用途 |
| --- | --- | --- |
| `review proposal [<change-id>]` | 提案独立评审 | `plan` 前独立审查提案（含有限可验证性检查）→ `.ai/relay/<id>/review-proposal.md` |
| `fix proposal [<change-id>]` | 提案修订反馈 | 只修订 `openspec/changes/<id>/*` 并追加反馈 |
| `plan <change-id>` | 拆包编排 | 拆 2–5 个粗粒 WP（`100%` 占比 + `flowchart LR` 拓扑图） |
| `triage [<change-id>] [target: proposal\|change\|<WP-XX>]` | 异常分诊接管 | `design` / 不收敛阻塞两阶段 Orchestrator 接管（强制 `target:` 前缀；阶段 1 只读 `Triage-ID` 方案 A/B；阶段 2 获确认后修订 OpenSpec 与已有看板，授单次跨车道修复+复验，不改产品码） |
| `do [<change-id>] <WP-XX>` | 实施 / 修复 | 连续开发、存 ≤15 行断点换平台，或修复已记录 `BLOCKER` |
| `review [<change-id>] <WP-XX>` | WP 独立审查 | `M`/`H` 独立评审及修复后验证（`product\|design\|harness` 分诊；只读业务代码） |
| `review change [<change-id>]` | 整单变更验收 | 归档前/连续直出后整单验收 → `.ai/relay/<id>/review-change.md` |
| `fix change [<change-id>]` | 整单缺陷修复 | 修复已确认缺陷、跑针对性验证并追加反馈（不自动提交/归档） |
| `finish [<change-id>] [scope: <selector>]` | 整单收口 / 无 `plan` 直出 | 完成剩余任务与跨 WP 联调缺陷，或无 `board.md` 直接实施 → `.ai/relay/<id>/finish.md`；聚焦必须带 `scope:` 前缀（禁用裸 `WP-` 简写） |

常用技巧：
- 跨会话推荐卡固定携带 `<change-id>`（`do <change-id> WP-01`、`review <change-id> WP-01`）；单行 `.ai/relay/CURRENT` 有效时可省略提案名简写。
- **空门禁直关**：`Risk=S` 且无显式审查要求时，无论难度 `C1–C5`，单平台自测通过即直关 `[x] done`。
- **可核验断点**：直接说`保存 WP-02 断点`（或在宿主返回硬限制信号时停机，并在断点中引用该信号）。Agent 不得主观自判上下文或额度耗尽。切平台执行 `do <change-id> WP-02` 续跑，且不触发审查。
- **粗粒度里程碑与验收收口**。单仓内强耦合的多层实现可合为一个 `L / 可断点` 工作包。连续实施后，另开独立会话执行 `review change <change-id>`。审查通过时，审查员直接闭合已覆盖的验收项。如果无法写入清单或看板，再用 `finish` 同步与当前输入匹配的结论（§7.3）。
- **按需沉淀经验**：无需特殊命令，直接让 Agent 把根因与验证方法写入 `docs/solutions/<主题>.md`，后续 `plan` 会自动检索。
- **聚焦范围与 Fail-Closed 解析**：`finish <change-id> scope: <selector>` 只推进某一子范围（绝不强刷 `100%`）；不带 `scope:` 的裸标识一律只按 `<change-id>` 解析且活动锚点优先，未知标识零写入停机（含 `CURRENT`）并输出 `Command: Wait`。
- **`Checkpoint` 与 `Wait` 边界**：`Checkpoint` 仅用于用户显式暂停或断点中记录的宿主硬限制信号，续跑用 `do`/`finish` 且不触发审查。同仓契约夹具适配留在当前 WP。已 `[x] done` 上游的真生产缺陷路由到 `finish <change-id>`。任意 `Command: Wait` 都在推荐卡前列出 1–3 个带编号的可操作选项，且 `Gate` 写明唯一卡点，严禁回吐自指 `finish`/`do` 空转。
- **`failure_class: design` 与 Orchestrator `triage`**：每个 `BLOCKER` 须写明有限、可客观核验的通过条件。`review proposal` 首轮拦截无边界自由文本/黑名单正则规则。WP、提案与变更审查凡遇 `design`（首轮不可验证/无法闭合或二轮/同签名熔断）一律优先路由唯一 `Command: triage <change-id> target: <WP-XX|proposal|change>`。`triage` 阶段 1 只读输出含 `Triage-ID` 的 `## Triage` 方案 A/B 并 `Wait`；阶段 2 仅在匹配最新 `Triage-ID` 确认后修订 OpenSpec（更新已有 `board.md` 而不为直出 `finish` 强建看板，绝不改产品码），保留历史并授单次跨车道修复+复验预算。普通 `(a)` 严禁替代 `design` 确认或 `harness` 环境核验；`stop-hook.ps1` 放行 `Command: triage` 交接并忽略 `triage` 回合。

两种审查均写入各自的报告，并可更新活动指针。仅 `review change PASS` 还会勾选完全满足的任务、刷新看板，并在变更明确要求时同步 `docs/reviews/<change-id>/` 的索引与轮次（范围、输入、结论、验证摘要、证据引用和未决项），再按剩余事项选择 `none`、`Wait` 或限定范围的 `finish`。审查员不得修改产品、测试、配置、提案、设计或规范。`fix proposal` 只修订 `openspec/changes/<change-id>/*`；`fix change` 修复确认的缺陷并运行针对性检查，不自动提交、归档或发版。缺少报告、已 `PASS` 或未获授权的阻塞时，修复会被拒绝且零写入。

### Full 配置入口（`-WorkflowProfile full`）

Full 人类指南：[快速上手](docs/quickstart.zh-CN.md)
（[English](docs/quickstart.md)）、
[操作指南](payload/docs/ai-collaboration/operator-guide.zh-CN.md)
（[English](payload/docs/ai-collaboration/operator-guide.md)）、
[项目采用](payload/docs/ai-collaboration/project-adoption.zh-CN.md)、
[宿主能力](payload/docs/ai-collaboration/host-capabilities.zh-CN.md)。
贡献、开发、变更、许可与 OpenSpec 导航在仓库根目录及 `docs/`、`openspec/` 下有配对中文版。Agent 契约仍为英文-only。

**推荐（Full）— 开始任务**（`ai-collab-start`）：

```text
使用 ai-collab-start：实施已确认的订单导出需求。
本任务采用 EngRelay，使用中文交流。
```

目标明确时按风险分流，不插入固定需求阶段。重要业务歧义在同一会话执行与 requirements 相同的条件分析师契约，无需再单独调用 `ai-collab-requirements`。业务已明确的技术问题交给首席设计师。

**可选 — 先谈需求**（`ai-collab-requirements`）：

```text
使用 ai-collab-requirements：我想增加订单导出功能。
先和我确定需求，使用中文交流。
```

**接续已有任务**（`ai-collab-continue`）：

批次关闭后的答复说明有证据的结果、剩余或未知范围、无下一角色及一条适用下一步。
明确且已获授权的后续工作在同会话经既有 Task Intake 处理，保留旧关闭和累计审查额度；
仅说“继续”只在已记录持续授权且唯一就绪、无歧义的父提案待办时接续该项；否则列出候选，不自动选择。按实际路由读规则，同会话仅复用已读且已知未变的参考。
Lite 保留自身批准队列：就绪项继续，否则说明待批准／依赖及 Lite 下一步，不调用 Full Skill。
设计角色结束后，Full 要么把本批仍映射的实施派发给下一角色，要么仅凭有依据的独立设计交付关闭该设计批次，
并给出父级剩余范围与一条可复制请求。详见[设计到实施接力](payload/docs/ai-collaboration/README.md#design-to-implementation-relay)。

范围来源保持最小：说明你希望的整体结果，以及本轮是设计、规划、估算还是实施。Agent 会分开记录整体目标、
当前角色与你实际给出的授权。仅设计的一轮不会撤销更早的实施授权，缺少命令也不等于禁止
（[任务范围依据](payload/docs/ai-collaboration/README.md#task-scope-evidence)）。

```text
使用 ai-collab-continue：接续最新、已获授权的 handoff。
```

在显式安装的 `-WorkflowProfile full` 项目中，若宿主未发现 Skill，可以要求 Agent 直接读取目标项目内的
`docs/ai-collaboration/skills/<name>/SKILL.md`。发现 Skill、读取资料或存在 `.ai/`
本身不会启动协作流程。

对 **Full**（`-WorkflowProfile full`），保留七个规范名称：上述三个入口，以及 `ce-code-review`、`ce-debug`、
`ce-simplify-code`、`ce-compound`。CE Skill 是角色内的具体方法，不增加另一套
生命周期（默认 **v2** 仅部署 `docs/engrelay/skills/engrelay/SKILL.md`）。

## 审查额度与成本

当前批次的设计、代码、验证和裁定 verdict 累计计算并保留以便追溯；计数本身不阻断正常工作。
遇到有限追加授权的上限时，或同一发现连续无进展且经一次范围内技术分析后仍需授权、业务或风险取舍、超预期成本或无法继续时，负责 Agent 应说明原因、可行选项、成本和推荐理由，
交由任务负责人决定；不能单方面中止项目。继续循环须取得适用的有限追加授权，
详见[审查额度规则](payload/docs/ai-collaboration/README.md#review-round-circuit-breaker)。
换角色、改名或改写文案不重置计数。

检查覆盖实际受影响行为，输入匹配才复用旧证据。大投入低收益或成本明显超预期
时，先说明收益、投入与未知、较小方案和建议，由负责人选择。
测试全绿不能掩盖实际行为或证据缺陷。

## 旧 ai-collaboration 用户

EngRelay 是原 `ai-collaboration` 的公开品牌。为兼容升级，包保留
`docs/ai-collaboration/`、`.ai-collaboration-install/`、管理块标记、角色锚点、
机器字段和七个 Skill 的名称。明确选择 EngRelay 即选择同一协作流程。
使用官方 Upgrade，不手工删除清单或改名已安装的路径。

## 包内内容与边界

| 路径 | 用途 |
| --- | --- |
| `payload/` | 可部署角色规则、模板、Skill、示例和只读工具 |
| `agent-rules.md` | 插入目标项目受管入口的激活与流程规则 |
| `scripts/manage.ps1` | 官方安装、接管、状态、版本、升级、模式和卸载命令 |
| `scripts/supported-layouts.json` | 已知旧布局的精确指纹及允许的变更 |
| `snapshot.json` | 包版本、文件大小和 SHA256 清单 |
| `README.md`、`README.zh-CN.md` | 英文、简体中文概览与使用说明 |

工具包不提供后台调度、定时模型切换、业务部署或自动提交，也不能保证宿主
遵守指令。SHA256 可检查字节漂移，不是发布者的数字签名。

## 贡献与许可

阅读[贡献指南](CONTRIBUTING.zh-CN.md)，说明可观察行为、最小修改和相关证据。
贡献中保留公共示例，排除私人项目数据和运行中的 handoff。

日常开发使用本仓库的独立克隆，先读[开发维护指南](docs/development.zh-CN.md)。需求和
任务在 OpenSpec 中维护，安装检查使用干净导出的完整包。下载的发行包保留原样，
不使用混有开发工具与运行态的工作目录作为安装源。

EngRelay 自有内容采用 [MIT 许可证](LICENSE)。第三方通知仍然适用，详见
[第三方声明](THIRD-PARTY-NOTICES.zh-CN.md)。四个 CE 方法 Skill 选择性改编自
[Compound Engineering](https://github.com/EveryInc/compound-engineering-plugin)，保留 Every 的版权与 MIT 声明。
对 [Superpowers](https://github.com/obra/superpowers) 的引用涉及方法及与单独安装的本机工具共存；
公开包未捆绑它，也不要求预先安装。EngRelay 是独立项目，不声称与这两个上游项目存在隶属或背书关系。
OmO 的借鉴记录是机制层面的
独立表述；本许可证不改变 OmO 自身受限文本或代码的授权。
