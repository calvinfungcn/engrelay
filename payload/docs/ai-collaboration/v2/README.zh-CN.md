# EngRelay v2

[English](README.md) · [规则](RULES.md) · [Skill](skills/engrelay/SKILL.md)

EngRelay v2 是面向 OpenSpec 变更与多平台小额度订阅的极简跨平台接力配置。它以正交风险门禁（`S|M|H`）、难度×体量×占比（`C1–C5` × `XS|S|M|L` × `100%`）、≤15 行无仪式断点和两轮硬断路器，替代繁琐的角色流转与逐次校验脚本。

## 安装

在目标项目之外的完整可信包目录中执行：

```powershell
& ./scripts/manage.ps1 -Action Install -ProjectRoot $project
# 如需同时复制单一宿主 Skill：
& ./scripts/manage.ps1 -Action Install -ProjectRoot $project -WorkflowProfile v2 -SkillTarget cursor
```

未安装项目默认启用 `WorkflowProfile=v2`、`WorkflowMode=optional`、`SkillTarget=none`。已安装 `full` 或 `lite` 的项目在 `Upgrade` 和 `SetMode` 时保留各自原有配置。

## 命令速查表

在 Antigravity / Cursor / Claude 中用 `/engrelay ...`，在 Codex CLI 中用 `$engrelay ...`。已锁定 `.ai/relay/CURRENT` 时可省略 `<change-id>`：

| 命令 | 阶段与角色 | 典型用途 |
| --- | --- | --- |
| `review proposal [<change-id>]` | 提案独立评审 | `plan` 前独立审查提案 → 追加写入 `.ai/relay/<id>/review-proposal.md` |
| `fix proposal [<change-id>]` | 提案修订反馈 | 仅修订 `openspec/changes/<id>/*` 并追加反馈（不碰业务代码） |
| `plan <change-id>` | 拆包编排 | 读 OpenSpec + `docs/solutions/`，生成 2–5 个粗粒 WP（`100%` 占比 + 拓扑图） |
| `do [<change-id>] <WP-XX>` | 实施 / 修复 | 连续开发、存 ≤15 行断点换平台，或按 `review` 记录的 `BLOCKER` 修复 |
| `review [<change-id>] <WP-XX>` | WP 独立审查 | `M`/`H` 独立评审及修复后验证（最多 2 轮；禁改业务代码） |
| `review change [<change-id>]` | 整单变更验收 | 归档前/连续直出后整单独立验收 → `.ai/relay/<id>/review-change.md` |
| `fix change [<change-id>]` | 整单缺陷修复 | 修复已确认缺陷、跑针对性验证并追加反馈（不自动提交/归档） |

## 命令链流程图

```mermaid
flowchart TD
    S1["1. review proposal - 提案独立评审"]
    F1["fix proposal - 仅改提案不碰代码"]
    S2["2. plan - 拆 2-5 个里程碑 WP + board.md + CURRENT"]
    S3["3. do WP-XX - 连续实施与自检"]
    S4["4. review WP-XX - M/H 独立评审（最多 2 轮）"]
    S5["5. review change - 可选 / 归档前整单验收"]
    F2["fix change - 仅修确认缺陷"]
    BLK["blocked - 交由 Owner 裁决 (a)/(b)/(c)"]
    OWNER(["Owner 决定归档 / 提交 / 发布"])

    S1 -->|"PASS"| S2
    S1 -.->|"FIX REQUIRED"| F1
    F1 -.->|"修订后重审"| S1
    S1 -.->|"2 轮未过"| BLK

    S2 --> S3
    S3 -.->|"额度不足：存断点换平台（不触发审查）"| S3
    S3 -->|"Risk S 空门禁：下一个 WP"| S3
    S3 -->|"M / H 门禁"| S4
    S3 -->|"连续实施完、待整单独立审查"| S5
    S3 -->|"可选归档前复核"| S5
    S3 -->|"全部 WP 完成且门禁已满足"| OWNER
    S4 -.->|"FIX REQUIRED（切回修复会话）"| S3
    S4 -.->|"2 轮未过"| BLK
    S4 -->|"PASS：下一个 WP"| S3
    S4 -->|"可选归档前复核"| S5
    S4 -->|"PASS 且全部 WP 完成"| OWNER

    S5 -.->|"FIX REQUIRED"| F2
    F2 -.->|"修复后重审"| S5
    S5 -.->|"2 轮未过"| BLK
    S5 -->|"PASS（待闭合门禁）：回 WP 会话按 7.3 镜像关闭"| S3
    S5 -->|"PASS（归档前总验收）"| OWNER
```

