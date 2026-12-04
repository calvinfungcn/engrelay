# Tasks

## 1. 核心契约、统一 Skill 与看板模板（payload/docs/ai-collaboration/v2/）

- [x] 1.1 更新 `payload/docs/ai-collaboration/v2/RULES.md` 与 `payload/docs/ai-collaboration/v2/skills/engrelay/SKILL.md`：在 `plan`、`do`、`review` 规则中明确 `L` 为单仓内聚可独立审查里程碑上限（建议 2–5 个 WP；`可断点` 可靠 Checkpoint 跨多额度窗口续跑而不横切为串行局部 `H` 碎包；跨仓、多阶段、可隔离 `S` 子集或无法有界审查的 `> L` 范围仍必拆且严禁改标 `L` 规避），允许单仓连续实现配合 §7.3 只读 `review change <change-id>` 镜像收口；引入 `Weight` / `占比` 列（整数百分比总和 `100%`，建议 `5%` 步长，仅累加 `[x] done` WP，重规划时重新配平且不影响审查门禁）；规定 WP ≥ 3 或存在依赖时在 `board.md` 输出双引号节点标签的极简 `mermaid flowchart LR` 依赖状态图（关闭 WP 或 §7.3 镜像时一并更新表格 `Status`、节点行与顶部进度，且以表格 `Status`/`占比` 为唯一权威）；验证：`RULES.md` + `engrelay/SKILL.md` 合计逻辑行数 ≤ 150，`agent-rules.md` 保持 ≤ 18 行，全部为 100% 原创 MIT 文本且保留 `v2/` 10 文件固定投影不变。
- [x] 1.2 更新 `payload/docs/ai-collaboration/v2/templates/board.md`，新增顶部 `进度估算` 占位行、WP 表 `占比`（`Weight`）列（示例合计 `100%`），以及在 `## Work Packages` 下方补充带双引号标签的虚构 `mermaid flowchart LR` 依赖状态图示例；验证模板全部使用虚构内容且无私人项目名称、路径或 Mermaid 语法错误。

## 2. 双语人类指南与命令链流程图（README & CHANGELOG）

- [x] 2.1 更新 `payload/docs/ai-collaboration/v2/README.md`、`payload/docs/ai-collaboration/v2/README.zh-CN.md`、根目录 `README.md`、`README.zh-CN.md` 与 `CHANGELOG.md`、`CHANGELOG.zh-CN.md`，补全 `/engrelay` 与 `$engrelay` 7 命令速查表、实用场景剧本（空门禁 Risk `S` 单平台直关、额度告急存 `<= 15` 行断点换平台不触发审查、粗粒里程碑 vs 整单 `review change` 取舍、按需用自然语言沉淀至 `docs/solutions/`）及修正后的命令链 Mermaid 流程图（含 Checkpoint 自循环、Risk `S` 空门禁续做、两轮 `[~] blocked` 熔断及可选 `review change`）；验证双语版本内容对齐、交叉链接有效且所有 Mermaid 代码块语法正确。

## 3. 聚焦回归校验与虚构 `plan` 演练

- [x] 3.1 在 `%TEMP%` 基于 `git archive HEAD` 叠加工作树包文件构建一次性完整 staging 包并运行 staging `scripts/update-snapshot.ps1 -ForRelease`，分别用 Windows PowerShell 5.1 与 PowerShell 7 运行 `scripts/test-v2-workflow.ps1`，确认 `RULES.md + SKILL.md <= 150` 行、安装/`doctor.ps1`/保留/`CURRENT` 等全量通过后清理 `%TEMP%`（不改动根目录 `snapshot.json`）。
- [x] 3.2 在 `%TEMP%` 一次性虚构多阶段 OpenSpec 变更夹具仓库上执行并记录行为演练（记录到 `docs/reviews/refine-v2-plan-granularity-and-guide/`，演练后清理 `%TEMP%`），验证：(a) 同时覆盖 `B1` 两侧边界：跨仓及可独立交付多阶段（及超过 `L` 边界的混合范围）必须拆分为独立里程碑 WP（严禁改标为 `L` 规避），而单仓强耦合多技术层范围归并为 1 个 `L / 可断点` 里程碑 WP（整体共 2–5 个 WP，无长串行局部 `H` 碎包）；(b) `board.md` 占比列按整数（建议 `5%` 步长）严格相加等于 `100%`，记录 WP 关闭前后的实际顶部百分比变化（例如 `0% → XX%`，且 `[~] in_progress` 不计入），并完成一次拆分/合并重配平至 `100%` 且不改变风险门禁；(c) `mermaid flowchart LR` 使用双引号节点标签并随 `do`/`review` 状态流转同步更新且以表格 `Status` 为准；(d) 演练“用户选择连续实施单仓实现 → 独立 `review change <change-id>`（核对 `H` 独立验证、已有 `BLOCKER`/累计轮次继承且 `review change` 对 `board.md`/`tasks.md` 零写入）→ 后续 WP 会话按 §7.3 将 `PASS` 镜像写入 `board.md`（同步刷 `Status`、节点与顶部进度）并勾选 `tasks.md`”闭环；保持不安装进源码仓、不执行未授权 Git 提交、归档或发布。

## Workflow follow-up

- 实施与审查通过后，如需正式归档与发版，按 `docs/development.md` 的干净导出流程更新发行快照并另行由用户授权执行归档、提交与发布。
