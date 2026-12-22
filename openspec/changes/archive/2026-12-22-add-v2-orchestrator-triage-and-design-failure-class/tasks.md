# Tasks

## 1. Core 协议、模板与 `stop-hook.ps1` 联动

- [x] 1.1 更新 `payload/docs/ai-collaboration/v2/RULES.md`、`payload/docs/ai-collaboration/v2/skills/engrelay/SKILL.md` 与 `payload/docs/ai-collaboration/v2/templates/wp.md`：落地三分法 `failure_class: product|design|harness`、`BLOCKER` 有限可核验通过条件、统一路由分支优先级（WP/提案/变更审查在首轮不可验证或二轮/同签名 `design` 熔断时均给出唯一 `Command: triage <change-id> target: <WP-XX|proposal|change>`；普通预算内可闭合 `product` 走 `do`/`fix`；未授权 `product` 熔断与未核验 `harness` 保持 `Wait`）、变更级继承与非替代准入（普通 `(a)` 仅适用 `product` 阻塞，严禁替代 `design` 方案确认或 `harness` 环境核验；`triage` 阶段 2 确认后仅对同一验收授予跨车道合并 1 次修复+独立复验预算，消费后跨车道或重放确认零写入拒绝）、两阶段 Orchestrator `triage [<change-id>] [target: proposal|change|<WP-XX>]` 规则（强制 `target:` 前缀与单裸参 `<change-id>` 优先、多归口/歧义零写入拒写、`Triage-ID` 绑定与防过期/替换确认校验、阶段 1 只读分析与阶段 2 保留历史修订 OpenSpec 及已有 `board.md`、绝不强建无看板项目的 `board.md` 或直改产品码）及 `review proposal` 有限可验证性检查；核对 `RULES.md` + `SKILL.md` 合计 `<= 150` 行、`agent-rules.md <= 18` 行。
- [x] 1.2 更新 `payload/docs/ai-collaboration/v2/scripts/stop-hook.ps1`（保留 UTF-8 BOM `EF BB BF`），将 `triage` 加入 `Test-ReplyAllowsExit` 合法退出命令白名单并保持 `triage` 回合作为非执行模式放行；在 `scripts/test-v2-workflow.ps1`（保留 UTF-8 BOM `EF BB BF`）补充 `Command: triage <change-id> target: change` / `Command: triage <change-id>` 放行与 `$engrelay triage ...` / `/engrelay triage ...` 忽略断言，确认原生 Windows PowerShell 5.1（CP936）`Parser.ParseFile` 对两文件均返回 0 错误。

## 2. 行为演练、实质文档修订与临时暂存包核验

- [x] 2.1 使用一次性虚构变更夹具演练以下场景并记录实际差异、累计计数保留与五行卡片：（a）分支优先级：覆盖 WP `review`、`review proposal`、`review change` 在首轮不可验证与二轮 `design` 熔断时均输出唯一 `Command: triage <change-id> target: <WP-XX|proposal|change>`，普通预算内可闭合 `product` 走 `do`/`fix proposal`/`fix change`，未授权 `product` 熔断与未核验 `harness` 保持 `Command: Wait`；（b）`triage` 阶段 1 只读诊断输出含 `Target` 与 `Triage-ID` 的主推荐方案 A / 备选方案 B 与 `Command: Wait`（零 OpenSpec/代码改动），以及 `triage` 阶段 2 获匹配 `Triage-ID` 确认后记录 `## Recovery / Owner disposition`、修订 OpenSpec（分别覆盖有 `board.md` 保持 `100%` 权重与无看板直出 `finish` 不新建 `board.md`）并保留全部历史计数；（c）继承阻塞与单次跨车道恢复消费：演练继承 WP `design` 阻塞在确认前（含尝试用普通 `(a)` 对 `design` 或未核验 `harness` 绕过）均零写入拒绝，经 `triage` 阶段 2 确认修订后仅该同一验收可执行 1 次修复及独立复验，消费后跨车道切换（`do`↔`finish`↔`fix change`）或重放同一确认均零写入拒绝且不再授预算；（d）参数消歧、归口选择与无阻塞拒写：验证双报告（提案+变更同时阻塞）、多个阻塞 WP、`CURRENT` 与显式 `WP-01` 形变更名冲突（含未知裸标识 `WP-99`）、续跑时 `Triage-ID` 方案已替换四例及无未决阻塞例，确保仅唯一匹配目标与最新方案获授权，歧义/过期确认与无阻塞均严格零写入（含 `CURRENT` 不变）并输出编号消歧指引；（e）`review proposal` 首轮拦截无边界自然语言正则校验规则并路由唯一 `triage <change-id> target: proposal`。
- [x] 2.2 实质文档修订：同步根目录 `README.md` / `README.zh-CN.md` 与 `payload/docs/ai-collaboration/v2/README.md` / `README.zh-CN.md`（更新命令速查表、Mermaid 流程图、`failure_class: design`、闭合 `BLOCKER` 条件与 Orchestrator `triage` 两阶段剧本说明）；按实质文档修订门禁独立评估，不以夹具测试通过代替。
- [x] 2.3 在一次性临时完整包副本中纳入当前工作树包文件（排除 `openspec/`、`docs/reviews/` 等开发目录），在副本内生成临时快照并运行 Windows PowerShell 5.1 与 PowerShell 7 的 `scripts/test-v2-workflow.ps1`（含 150 行硬预算断言与 `stop-hook.ps1` 新增用例），测试后复核磁盘最终 `.ps1` 文件首字节仍为 `EF BB BF` 且 SHA256 与测试输入一致；禁止改写根 `snapshot.json`、提交、归档或发布。

## 3. 独立 H 级审查与修复后独立验证

- [x] 3.1 由独立会话执行本变更的 `H` 级代码/规范/文档审查及（若存在 `BLOCKER` 修复）修复后独立验证，覆盖 `1.1`、`1.2`、`2.1`–`2.3`，结果与本机夹具自测证据分离记录；本变更不默认要求创建 `docs/reviews/add-v2-orchestrator-triage-and-design-failure-class/` 正式归档（除非负责人另行明确要求）。所有任务及复合项仅在对应验收与独立门禁全部通过后方可勾选。

## Workflow follow-up

- 实施完成并通过 `3.1` 独立 `H` 级审查与修复后独立验证后，由负责人决定是否提交、归档本变更并按 `docs/development.md` 使用 `git archive HEAD` 导出干净暂存包发布下一版本。
