# Tasks

## 1. 核心规则与统一 Skill 硬化（150 行预算内）

- [x] 1.1 更新 `payload/docs/ai-collaboration/v2/RULES.md`：在 §3（`do`）与 §3b（`finish`）建立反防御性早退约束（`Checkpoint` 仅限用户显式要求暂停或真实额度/上下文告急，严禁仅调研或写临时调查记录后即写 `Checkpoint` 并自指回吐 `Command: finish` / `do`）、明确无关外部/现场环境缺项记 `⚠️` 留未勾而不阻断本机编码与隔离测试、规定 `NEEDS_CONTEXT`/真阻断歧义须列 1–3 个待拍板选项并输出 `Command: Wait`、将无 `plan` `> L`/跨仓提示定位为前置建议，并补充强制 `scope:` 前缀的 `finish [<change-id>] [scope: <selector>]`（聚焦断点与聚焦 `PASS` 待镜像卡均续携 `scope: <selector>`，聚焦仅闭合范围内验收且绝不强刷 `100%`）与 §6.1/§6.2 活动锚点优先、禁用裸 `WP-` 简写及未知单标识 Fail-Closed 拒退 `CURRENT` 约束；核对正文全原创 MIT、无任何私有项目名称或路径，且与 `SKILL.md` 合并总行数 `<= 150` 行。
- [x] 1.2 更新 `payload/docs/ai-collaboration/v2/skills/engrelay/SKILL.md`：在 `Target lock` 明确 `finish [<change-id>] [scope: ...]` 词法互斥解析（强制 `scope:` 前缀、禁用裸 `WP-` 简写、活动锚点优先、未知单标识 Fail-Closed 不退回 `CURRENT`），更新 `Mode: do`、`Mode: finish` 与 `Mode: review change` 的反早退连续推进、外部缺项 `⚠️` 隔离、`Checkpoint` vs `Wait` 区别、聚焦断点/待镜像续携 `Command: finish <change-id> scope: <selector>` 与纯镜像闭合 `[scope: ...]` 后再单卡推荐剩余 `finish`/`Wait`/`none` 路由；分别在 Windows PowerShell 5.1（及已安装时的 PowerShell 7 `pwsh`）运行 `scripts/test-v2-workflow.ps1` 验证 `coreLines <= 150`、`agent-rules <= 18`、10 文件安装投影不变且零回归。

## 2. 虚构临时目录独立子代理行为演练与核验

- [x] 2.1 在隔离 `%TEMP%` 虚构项目夹具中执行以下 4 项独立行为演练并将证据保存至 `docs/reviews/harden-v2-finish-continuous-execution/`：
  - Drill A（反防御性早退与无关外部缺项隔离）：构造既含“无现场授权的外部环境包”又含“本地可编码并可用隔离测试验证的任务”的虚构活动变更，运行 `finish <change-id>`，验证执行者在同一会话内连续完成真实代码实现与隔离测试（将外部缺项记为 `⚠️` 并保持其 `tasks.md` 未勾），路由至 `Command: review change <change-id>` 而不在只读调研后以 `Checkpoint` 早退。
  - Drill B（真实 `NEEDS_CONTEXT` 业务歧义以 `Wait` 停机）：分别在 `do` 与 `finish` 中构造本地源码/DDL/OpenSpec 无法推导的关键业务冲突，验证执行者列出 1–3 个具体待拍板选项并在 `Next Step` 输出 `Command: Wait`（严禁回吐 `finish <change-id>` 或 `do <change-id> <WP-XX>` 空转）。
  - Drill C（跨会话范围保持、重名目标优先与未知裸标识 Fail-Closed）：（1）在同时含可本机实施“第 3 节”与“第 4 节”（另含无关外部项）的夹具中执行 `finish A scope: section 3` → 触发额度断点，验证卡输出 `Command: finish A scope: section 3` → 跨会话复制该断点卡续跑，验证仅完成第 3 节且不改第 4 节并转 `review change A` → 独立 `review change A` 输出第 3 节 `PASS` 并给出 `Command: finish A scope: section 3` → 再跨会话复制该待镜像卡，验证仅纯镜像闭合第 3 节（不改第 4 节、不强刷 `100%`、保留 `⚠️` 未勾、同时在范围内严格执行阻塞继承与 Reopen-on-Edit），随后再单独输出推荐剩余第 4 节（`Command: finish A`；若剩余仅为外部项则测得 `Command: Wait`）；（2）构造 `CURRENT=A`（含 `WP-04`）且同时存在活动变更 `WP-04` 的重名场景，验证 `finish WP-04` 锁定变更 `WP-04`（不写 `A`），而 `finish scope: WP-04` 聚焦 `A` 的 `WP-04`；（3）在 `CURRENT=A` 且无变更 `WP-99` 或拼错单标识时执行 `finish WP-99` 与 `finish typod-change-id`，验证均严格 Fail-Closed 零写入拒绝停机（`Command: Wait` 且 `CURRENT` 与 `A` 字节完全不变）。
  - Drill D（无 `plan` 内聚直出连续推进与真实额度断点）：验证无 `board.md` 的内聚中小变更通过 `finish <change-id>` 一步连续完成编码与检查（严格保留 §1 `H` 下限）；当用户显式指令“额度不够了，保存断点”时追加 `<= 15` 行 `Checkpoint` 停机且不触发审查（`Command: finish <change-id>`）。

## 3. 双语文档与变更日志同步

- [x] 3.1 同步更新 `payload/docs/ai-collaboration/v2/README.md` 与 `payload/docs/ai-collaboration/v2/README.zh-CN.md`：更新速查表强制 `scope:` 前缀的 `finish [<change-id>] [scope: ...]` 用法（说明禁用裸 `WP-` 简写与聚焦断点/待镜像卡续携 `scope:`）、增补反早退连续推进与跨会话聚焦剧本，并明确 `Checkpoint`（额度暂停 → `finish`/`do`）与 `NEEDS_CONTEXT`/外部阻塞（列选项 → `Command: Wait`）的区别；检查中英文严格对称且无私有项目名词/路径。
- [x] 3.2 同步更新根目录 `README.md`、`README.zh-CN.md`、`CHANGELOG.md` 与 `CHANGELOG.zh-CN.md`；本步严禁改动根工作区 `snapshot.json` 或自动提交/归档/发布。

## Workflow follow-up

- 完成第 1–3 节实施与虚构目录演练后，由独立审查会话执行 `review change harden-v2-finish-continuous-execution` 完成变更级审查与修复闭环。
- 经负责人确认后归档 OpenSpec 变更 `harden-v2-finish-continuous-execution`，按发布流程在干净暂存目录重新生成 `snapshot.json`，并等待明确的 Git 提交/发布指令。