## 日常流程与实战剧本

1. **粗粒度里程碑拆包（`plan <change-id>`）**：读 OpenSpec 并检索一次 `docs/solutions/`。建议切分为 **2–5 个里程碑级 WP**（通常 ≤ 6 个），仅按独立交付、仓库或风险边界拆分；单仓内强耦合 `M`/`H` 多层代码优先归并为 1 个 `L / 可断点` WP 靠断点跨窗口续跑，而不是横切出局部串行 `H` 碎包（跨仓、多独立阶段、可隔离 `S` 子集或无法有界审查的 `> L` 巨包仍必拆，严禁改标 `L` 规避）。`board.md` 包含合计 `100%` 的整数 `占比`（建议 5% 步长；顶部进度只累加 `[x] done` WP）及 WP ≥ 3 或存在依赖时的极简 `mermaid flowchart LR` 依赖状态图（以表格 `Status` 与 `占比` 为唯一权威）。
2. **剧本 A — 低风险空门禁（`Risk=S` 且无显式审查）**：无论难度是 `C1` 还是 `C4`，在单平台省额度会话跑 `do` 并通过自测即可直接标 `[x] done`（同步更新表格状态、拓扑图节点与顶部进度百分比），无需交接审查。
3. **剧本 B — 做一半额度告急（断点换平台不触发审查）**：直接在原会话说`额度不够了，保存 WP-02 断点`，Agent 会在 `wp-02.md` 追加 ≤15 行 `Checkpoint` 并停在 `do`。切到另一平台发送 `/engrelay do <change-id> WP-02`（或 `$engrelay ...`）即可接着做（若未安装宿主发现副本，可补充读取 `docs/engrelay/RULES.md`）。
4. **剧本 C — 粗粒 WP 与整单直出 `review change`**：单仓内聚大任务优先靠 Checkpoint 接力写完再审 1 次；若中途决定连续完成单仓剩余开发，可在完成后用独立会话运行 `review change <change-id>`（对 `board.md` / `tasks.md` 保持只读），随后在 WP 会话按 §7.3 镜像 `PASS` 即可直接收口，不重复 WP 审查。
5. **剧本 D — 按需沉淀经验到 `docs/solutions/`**：为保住 150 行核心规则预算，v2 不另设内置沉淀命令。遇到可复用坑时，直接用自然语言告诉 Agent：`把本次排查和修复经验沉淀到 docs/solutions/<主题>.md`。后续新建提案跑 `plan` 时会自动检索命中。

## 接力手感

- 审查会话只可写 `.ai/relay/<change-id>/`、获准 `.ai/relay/CURRENT` 元数据与满足验收时的 `tasks.md`；绝不修改产品源码、配置或测试（包括 `FIX REQUIRED` 或记录 `(a)` 后）。
- 每次模式结束输出固定五行 `Next Step` 卡（`Primary`、`Command` 或 `Wait`/`none`、`Axes`、`Gate`、`Alternate`），跨会话命令固定携带 `<change-id>`；未获授权或未核验恢复的阻塞使用 `Command: Wait`。
- `.ai/relay/CURRENT` 支持简写解析且永不自动激活 EngRelay；指针缺失或失效且存在多个锚点时列候选并停止。
- 变更级 `review|fix proposal|change` 与 WP `do`/`review` 对同一未完成验收共用累计计数与阻塞继承，拒绝执行的修复调用严格零写入（含 `CURRENT`）。

## 诊断与归属

- 只读诊断：`& ./docs/engrelay/scripts/doctor.ps1 -WorkspaceRoot $PWD.Path`
- 项目自有配置：`docs/engrelay.config.md`（`Upgrade` 与 `Uninstall` 保留；留空不阻塞规划，但不得跳过必需验收）
- 运行态目录：`.ai/relay/<change-id>/`（不入 Git，与旧版 `.ai/handoff.md` 和 `.ai/engrelay-lite/` 隔离）。`.ai/relay/CURRENT` 是同一被忽略目录中的单行活动提案指针，`doctor.ps1` 只读取不修改。
