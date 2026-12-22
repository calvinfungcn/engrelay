# Proposal review — add-v2-orchestrator-triage-and-design-failure-class

## Round 1

2026-12-22 · Codex / GPT-6 独立会话，未参与提案编写、实现或修复。
Verdict: FIX REQUIRED

已核对 proposal、design、tasks、增量与基线 engrelay-v2-relay/spec.md、payload 下 v2 RULES。行号默认指增量 spec.md。

- BLOCKER P1（signature=design-route-conflict，5、14–15、72–73、117–123）。未授权的 design 熔断同时要求 triage 和 Wait。提案首轮发现不可验证契约时还可能走预算内 fix proposal。
  通过条件为 WP、提案和变更审查对首轮不可验证、二轮 design 熔断均给出唯一 triage 命令。普通预算内 product 走修复，未授权 product 熔断和未恢复 harness 仍 Wait。任务 2.1 覆盖分支优先级。
- BLOCKER P2（signature=recovery-admission-conflict，44、62–64、187–188，基线 443–444）。执行车道收到普通 (a) 必须立即修复的场景没排除 design 和未恢复 harness。已确认契约修订的继承阻塞仍受基线 fix 准入的 (a) 限制。
  通过条件为同步变更级继承规则，普通 (a) 不能代替方案确认或环境核验。演练继承 WP 阻塞后，确认前拒绝执行，确认修订后仅同一验收可执行一次修复及独立复验，跨车道或重放同一确认不再授预算。
- BLOCKER P3（signature=triage-target-ambiguity，15、178、182–188，design 决策 2）。同时有提案和实施阻塞时，两张卡均可只写 triage <change-id>，续跑确认 A 无法唯一确定归口报告和方案。单参数 WP-01 也可能是合法变更名。
  通过条件为定义参数消歧和归口选择。以双报告、多个 WP、CURRENT 与显式 WP 形变更名冲突、续跑时方案已替换四例验证。仅唯一匹配的目标和方案可获授权，歧义或过期确认零写入并给出消歧指引。

NOTE: openspec validate add-v2-orchestrator-triage-and-design-failure-class --strict 通过，仅验证结构。2.1 行为证据、2.2 实质文档、2.3 暂存包检查与 3.1 独立审查及修复后复验分别记录。复合项全部满足再勾选，无默认正式归档要求。
NOTE: 无 board 或 finish。实施评审已有两轮及 B1/B2 一次追加授权，提案轮次独立，本轮不消耗该授权。
⚠️ Cannot verify: 仅审提案，未执行实现演练或 H 级复验。

Primary: 独立于评审的提案修订会话
Command: fix proposal add-v2-orchestrator-triage-and-design-failure-class
Axes: unknown（任务 3.1 明定 H）
Gate: 原独立评审会话复核 P1–P3 及修订引入的冲突
Alternate: none


## Revision Feedback (Round 1)

2026-12-22 · 独立提案修订会话（`fix proposal add-v2-orchestrator-triage-and-design-failure-class`），仅修订 `openspec/changes/add-v2-orchestrator-triage-and-design-failure-class/*`（未改任何产品源码、配置、测试或 `board.md`）。

- **BLOCKER P1（`design-route-conflict`）→ 已修订**：
  - 统一 `specs/engrelay-v2-relay/spec.md` 中 `Hard two-round circuit breaker`、`Actionable next-step recommendation card`（含 WP、提案、变更三类审查推荐卡场景）与 `Proposal finite-verifiability check` 的路由优先级：WP `review`、`review proposal` 与 `review change` 凡出现首轮不可有限验证/无法闭合契约或二轮/同签名 `design` 熔断（含同轮混有可闭合项），一律标 `[~] blocked`（`failure_class: design`）并输出唯一 `Command: triage <change-id> target: <WP-XX|proposal|change>`（不再与 `Command: Wait` 或预算内 `fix proposal`/`fix change`/`do` 冲突）；普通预算内可闭合 `product` `FIX REQUIRED` 走对应修复；未授权 `product`/上限熔断与未核验恢复 `harness` 保持 `Command: Wait` 与编号选项。
  - 同步更新 `proposal.md`、`design.md`（决策 1、3）与 `tasks.md`（`1.1`、`2.1(a)`、`2.1(e)`）覆盖三类审查分支优先级。
