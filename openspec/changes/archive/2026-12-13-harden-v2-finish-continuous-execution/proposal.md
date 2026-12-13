# Proposal

## Why

1. **缺乏反防御性早退约束导致执行空转**：在实际多 WP 与 `H` 风险任务中，部分模型仅完成只读代码/结构调研或追加临时调查笔记（零产品代码修改、零测试运行），便以 `Checkpoint` 名义早退并输出自指 `Command: finish <change-id>`（或 `do <change-id> <WP-XX>`），消耗多个完整会话额度却无实际代码推进。
2. **`finish` 连续执行与 `> L` / 外部环境缺项语义混杂**：现行 `finish` 条款在同一处混写了“连续推进剩余任务”与“`> L` / 跨仓拆分约束”，且未明确无关外部环境缺项不可阻断本机可执行代码；结果在变更附带待外部环境授权的历史项时，Agent 倾向在编码前就提前停机。
3. **长期变更缺少轻量聚焦入口**：当一个长期 OpenSpec 变更既含未获现场环境授权的历史包，又含可立即在本机完成的新增修订章节时，用户需要通过可选 `<scope>` 让 `finish` 仅聚焦指定子范围连续实施并局部收口，而不被无关环境项分心或误强刷 `100%`。

## What Changes

1. **建立 `do` 与 `finish` 的反防御性早退与实质推进契约**：
   - 将 `Checkpoint` 严格限定为“用户显式要求保存断点”或“会话额度/上下文真实告急”两类场景；禁止在本地源码、DDL、规范或隔离测试仍可推导并编码的情况下，仅作只读调研或调查记录后即写 `Checkpoint` 早退并自指回吐 `Command: finish <change-id>` 或 `Command: do <change-id> <WP-XX>`。
   - 若真正遭遇本地无法推导的关键业务/契约歧义或关键路径外部前置缺失（`NEEDS_CONTEXT` / 硬阻塞），MUST 给出 1–3 个具体待拍板选项或缺失前提，并输出 **`Command: Wait`**，严禁回吐可执行 `finish` 或 `do` 形成无效循环。
2. **理顺 `finish` 连续推进、外部环境隔离与 `> L` 前置提示**：
   - 明确用户调用 `finish` 即授权当前执行车道在活动范围内连续完成所有本机可执行的编码与隔离/针对性测试；与本机实施无关的外部/现场环境缺项必须按 `⚠️` 保留 `tasks.md` 未勾选并隔离后置，绝不能作为停工不写代码的借口。
   - 将无 `plan` 直出中的 `> L` / 跨仓拆分提示明确为前置建议（不瘫痪单仓内聚直出或用户显式发起的 `finish` 连续收口），同时完全保留 `RULES.md` §1 `H` 风险分类下限、Reopen-on-Edit、独立 `review change` 及累计 `[~] blocked` 继承约束。
3. **新增可选聚焦范围 `finish [<change-id>] [scope: <selector>]` 与 Fail-Closed 身份防错**：
   - 统一强制采用 `scope:` 前缀指定聚焦范围（例如 `finish demo-change scope: section 3`、`finish demo-change scope: WP-04..06`，或在已锁定 `CURRENT` 时使用 `finish scope: <selector>`；因 `:` 在 §6.2 变更 ID 规则中非法，`scope:` 与 `<change-id>` 数学互斥、无歧义）。
   - 实施严格 Fail-Closed 目标身份解析：任何不带 `scope:` 前缀的裸标识（包括 `WP-04` 或未知 `WP-99`）一律首先按 `<change-id>` 解析——活动变更锚点永远优先（即使 `CURRENT` 内也含同名 WP），凡不匹配任何活动变更锚点的未知裸标识（例如拼错 `<change-id>` 或未知 `WP-99`）MUST 零写入拒绝停机并输出 `Command: Wait`，严禁静默回退到 `CURRENT` 或当作 `<scope>`。
   - 聚焦断点与聚焦 `review change PASS` 待镜像推荐卡 MUST 原样保留 `scope: <selector>`（如 `Command: finish <change-id> scope: <selector>`），确保跨会话复制任一张卡都严格留在 `<selector>` 内绝不越界改动范围外可本地实施章节；仅在 `<selector>` 完成镜像/自关后，才单独输出推荐剩余工作或 `Wait`/`none` 的后续卡。
   - 聚焦范围执行与 `PASS` 镜像仅闭合 `<scope>` 内验收（绝不强刷 `board.md` 为 `100%` 或勾选范围外/`⚠️` 条目），同时继续对 `<scope>` 所触及的验收强制执行累计阻塞继承与 Reopen-on-Edit。
4. **收紧 `Next Step` 卡路由**：
   - 明确 `finish` 仅在真实断点续跑（聚焦时保留 `scope: <selector>`）或局部收口后仍有剩余本地可执行工作时才输出 `Command: finish ...`；聚焦 `review change PASS` 待镜像时同样输出 `Command: finish <change-id> scope: <selector>`；`NEEDS_CONTEXT` 业务歧义、未授权阻塞或仅剩纯外部环境/授权项时统一输出 `Command: Wait`；全变更满足才输出 `Command: none`。
5. **同步双语文档并增补独立行为演练**（核心 `RULES.md + SKILL.md` 保持 `<= 150` 行，预期 `~136–140 / 150` 行）。

## Capabilities

### New Capabilities

（无）

### Modified Capabilities

- `engrelay-v2-relay`: 强化 `do` 与 `finish` 的反防御性早退（Anti-Premature-Checkpoint）与 `Command: Wait` 歧义上报约束，理顺无 `plan` `> L` 前置建议与无关外部缺项隔离，并新增 `finish [<change-id>] [scope: <selector>]` 聚焦范围与 Fail-Closed 解析协议。

## Impact

- **受影响文件（仅在实施阶段修改）**：
  - 核心规范与统一 Skill：`payload/docs/ai-collaboration/v2/RULES.md`、`payload/docs/ai-collaboration/v2/skills/engrelay/SKILL.md`
  - 双语说明与变更日志：`payload/docs/ai-collaboration/v2/README.md`、`payload/docs/ai-collaboration/v2/README.zh-CN.md`、`README.md`、`README.zh-CN.md`、`CHANGELOG.md`、`CHANGELOG.zh-CN.md`
  - 演练验证记录：`docs/reviews/harden-v2-finish-continuous-execution/`
- **明确不改（Non-Goals）**：
  - 不修改 `workflow-profiles` 与 `collaboration-package` 能力规范。
  - 不修改 `payload/docs/ai-collaboration/v2/scripts/doctor.ps1`、`scripts/manage.ps1`、`scripts/update-snapshot.ps1`、`agent-rules.md`（保持 `10/18` 行）、10 文件安装投影、`.ai/relay/CURRENT` 单行结构、`full` 或 `lite`。
  - 不削弱任何 `S/M/H` 风险门禁、§1 `H` 下限、Reopen-on-Edit 或两轮硬断路器。
  - 本提案阶段不修改任何代码、文档或 `snapshot.json`，也不执行 Git 提交、归档或发布。
