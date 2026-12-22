# Tasks

## 1. Core 协议收紧

- [x] 1.1 更新 `payload/docs/ai-collaboration/v2/RULES.md`、`payload/docs/ai-collaboration/v2/skills/engrelay/SKILL.md` 与 `payload/docs/ai-collaboration/v2/templates/wp.md`：完整保留既有摘要路径（`.ai/relay/<change-id>/wp-XX.md`）、状态报告、风险升高刷新门禁、禁 `DONE_WITH_CONCERNS` 自关及所有 `Wait` 路径附 1–3 个编号选项的义务；明确 `Checkpoint` 触发使用封闭结构化前缀 `Trigger: user_pause[: <note>]` 或 `Trigger: host_hard_limit: <signal>`（支持 `:` 或 `|` 分隔）；明确用户显式暂停与可核验宿主硬限制信号即使在首笔产品改动之前亦获豁免（写入 `<= 15` 行 `Checkpoint`，不触发审查）；无上述触发时同时禁止零产品改动写 `Checkpoint` 与“零产品改动 + 纯口头状态汇报 + 自指 `Command: do/finish`”；区分当前会话无法恢复的写工具/补丁脚本/只读或 Plan 模式/沙箱/执行策略阻塞（MUST 原样报告工具与错误摘要并输出 `Command: Wait` 及 1–3 个编号解阻选项）与已恢复的临时工具报错（MUST 继续本地实施）；核对 `RULES.md` + `SKILL.md` 合计行数 `<= 150` 行。

## 2. 统一 `stop-hook.ps1` 与三宿主适配

- [x] 2.1 新增无外部虚拟环境依赖、兼容 PowerShell 5.1/7 的 `payload/docs/ai-collaboration/v2/scripts/stop-hook.ps1`，实现 Codex CLI（`decision: "block"` / `stop_hook_active`）、Agy（`decision: "continue"` / `continuationActive` / 仅 `terminationReason == "NO_TOOL_CALL"` / 严格 protojson camelCase + `transcriptPath` 提取）与 Grok CLI（`decision: "block"` / `stop_hook_active` 与 `stopHookActive`）适配；解析显式 `$engrelay` / `/engrelay` `do` 与 `finish`（含 `scope: <selector>` 与后置说明）并按规范化 `(mode, change-id, targetOrScope)` 比较自指回环（放行 `finish A scope: section 3` → `Command: finish A` 等跨范围合法交接）；`Checkpoint` 触发校验采用严格封闭结构化 `Trigger:` 前缀白名单（仅接受 `user_pause` 及可选非占位说明，或附带非空非占位信号的 `host_hard_limit: <signal>`，支持 `:`/`|`，拒绝自由文本、否定句、主观估计、缺失行及空信号）；实现按严格四级优先级判定（已核验断点 `turn_id`/时间戳身份 > 本轮可检查 `Checkpoint` 内容写入 > 文件 `LastWriteTimeUtc` 兜底 > 不可核验严格 fail-open）的 `Checkpoint` 鲜度核验；对缺交接卡或无本轮合法断点的同目标/同范围自指回环最多拦截一次。
- [x] 2.2 在一次性测试夹具中验证 `stop-hook.ps1`：覆盖三种宿主格式拦截与二次守卫放行；覆盖结构化 `Trigger:` 前缀白名单（放行合法 `user_pause` / `host_hard_limit` 前缀含大小写、反引号与说明句，拦截 `do`/`finish` 下自由散文、带修饰语否定句、主观额度估计、错误前缀、缺失 `Trigger:` 行与空/占位 `host_hard_limit` 信号）；覆盖纯旧轮陈旧断点 + 新自指回环（拦截一次）、混合证据陈旧断点（`T2` 编辑目标文件标题/无关段落更新 `mtime` 并产生写入事件但最新 `Checkpoint` 仍载 `T1` 身份或本轮可检查写入未触及 `Checkpoint`，拦截一次）、本轮 `T2` 真实暂停/硬限制（含首笔改动前，放行）与鲜度不可核验/损坏 JSON 或 transcript（fail-open）；覆盖普通零改动调研回环（拦截）vs 首笔改动前真实暂停（放行）；覆盖 `finish A scope: section 3` → `Command: finish A` 及不同 `scope` 合法交接（放行）vs 同范围 `finish A scope: section 3` / 无聚焦 `finish A` 真回环（拦截）；覆盖合法出口（`Wait`/`review`/`none`/`BLOCKED`/`NEEDS_CONTEXT`）、普通正文提及已恢复工具报错但仍自指回环（拦截）及非 EngRelay 回合（放行），并如实记录未实机加载的宿主限制（此项仅为合成夹具证据，不替代独立 `H` 审查或实机验证）。