- **BLOCKER P2（`recovery-admission-conflict`）→ 已修订**：
  - 在 `Explicit recovery from blocked state` 及其场景中限定普通 `(a)` 仅适用于 `product`/两轮上限阻塞，明确执行车道（`do`/`finish`/`fix proposal`/`fix change`）收到针对 `design` 或未核验 `harness` 阻塞的普通 `(a)` 均严格零写入拒绝（含保持 `CURRENT` 不变）。
  - 将基线 `Change-level proposal and implementation review relay` 与 `Whole-change finish closeout and direct no-plan execution` 纳入增量 `## MODIFIED Requirements`（保留全部基线场景名），同步变更级与 `finish` 的故障类型匹配准入、继承 WP 阻塞确认前拒写，以及 `triage` 阶段 2 确认修订后仅对同一未完成映射验收授予跨全部车道合计 1 次修复+独立复验预算、消费后跨车道切换或重放同一确认零写入拒绝的规则。
  - 同步更新 `proposal.md`、`design.md`（决策 2）与 `tasks.md`（`1.1`、`2.1(c)`）。
- **BLOCKER P3（`triage-target-ambiguity`）→ 已修订**：
  - 在 `Orchestrator triage mode`、`Actionable next-step recommendation card`、`Portable host stop-hook guardrail`、`proposal.md`、`design.md`（决策 2、4）与 `tasks.md`（`1.1`、`1.2`、`2.1(b)`、`2.1(d)`）统一定义为 `triage [<change-id>] [target: proposal|change|<WP-XX>]`：强制 `target:` 前缀（禁用裸目标简写，任意裸单标识仅按 `<change-id>` 解析活动锚点）；省略 `target:` 仅唯一未决归口自动选中，多归口零写入拒写；阶段 1 强制记录 `Target` 与递增 `Triage-ID`，阶段 2 落盘前重读磁盘校验目标唯一且确认精确匹配最新未消费/未替换 `Triage-ID`。
  - 增量规格新增场景及 `tasks.md` `2.1(d)` 明确覆盖四例消歧验证（双报告、多个阻塞 WP、`CURRENT` 与显式 `WP-01` 形变更名冲突含未知裸标识 `WP-99`、续跑时 `Triage-ID` 方案已替换），歧义或过期确认均严格零写入并输出编号消歧指引与 `Command: Wait`。
- **结构核验与输入匹配**：修订后运行 `openspec validate add-v2-orchestrator-triage-and-design-failure-class --strict`，返回 `Change 'add-v2-orchestrator-triage-and-design-failure-class' is valid`（0 errors，0 warnings），与当前磁盘 OpenSpec 文件一致。

## Round 2

2026-12-22 · Codex / GPT-6，沿用首轮独立评审会话，未参与修订或实现。
Verdict: PASS
BLOCKER: 无。已对照 Round 1 修订反馈、proposal、design、增量规格、tasks 和基线规范复核，未发现修订引入的实质阻塞。

- P1 已解决。增量 spec.md 第 14–15、73–78、123、128 行统一三种审查的 design 优先级和显式目标，区分预算内 product 修复与未授权 product、未恢复 harness 等待。任务 2.1(a/e) 覆盖。
- P2 已解决。第 44、54、63–69、157、200–201 行按故障类型准入，普通 (a) 不能替代设计确认或环境核验。同一验收跨车道共享一次额度，提案修订后直接复验，消费后禁止重放。任务 2.1(c) 覆盖。
- P3 已解决。第 266–281 行及 design 决策 2 明确裸参数、target:、唯一归口和最新 Triage-ID 校验。双报告、多 WP、同名变更、过期确认均有明确预期，见任务 2.1(b/d)。

NOTE: openspec validate add-v2-orchestrator-triage-and-design-failure-class --strict 通过。2.1 演练、2.2 实质文档、2.3 暂存包与 3.1 独立审查和修复后复验分别留证，复合项全部满足再勾选。无默认正式归档要求。
NOTE: 无 board 或 finish。保留实施评审两轮历史和 B1/B2 既有一次授权，规划不得重置或扩大额度。
⚠️ Cannot verify: 本轮仅判定提案，未运行宿主演练、双 PowerShell 工作流或 H 级实现复验。

Primary: Orchestrator 规划会话
Command: plan add-v2-orchestrator-triage-and-design-failure-class
Axes: unknown（任务 3.1 明定 H）
Gate: 规划时继承实施评审历史与 B1/B2 的受限授权
Alternate: finish add-v2-orchestrator-triage-and-design-failure-class
