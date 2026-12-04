# Proposal: refine-v2-plan-granularity-and-guide

## Why

在 EngRelay v2（`2.1.0` 基线）实际推进多阶段复杂 OpenSpec 变更时，暴露出三项影响执行效率与上手清晰度的问题：
1. `plan` 容易按代码技术分层把同一仓库内强耦合的模块横切为 10 个以上的串行 `M`/`H` WP，使审查成本与修复往返倍增，削弱了“用 `Checkpoint` 换平台连续写完再统一审”的初衷，甚至迫使用户中断 WP 流程改为整单直出。
2. `board.md` 缺少整数工作量占比（合计 `100%`）与依赖拓扑/状态图（`mermaid flowchart LR`），导致进度估算不直观、过度串行拆包难以及时自查暴露。
3. 双语人类指南（`payload/docs/ai-collaboration/v2/README*.md` 与根目录 `README*.md`）缺少完整命令速查表、场景剧本（如 Risk `S` 直关、额度告急存断点换平台不触发审查、收尾按需沉淀 `docs/solutions/`）及直观的命令链流程图。

## What Changes

- **粗粒度里程碑拆包与 `L` 边界统一**：明确 `plan` 默认切分为 **2–5 个里程碑级 WP**（通常不超过 6 个）；将 `L` 明确定义为“单仓内聚且可独立有界审查的里程碑体量上限”（`可断点` 允许通过 `<= 15` 行 `Checkpoint` 跨多个额度窗口接力完结，不必为此拆出局部串行 `H` 碎包）；跨仓、多可独立交付阶段、可隔离低风险 `S` 子集或超出单一内聚里程碑且无法有界审查的 `> L` 巨型范围仍必须拆分（禁止改标 `L` 规避）。同时明确连续完成单仓内聚实现后走 `review change <change-id>` 遵循既有 §7.3 机制（报告保持只读、后续 WP 会话镜像 `PASS` 收口与刷进度），不弱化独立审查门禁。
- **`board.md` 增加工作量占比（合计 `100%`）**：在 WP 表格新增 `Weight` / `占比` 列（整数百分比且全部 WP 之和恒为 `100%`，建议按 `5%` 步长粗估），顶部记录 `进度估算：已完成 XX%`（仅累加 `[x] done` 的 WP 占比；每次关闭 WP、重规划或 §7.3 镜像 `PASS` 时同步重算/配平至 `100%`；不触发或改变任何审查门禁）。
- **`board.md` 增加极简依赖拓扑与状态图**：当 WP ≥ 3 或存在依赖边时，在 `## Work Packages` 下方附加 `mermaid flowchart LR` 图（节点标签用双引号包裹并带简短状态标记），声明 WP 表格 `Status` 与 `占比` 列为唯一权威，`do`/`review` 更新表格状态时顺带更新对应节点行与顶部进度。
- **双语人类指南与命令链流程图**：在不占用 150 行核心规则预算的前提下，同步更新 `v2` README 与根目录 README，补充 `/engrelay` 与 `$engrelay` 7 命令速查表、场景实战剧本（Risk `S` 自测直关、额度告急存断点续跑、粗粒里程碑 vs 整单 `review change`、按需写入 `docs/solutions/`）以及修正后的命令链 Mermaid 图（覆盖 Checkpoint 自循环、Risk `S` 循环、两轮 `[~] blocked` 熔断及可选 `review change`）。

## Capabilities

### New Capabilities

- （无新增能力；全部改进均属于既有 `engrelay-v2-relay` 跨平台接力能力的演进。）

### Modified Capabilities

- `engrelay-v2-relay`：强化 `plan` 粗粒度里程碑拆包与反串行碎包原则、引入 `board.md` `100%` 工作量占比（`Weight`）估算与只读权威的 `mermaid flowchart LR` 依赖状态图，并记录连续单仓实施配合 `review change` 的合法收口路径。

## Impact

- 预计修改范围：
  - 核心规则与模板：`payload/docs/ai-collaboration/v2/RULES.md`、`payload/docs/ai-collaboration/v2/skills/engrelay/SKILL.md`、`payload/docs/ai-collaboration/v2/templates/board.md`（保持 `RULES.md` + `SKILL.md` `<= 150` 行，预计约 `119–126 / 150`；`agent-rules.md` 维持 `10/18`）。
  - 双语人类指南：`payload/docs/ai-collaboration/v2/README.md`、`payload/docs/ai-collaboration/v2/README.zh-CN.md`、根目录 `README.md`、`README.zh-CN.md`、`CHANGELOG.md`、`CHANGELOG.zh-CN.md`。
  - 聚焦验证与演练：`scripts/test-v2-workflow.ps1`（PS 5.1 与 PS 7 双宿主通过）及 `%TEMP%` 虚构多阶段 `plan` 行为演练记录（`docs/reviews/refine-v2-plan-granularity-and-guide/`）。
- 兼容与非目标：
  - 保持 v2 10 文件固定投影不变，不修改 `scripts/manage.ps1`、`scripts/update-snapshot.ps1`、`doctor.ps1`、`workflow-profiles`、`full` 或 `lite`。
  - 不新增第 8 个内置经验沉淀命令，不弱化 `M`/`H` 独立性要求或两轮硬熔断，不擅自修改根目录 `snapshot.json` 或执行 Git 提交/发布。