## 3. 管理器 `manage.ps1` 与 `doctor.ps1` 集成

- [x] 3.1 更新 `scripts/manage.ps1`：将 `scripts/stop-hook.ps1` 纳入 v2 基础部署集合；新增显式可选参数 `-StopHookTarget`（默认 `none`，支持 `codex`、`agy`、`grok` 组合及 `all`，`full`/`lite` 拒绝非 `none`）；保持未启用时 `deploymentFingerprint` 向后兼容；实现 `.codex/hooks.json` 与 `.agents/hooks.json`（具名键 `engrelay-stop`）的 `kind = 'hook-json'` 结构化安全合并、规范化条目哈希归属、损坏 JSON/冲突拒绝、升级保留用户自定义 Hook、卸载精确剥离及 `.grok/hooks/engrelay-stop.json` 独立受管文件保护，并拒绝在已激活安装上静默变更 `-StopHookTarget`。
- [x] 3.2 增强 `payload/docs/ai-collaboration/v2/scripts/doctor.ps1`（严格零写入）：校验已托管 Hook 文件及 JSON 合并条目完整性（容忍用户额外新增的其他 Hook，缺损/篡改/损坏 JSON 返回非零退出码）；在 Windows 探测 `Get-ExecutionPolicy` 对 `Restricted`/`AllSigned` 及 `SkillTarget=none` 输出中性非阻塞提示，并注明静态检查不代表宿主信任授权或实际加载。

## 4. 回归测试、实质文档修订与临时暂存包核验

- [x] 4.1 扩展 `scripts/test-v2-workflow.ps1`，在一次性夹具目录中覆盖 `-StopHookTarget` 空目录安装、与用户既有 `hooks.json` 合并、损坏 JSON/冲突拒绝、`Upgrade`/`SetMode` 保留用户新增 Hook、`Uninstall` 精确删留、变更目标拒绝、`full`/`lite` 拒绝及 `doctor.ps1` Hook 校验与零写入；在 Windows PowerShell 5.1（及本机可用时的 PowerShell 7）执行并记录实际通过结果与缺失运行时限制（仅为本机夹具自测证据，与独立 `H` 审查和实机宿主加载分离记录）。
- [x] 4.2 实质文档修订：同步根目录 `README.md` / `README.zh-CN.md` 与 `payload/docs/ai-collaboration/v2/README.md` / `README.zh-CN.md`，说明 `-StopHookTarget` 用法、三种宿主路径与首次信任提示（Codex TUI、Grok `--trust`/`/hooks-trust`、Agy `.agents/hooks.json`）、结构化 `Checkpoint` `Trigger:` 前缀（`user_pause` / `host_hard_limit: <signal>`）、非 Windows 需 `pwsh` 提示以及明确边界（不自动修改 `config.toml`、系统执行策略或内置宿主补丁脚本）；按实质文档修订门禁独立评估，不以夹具测试通过代替。
- [x] 4.3 在一次性完整包副本中纳入当前工作树包文件（含未提交修改），按发布排除规则核对开发文件未入包，仅在副本内生成临时快照并验证清单、大小、哈希及 `scripts/test-v2-workflow.ps1` 全部通过（仅作本机暂存结构/哈希/夹具证据；禁止改写根 `snapshot.json`、提交、归档或发布）。

## 5. 独立 H 级审查与修复后独立验证

- [x] 5.1 由独立会话执行本变更的 `H` 级代码审查及（若存在 `BLOCKER` 修复）修复后独立验证，覆盖核心规则、Hook 鲜度与范围判定、`manage.ps1` 归属保护及 `4.2` 实质文档修订，结果与 `2.2` / `4.1` / `4.3` 夹具自测证据分离记录；本变更不默认要求创建 `docs/reviews/harden-v2-anti-early-stop-and-host-hooks/` 正式评审归档（若负责人另行明确要求，则按 RULES §7.2 单独核对并同步回读）。任何含多子项或依赖独立门禁的任务仅在全部组成与对应验证均通过后方可勾选。

## Workflow follow-up

- 可选实机宿主证据（独立外部验收）：若需对真实宿主（Codex CLI / Agy / Grok CLI）补充实机 Hook 触发、首次信任授权与实际加载验证，作为单独外部实机验收记录补充，不得以合成夹具结果冒充实机加载证明。
- 实施完成并通过 `5.1` 独立 `H` 审查与修复后独立验证后，由负责人决定是否提交、归档本变更并按 `docs/development.md` 使用 `git archive HEAD` 导出干净暂存包发布下一版本。
