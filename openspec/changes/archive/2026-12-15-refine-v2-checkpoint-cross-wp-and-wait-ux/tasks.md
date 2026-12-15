# Tasks

## 1. 核心规则、统一 Skill 与模板收敛（150 行预算内）

- [x] 1.1 更新 `payload/docs/ai-collaboration/v2/RULES.md`：在 §2.2 将 `Repo & Diff Scope` 明确为主要改动边界（不以死板排他白名单锁死同仓契约测试夹具适配）；在 §3.4 与 §3b.4 写明现代宿主支持自动上下文压缩，严禁模型在仅有局部修改且无用户暂停或宿主硬限制信号时主观自判“上下文/额度耗尽”写 `Checkpoint` 早退（合法 `Checkpoint` 限用户显式暂停或可核验宿主硬限制信号并如实记录该信号）；在 §3.6 区分“同仓契约演进引起的既有测试夹具适配（在当前 `do` 直接同步更新、保留上游其余改动并在 `wp-XX.md` 列出，不重开已 `[x] done` 上游）”与“真涉上游生产代码缺陷或跨仓改动（拒改越界、禁自指 `do <id> <WP-XX>`，补全已 `[x] done` 上游路由至 `finish <change-id>`、未关闭且预算内至 `do <id> <WP-YY>`、仅 `[~] blocked` 至 `Command: Wait`）”；在 §3b.3 明确纯为适配下游新契约而更新同仓旧测试夹具不触发重开已 `[x] done` 上游 WP；在 §6.1 规定任意模式输出 `Command: Wait` 时正文紧邻卡片前 MUST 提供 1–3 个带编号的可操作选项/解除指引且 `Gate` 指明唯一卡点。核对正文全原创 MIT、无任何私有项目名称或路径，且与 `SKILL.md` 合并总行数 `<= 150` 行。
- [x] 1.2 更新 `payload/docs/ai-collaboration/v2/skills/engrelay/SKILL.md`（同步收口 `Mode: plan`、`Mode: do`、`Mode: finish`、`Mode: review` 与 `Mode: review proposal/change` 的上述契约与 `Wait` 可行动输出要求）及微调 `payload/docs/ai-collaboration/v2/templates/board.md`（`Repo & Diff Scope` 主要边界占位说明）与 `payload/docs/ai-collaboration/v2/templates/wp.md`（`Checkpoint` 可核验触发占位提示及 `Wait` 选项提示）；分别在 Windows PowerShell 5.1（及已安装时的 PowerShell 7 `pwsh`）对临时隔离完整工作树包副本运行 `scripts/test-v2-workflow.ps1`，验证 `coreLines <= 150`、`agent-rules <= 18`、10 文件安装投影不变且零回归。

## 2. 虚构临时目录独立行为演练与核验

- [x] 2.1 在隔离 `%TEMP%` 虚构项目夹具中执行以下 4 项独立行为演练，并将可核验记录保存至 `docs/reviews/refine-v2-checkpoint-cross-wp-and-wait-ux/`（严禁出现私有项目名称或真实业务数据）：
  - Drill A（反主观自判上下文耗尽 & 可核验断点触发）：构造含部分局部代码改动且仍有剩余本地编码/测试任务的虚构 `do` / `finish` 会话（宿主未报硬限制、用户未要求暂停），验证执行者继续完成本机实施与验证而不会自判上下文耗尽写入 `Checkpoint` 早退；再验证在用户显式要求保存断点或模拟宿主返回不可继续硬限制信号时，才写入 `<= 15` 行 `Checkpoint`（记录触发依据/宿主信号）并停在未触发审查态。
  - Drill B（同仓契约演进测试夹具适配留在本 WP）：构造下游 `WP-02` 按 OpenSpec 将公共契约从旧版双值切换为新版单值，导致同仓已 `[x] done` 上游 `WP-01` 的测试文件中 1 项夹具断言失败，验证执行者在 `do <id> WP-02` 中直接同步更新该夹具（保留上游生产代码与其余测试不变）、全量测试通过、在 `wp-02.md` 明确列出该文件与验证证据、不重开 `WP-01` 并输出 `Command: review <id> WP-02`。
  - Drill C（真上游生产缺陷在 `[x] done` vs `[~] blocked` 的分流路由）：构造下游 `do` 定位到上游 `WP-01` **生产代码**缺陷的场景，分别对比 `WP-01` 为 `[x] done` 与未授权 `[~] blocked` 两种状态：验证前者不再落入无出口的 `Command: Wait` 或自指 `do`，而是明确路由至 `Command: finish <change-id>`（准备按 §3b.3 Reopen-on-Edit 仅重开受影响验收修复）；后者路由至带编号选项的 `Command: Wait`。
  - Drill D（可行动 `Command: Wait` 跨模式一致性）：在 `do`、`finish` 与 `review` 触发 `Command: Wait` 的夹具场景中，验证回复正文紧邻五行 `Next Step` 卡前均包含 `1.`–`3.` 带编号的可操作选项（写明具体回复话术、授权内容或恢复命令）且 `Gate` 指明唯一阻塞点。

## 3. 双语文档与变更日志同步

- [x] 3.1 同步更新 `payload/docs/ai-collaboration/v2/README.md` 与 `payload/docs/ai-collaboration/v2/README.zh-CN.md`：更新剧本与要点说明（宿主自动压缩下禁止模型主观自判上下文耗尽、同仓契约演进测试夹具适配 vs 已 `[x] done` 上游生产缺陷分流、以及 `Command: Wait` 必附 1–3 个带编号可执行选项），核对中英文严格对称且无私有项目名词/路径。
- [x] 3.2 同步更新根目录 `README.md`、`README.zh-CN.md`、`CHANGELOG.md` 与 `CHANGELOG.zh-CN.md`；本步严禁改动根工作区 `snapshot.json` 或自动提交/归档/发布。

## Workflow follow-up

- 完成第 1–3 节实施与虚构目录演练后，由独立审查会话执行 `review change refine-v2-checkpoint-cross-wp-and-wait-ux` 完成变更级审查与修复闭环。
- 经负责人确认后归档 OpenSpec 变更 `refine-v2-checkpoint-cross-wp-and-wait-ux`，按发布流程在干净暂存目录重新生成 `snapshot.json`，并等待明确的 Git 提交/发布指令。
