# 变更日志

[English](CHANGELOG.md)

## 未发布

## 2.8.0 — 2026-12-28

- 修复 EngRelay v2 Stop Hook 轮次定界与当前意图提取（`common.ps1` `Resolve-EngRelayTurnContext`）：在当前轮边界内跳过宿主注入信封（如 `<skill>`、`<environment_context>`），令同轮 transcript 真实用户事件覆盖过期内联 `user_prompt`，并对 `turn_mismatch` 与 `<turn_aborted>` fail-open 放行。
- 统一 `relay-ctl.ps1` 与 `stop-hook.ps1` 的共享五行卡片与命令解析器：`Command: Wait` 在两处一致要求前置 1–3 条编号选项；仅当 `board.md` 证明 `<WP-XX>` 为唯一剩余未完成（`todo`/`in_progress`）WP 时，才将 `do <id> <WP-XX> <-> finish <id>` 改名回指判为自指回环。
- 新增只读 `relay-ctl.ps1 -Action check-exit` 退出就绪判定（暂停/硬限 → 本地阻塞 → 未完/陈旧映射验收 → 重启等待 → 审查/直关 → `unknown`）、`doctor.ps1` 三层 Hook/Skill 发现诊断（`managed` / `discovered_custom` / `observed_loading=unknown`，不执行不回显自定义命令），以及只读 `manage.ps1 -Action Install|Upgrade -WorkflowProfile v2 -Preview`。
- 同步更新 `RULES.md`（`do` 首次实质编辑时同步 `[~] in_progress`；交接前先判退出就绪）、`SKILL.md`、`references/edge-cases.md`、双语 README、`openspec/specs/engrelay-v2-relay/spec.md` 与 P0/P1 回归测试（常驻核心 `13,949/14,336` 字节，最长行 `96/300` 字符）。
- 验证：最终干净发行包打包、完整性、语法、BOM 与 `test-public-package.ps1` 检查记录见[发行验证记录](docs/reviews/v2.8.0/release.md)。

## 2.7.1 — 2026-12-28

- 优化 EngRelay v2 末包 `finish` 与 `do` 分流规则：当仍有 `>= 2` 个未完成 WP（含串行链），或唯一剩余就绪 WP 尚未动工（`[ ] todo`）且体量为 `M`/`L` 或含 `M`/`H`/显式审查门禁时，主荐 `do <change-id> <WP-XX>`（单末包时 `Alternate: finish <change-id>`）；仅当唯一剩余就绪 WP 已处于 `[~] in_progress` 或属小体量空门禁 `S`（`XS`/`S`）收口时才主荐 `finish <change-id>`。
- 强化 `do`/`finish`（含同会话续轮）本地优先与连续执行：先完成全部本机代码、构建与隔离测试再运行依赖活服务或人工重启的冒烟检查（如 IIS Express），严禁只做状态检查或局部配置编辑后早退，严禁以 `DONE_WITH_CONCERNS` 汇报半成品进度，且续轮末尾仍须输出 5 行 `Next Step` 卡。
- 完善审查会话 `product` `(a)` 授权持久化：审查会话绝不改代码，仅在负责人针对 `product`/两轮上限阻塞明确授予 `(a)` 时将未消费的 `## Recovery / Owner disposition` 持久化至 `.ai/relay/<change-id>/` 及已有 `board.md` `Progress Ledger` 并路由修复车道（只读沙箱写不进去时显式警告），同时保持 `design`（`triage`）、`harness`（`Wait`）与普通确认严格隔离。
- 同步更新 `openspec/specs/engrelay-v2-relay/spec.md`、双语 `README` / v2 文档 / `templates/wp.md`，并在 `scripts/test-v2-workflow.ps1` 新增确定性路由与 `(a)` 隔离断言；常驻核心协议保持在字节与行长预算内（`RULES.md` + `SKILL.md` 合计 `13,822/14,336` 字节，最长行 `92/300` 字符）。
- 验证：最终干净发行包打包、完整性、BOM 与 `test-public-package.ps1` 检查记录见[发行验证记录](docs/reviews/v2.7.1/release.md)。

## 2.7.0 — 2026-12-25

- EngRelay v2 协议分层瘦身（`slim-v2-protocol-and-add-relay-ctl`）：将低频细则拆入按需加载的 `docs/engrelay/references/{triage-protocol.md,change-review-and-archive.md,edge-cases.md}`，以字节与单行长度双门禁（`RULES.md` + `SKILL.md <= 14,336` 字节且正文单行 `<= 300` 字符；实测 `12,391/14,336` 字节、`92/300` 字符）取代原 150 行单门禁，完整保留 `v2.6.0` 既有契约。
- 新增零依赖状态辅助脚本 `docs/engrelay/scripts/relay-ctl.ps1`（`resolve`、`sync-board`、`checkpoint`、`validate-card`）、共享基础库 `docs/engrelay/scripts/common.ps1` 及只读诊断开关 `stop-hook.ps1 -Explain`（`common.ps1` 缺失或损坏时仍严格 fail-open）。
- v2 部署集合扩展为 15 个受管文件，`scripts/manage.ps1` 平滑兼容旧版 9 文件（`v2.0–v2.4.1`）与 10 文件（`v2.5.0–v2.6.0`，含/不含 `-StopHookTarget`）布局升级并继续拒绝篡改指纹。
- 重构根目录 `README.md` / `README.zh-CN.md` 首屏为 3 步最小闭环并同步双语 v2 与维护文档。
- 验证：独立 H 级审查通过（Round 2 及任务 3.2 真实宿主 E2E 证据复核）；Windows PowerShell 5.1 与 PowerShell 7.5.13 均通过 `test-v2-relay-ctl.ps1`（39 项断言）、`test-v2-workflow.ps1`（507 项检查）、`test-workflow-profiles.ps1`（32 项检查）及真实 `v2.6.0`（`9923836`）升级矩阵；脱敏 E2E-01–05 实测记录覆盖 4 个真实 AI 编程宿主（Grok CLI、Cursor、Agy CLI、Codex CLI）。最终干净发行包命令、哈希与限制见[发行验证记录](docs/reviews/slim-v2-protocol-and-add-relay-ctl/release.md)。

## 2.6.0 — 2026-12-22

- 收紧 v2 零改动早退回环，并要求将无法恢复的本地工具或执行策略阻塞明确报告为可操作的 Wait。
- 新增面向 Codex CLI、Agy 和 Grok CLI 的可选 PowerShell Stop Hook，校验结构化 `Trigger:`，并纳入受保护的安装、升级、卸载归属与只读 Hook 体检。
- 新增 Orchestrator 两阶段 triage 与三类发现（`product`、`design`、`harness`），为符合条件的通过路径限定修复和独立复验，并允许一次获授权的跨车道恢复。
- 验证：独立 H 级审查通过，已复核输入匹配的 PowerShell 5.1 / PowerShell 7 工作流证据与虚构协议演练。最终干净发行包的命令、结果及限制见[发行验证记录](https://github.com/calvinfungcn/engrelay/blob/v2.6.0/docs/reviews/add-v2-orchestrator-triage-and-design-failure-class/release.md)。真实宿主加载与普遍模型遵循仍未验证。

## 2.5.0 — 2026-12-18

- EngRelay v2 审查后收口（`streamline-post-review-closeout`）：
  - 独立 `review change PASS` 后，审查者可仅向 `docs/reviews/<change-id>/` 写入明确要求的正式审查档案。原始报告仍是权威结论；目标预检、变更/轮次/输入身份匹配、回读与幂等续接共同保护既有历史和人工内容。
  - 仅关闭匹配审查证据实际支持的验收，并按真实门禁路由剩余工作：全部完成用 `none`；仅余外部证据/授权或档案目标不安全时用 `Wait`；本地工作用 `finish` 且保留现有聚焦范围。提案审查与计划现会按责任和证据映射验收，不重写已批准任务或权重。
  - 验证：实施阶段第 3 轮证据中，一次性 v2 工作流夹具在 PowerShell 7.7.1 通过 64 次调用与 242 项结果检查。第 1、2 轮审查发现并记录阻塞项；负责人授权的一次限定修复在第 3 轮经独立复验。OpenSpec 严格校验通过。Windows PowerShell 5.1 覆盖和真实宿主加载未验证；夹具演练不能证明所有模型普遍遵循。
  - 轮次历史、证据对应关系与限制见[实施审查](https://github.com/calvinfungcn/engrelay/blob/v2.5.0/docs/reviews/streamline-post-review-closeout/implementation-review.md)和[提案审查](https://github.com/calvinfungcn/engrelay/blob/v2.5.0/docs/reviews/streamline-post-review-closeout/proposal-review.md)。

## 2.4.1 — 2026-12-15

- EngRelay v2 断点、同仓夹具与可行动 `Wait`（`refine-v2-checkpoint-cross-wp-and-wait-ux`）：
  - `do` 与 `finish` 的 `Checkpoint` 仅限用户显式暂停，或断点中记录的可核验宿主硬限制/终止信号。现代宿主会自动压缩上下文，局部修改后凭主观估算自判上下文或额度耗尽不得停机。
  - `Repo & Diff Scope` 是主要改动边界。当前 WP 按 OpenSpec 变更契约并使同仓测试夹具过期、且不改上游生产逻辑时，`do` 直接更新这些夹具，在 `wp-XX.md` 列出文件与全量测试证据，且不重开已 `[x] done` 的上游 WP。
  - 真上游生产缺陷或跨仓修改仍拒绝越界编辑，且禁止自指 `do`。未关闭且预算内的上游路由到 `do <change-id> <WP-YY>`；已 `[x] done` 的上游路由到 `finish <change-id>`；只有未授权或未核验的 `[~] blocked` 上游才使用 `Command: Wait`。
  - 任意 `Command: Wait` 都在五行推荐卡前列出 1–3 个带编号的可操作选项，且 `Gate` 写明唯一卡点。
  - 核心规则与 Skill 仍在 150 行预算内（`RULES.md` 67 行 + `SKILL.md` 65 行 = 132 行）。`agent-rules.md` 仍为 10/18。v2 安装投影仍为 10 个文件。实施期间根目录 `snapshot.json` 未改；发行元数据另行生成。
  - 一次性暂存目录套件结果见 [v2-workflow-test.md](https://github.com/calvinfungcn/engrelay/blob/v2.4.1/docs/reviews/refine-v2-checkpoint-cross-wp-and-wait-ux/v2-workflow-test.md)。虚构目录演练见 [behavior-drills.md](https://github.com/calvinfungcn/engrelay/blob/v2.4.1/docs/reviews/refine-v2-checkpoint-cross-wp-and-wait-ux/behavior-drills.md)。这些检查不证明外部宿主加载。

## 2.4.0 — 2026-12-13

- EngRelay v2 `finish` 连续执行与可选聚焦（`harden-v2-finish-continuous-execution`）：
  - 反早退：调用 `do`/`finish` 即授权在同一会话内完成全部本机可实施任务与隔离/针对性测试；严禁在仅做只读调研或调查笔记、零产品改动后写 `Checkpoint` 并输出自指 `Command`，与本机实施无关的外部/现场环境缺项必须记为 `⚠️`（其 `tasks.md` 保持未勾）而不得阻断本机代码。无 `board.md` 时，`> L`/跨仓改走 `plan` 只是前置建议，绝不构成实施中途停工的理由。
  - `Checkpoint` 与 `Wait` 边界：`Checkpoint` 仅用于用户显式暂停或真实额度/上下文告急（续跑用 `do`/`finish`，不触发审查）；真实 `NEEDS_CONTEXT`（无法从本地源码、DDL、OpenSpec 或测试推导的业务/契约冲突）或关键前置缺失必须列出 1–3 个具体待拍板选项并输出 `Command: Wait`，严禁回吐自指 `finish`/`do` 空转。
  - 可选聚焦 `finish [<change-id>] [scope: <selector>]`：`scope:` 前缀强制（禁用裸 `WP-` 简写）。聚焦运行仅闭合范围内验收（绝不强刷 `100%`、绝不勾选范围外/`⚠️` 项），范围内阻塞继承与 Reopen-on-Edit 仍然生效，`CURRENT` 仍为单行 `<change-id>`，且额度断点卡（及只读沙箱兜底待镜像卡）原样保持 `Command: finish <change-id> scope: <selector>`；闭合后才单独输出推荐剩余工作的卡（`finish <change-id>`；仅剩外部/授权项时 `Wait`；整变更全部闭合时 `none`）。
  - Fail-Closed 参数解析：所有不带 `scope:` 的裸标识（含 `WP-04`、`WP-99` 或拼写错误）一律只按 `<change-id>` 解析且活动锚点优先，未知裸标识零写入停机（含 `CURRENT`）并输出 `Command: Wait`，绝不静默回退 `CURRENT`，也绝不读作 `<selector>`。
  - 双语文档：`payload/docs/ai-collaboration/v2/README*.md` 与根 `README*.md` 同步 `scope:` 语法、剧本 F（本机连续推进、聚焦 `scope:`、`Checkpoint` 与 `Wait` 边界）、Fail-Closed 解析说明与 `finish` 速查行。
  - Round 1 独立变更审查（`FIX REQUIRED`）修复：通用（非聚焦）`finish` 收口分支改为仅直接关闭“实际已满足”的验收（空门禁 `S` 且检查通过）——只勾对应 `tasks.md`、按实际闭合权重刷新 `board.md`，仅当全部验收闭合才到 `100%` / `Command: none`；未跑的现场/外部检查绝不计为通过，无待审本机成果且只剩外部/授权项时保持未勾并输出 `Command: Wait`（`Gate` 写明缺项）。见 `RULES.md` §3b.5/§6.1 与 `SKILL.md` `finish` 第 5 步。
- EngRelay v2 `review change PASS` 直接闭合验收优化：
  - `PASS` 直勾收口：独立 `review change [<change-id>]` 输出 `PASS` 时现可直接勾选已完全满足的 `tasks.md` 条目并同步刷新 `board.md`（更新 `Progress Ledger`、WP `Status`、Mermaid 节点与实际闭合百分比，严禁强刷 `100%` 或勾选 `⚠️`/范围外项），与 WP 级 `review` 对齐且同样绝不修改产品源码、配置、测试、`proposal`、`design` 或 `specs`（在 `FIX REQUIRED`、`[~] blocked` 或 `(a)` 后仍严禁回写）。`Next Step` 在全单闭合后直接输出 `Command: none`，若被审范围外仍有本地工作则输出 `finish <change-id>`，仅余外部/授权项输出 `Command: Wait`，仅在审查处于只读沙箱无法写入 `tasks.md`/`board.md` 时才保留 `finish <change-id> [scope: <selector>]` 镜像兜底（同步更新 `RULES.md` §3b.5–6/§6.1/§7.2–3、`SKILL.md`、`openspec/specs/engrelay-v2-relay/spec.md`、双语 `v2/README*.md` 与根 `README*.md`）。
- 核心规则与 Skill 合计 132/150 行，v2 安装仍为 10 个文件。
- 发布验证范围、独立演练和已知限制见[发布记录](https://github.com/calvinfungcn/engrelay/blob/v2.4.0/docs/reviews/harden-v2-finish-continuous-execution/release.zh-CN.md)。

## 2.3.0 — 2026-12-12

- 最终干净发行包验证、发行清单与限制记录在[2.3.0 发布准备说明](https://github.com/calvinfungcn/engrelay/blob/v2.3.0/docs/reviews/add-v2-finish-closeout-command/release-preparation.zh-CN.md)。

- EngRelay v2 新增 `finish [<change-id>]` 整单收口与无 `plan` 直出执行（`add-v2-finish-closeout-command`）：
  - 在统一 `engrelay` Skill（`RULES.md` §3b 与 `skills/engrelay/SKILL.md`）加入 `finish [<change-id>]`，将 `<= 60` 行执行摘要与可选 `<= 15` 行额度 `Checkpoint` 写入隔离运行态 `.ai/relay/<change-id>/finish.md`。
  - 同时支持规划后整单收口（完成剩余任务并就地修复跨 WP 联调缺陷）与无 `board.md` 的直接实施；无看板时严格继承 §1 `H` 分类下限（鉴权、安全、资金、数据完整性、跨系统契约、迁移或发布门禁必为 `H`，严禁降级为 `M` 或 `S`）与 `> L` / 跨仓改走 `plan` 指引。
  - 新增**就地修复重开（Reopen-on-Edit）**：若 `finish` 修复波及既有 `[x] done` 上游验收，在暂停 `Checkpoint` 或转入 `review change` 前必须**仅重开受影响验收**（`board.md` 表格 `Status` 恢复 `[~] in_progress`、刷新 Mermaid 节点、从顶部 `进度估算` 扣减权重、在 `Progress Ledger` 将旧 `PASS` 标为已失效但保留历史计数与失败签名，并撤销受影响 `tasks.md` 勾选），要求后续 `review change` 同时覆盖上游修复与剩余任务。
  - 强化 `PASS` 镜像与续做护栏：仅当全部验收已被输入匹配的独立 `review change PASS` 覆盖并闭合时才走纯镜像收口（不动代码、`Command: none`）；面对部分 `PASS` 时先闭合已覆盖子集（严禁强刷 `100%`）并继续实施未覆盖的剩余未完成任务，同时按实际改动重评受影响证据/重开与审查门禁（`PASS` 后输入漂移拒绝镜像；`H` 级仅凭自检不可关闭）。
- 接力手感与路由优化：
  - 末包主荐 `finish`：当 `board.md` 仅剩最后 1 个就绪 WP 时，`Next Step` 主推荐 `Command: finish <change-id>`、备选 `Alternate: do <change-id> <WP-XX>`；`review proposal PASS` 增补 `Alternate: finish <change-id>`。
  - 执行车道一步 `(a)` 授权即修对比审查车道只读停机：`review` 会话收到 `(a)` 后仍只记录并停机；执行车道（`do` / `finish` / `fix`）在会话内明确收到 `(a)` 时，保留原累计计数记录后当场完成受限修复再转独立审查。未授权 `[~] blocked` 仍严格零写入拒绝（`CURRENT` 不变）并输出 `Command: Wait`。
  - `do` 防自指路由：当 `do <change-id> <WP-XX>` 因上游 `WP-YY` 缺陷拒绝跨包改码时，导向 `do <change-id> <WP-YY>`（`Alternate: finish <change-id>`）或 `Command: Wait`，严禁输出自指 `Command: do <change-id> <WP-XX>`。
- 只读 `doctor.ps1` 与双语文档：新增 `.ai/relay/*/finish.md` 的 `Safe-Path` 只读扫描（`Finish closeout records found=...`）与无看板直出 `CURRENT` 识别（`Active relay change=<id> (valid: direct finish, no board)`），重解析点/软链严格零写入退出 1；同步 `v2/README*.md`（8 命令速查表、最新 Mermaid 流程图与实战剧本）及根 `README*.md`。
- 行数预算：`RULES.md` 66 行加 `engrelay/SKILL.md` 65 行合计 **`131/150`** 逻辑行；`agent-rules.md` 仍为 `10/18` 行；v2 10 文件固定投影不变。
- 发布前工作树证据：在最终 `payload/` 规则、脚本与文档落盘后，使用一次性 `git archive` 叠加工作树文件的 staging 包运行 `test-v2-workflow.ps1`，Windows PowerShell `5.1.26100.9818`（`62 次调用 / 48 项断言`，非管理员文件符号链接跳过）与 PowerShell `7.6.10`（`64 次调用 / 48 项断言`）均通过，且 `test-workflow-profiles.ps1` 在两台宿主均通过（各 `83 次调用 / 32 项断言`；根目录 `snapshot.json` 未改动）。`%TEMP%` 虚构夹具独立子代理演练记录见 [2026-12-09-drill.md](https://github.com/calvinfungcn/engrelay/blob/v2.3.0/docs/reviews/add-v2-finish-closeout-command/2026-12-09-drill.md)。外部宿主加载仍未在本机验证。

## 2.2.0 — 2026-12-04

- EngRelay v2 `plan` 拆包粒度与看板可视化：明确 `L` 为单仓内聚且可独立有界审查的里程碑上限（`可断点` 允许靠 `<= 15` 行 `Checkpoint` 跨多个额度窗口接力，而不横切为局部串行 `H` 碎包），建议拆为 2–5 个粗粒度里程碑 WP；跨仓/多阶段/可隔离 `S` 子集或无法有界审查的 `> L` 巨包仍必拆且严禁改标 `L` 规避；明确单仓连续实施配合独立 `review change` 与 §7.3 镜像收口。
- 看板 `占比` 与依赖状态图：`templates/board.md` 与 `RULES.md`/`SKILL.md` 新增总和恒为 `100%` 的整数 `占比`（`Weight`，建议 `5%` 步长；顶部进度仅累加 `[x] done` WP；重规划重新配平且不影响审查门禁），以及 WP ≥ 3 或存在依赖时的极简 `mermaid flowchart LR` 依赖与状态图（表格 `Status` 与 `占比` 为唯一权威；关闭 WP 或 §7.3 镜像时同步刷新三处）。
- 双语指南完善（`payload/docs/ai-collaboration/v2/README*.md` 与根 `README*.md`）：补充 `/engrelay` / `$engrelay` 7 命令速查表、修正后的命令链 Mermaid 流程图（涵盖断点自循环、Risk `S` 空门禁续做、两轮 `[~] blocked` 熔断及可选 `review change`）与实战剧本。
- 行数预算：`RULES.md` 56 行加 `engrelay/SKILL.md` 58 行合计 **`114/150`** 逻辑行；`agent-rules.md` 仍为 `10/18` 行。实施期间，v2 10 文件固定投影以及 `manage.ps1`、`update-snapshot.ps1`、`doctor.ps1`、Full、Lite 的行为和受跟踪的 `snapshot.json` 均未改动。发行准备会更新版本元数据并生成匹配快照；清单机制本身没有变化。
- 发布前工作树证据：在补齐 `v2/README*.md` 流程图后重新构建一次性 `git archive` 叠加工作树文件的 staging 包，`test-v2-workflow.ps1` 在 Windows PowerShell `5.1.26100.9818`（56 次调用 / 46 项断言；非管理员文件符号链接跳过）与 PowerShell `7.6.10`（57 次调用 / 46 项断言）均通过，并完成涵盖粗粒拆包、§7.3 连续直出收口以及真实拆分与合并重规划的虚构夹具与独立子代理演练（见 [2026-12-04-drill.md](docs/reviews/refine-v2-plan-granularity-and-guide/2026-12-04-drill.md)）。因未改包管理器与 Full/Lite，未重跑其余历史套件；外部宿主加载仍未在本机验证。

- 最终干净包验证、发行清单与限制见 [2.2.0 发行准备记录](https://github.com/calvinfungcn/engrelay/blob/v2.2.0/docs/reviews/refine-v2-plan-granularity-and-guide/release-preparation.zh-CN.md)。

## 2.1.0 — 2026-11-27

- EngRelay v2 变更级接力：统一 `engrelay` Skill 新增 `review proposal [<change-id>]`、`fix proposal [<change-id>]`、`review change [<change-id>]` 与 `fix change [<change-id>]`。报告为追加式，固定位于 `.ai/relay/<change-id>/review-proposal.md` 与 `review-change.md`，跨轮保留历次轮次与失败签名。
- 写入限制：变更级审查只写入自身报告与允许的 `.ai/relay/CURRENT` 指针，从不修改 `tasks.md`、`board.md`、OpenSpec 或产品文件。`fix proposal` 只改 `openspec/changes/<change-id>/*`。`fix change` 修复已确认缺陷，映射验收全部满足时可更新 `tasks.md`，从不写 `board.md`，也从不自动提交、归档或发版。账本行与 WP 表格状态由下一次 WP 会话按最新报告 verdict 同步；范围覆盖同一映射验收的 PASS 满足其独立门禁，WP 据此收口，无需再次审查。
- 同一验收的继承：变更级对某验收的 `[~] blocked` 会延续到 WP 的 `do`，WP 级阻塞也会延续到变更级审查，两者共用一个累计计数。无关验收不会被合并。
- 两阶段目标解析：先只读确定身份，再在任何写入前完成准入（报告存在、最近一轮不是 `PASS`、无未授权或继承的阻塞、harness 已核验）。被拒绝的调用保持 `CURRENT` 字节不变或仍不存在，且不写入任何文件。
- `Next Step` 卡保持五行正文。修复被拒时，卡片指向对应的 `review ...` 命令，或使用 `Command: Wait`。
- `doctor.ps1` 保持只读，并在 `board.md` 出现前识别变更审查指针（`Active relay change=<id> (valid: change review, no board yet)`）。其他缺少 `board.md` 的指针报告 `Active relay pointer stale`。重解析点与路径越界会被拒绝。
- 双语 README 与 v2 文档说明四个子命令、固定报告路径、写入限制及零写入拒绝。
- 行数预算：`RULES.md` 55 行加 `engrelay/SKILL.md` 58 行（原始 113 行，非空行 88 行），在 ≤ 150 行限制内；`agent-rules.md` 为 10/18 行。
- 发布前工作树证据：Windows PowerShell 5.1.26100.9818 上 `test-v2-workflow.ps1` 为 56 次调用 / 46 项检查（文件符号链接用例因需提升权限而跳过，目录 junction 用例已执行）；PowerShell 7.6.10 上为 57 次调用 / 46 项检查。两台宿主上的 `test-workflow-profiles.ps1` 各为 83 次调用 / 32 项检查。每台宿主均使用由 `git archive` 加工作树文件构建的一次性测试包。`%TEMP%` 中的虚构演练由独立子代理会话完成，覆盖提案与变更闭环、锚点解析、同验收继承与隔离、准入拒绝及候选停止；见[演练证据](https://github.com/calvinfungcn/engrelay/blob/v2.1.0/docs/reviews/add-v2-change-review-relay/2026-11-27-drill.md)。这些是发布前工作树结果，并非最终干净发行包结果。最终干净包验证及限制见[发行准备记录](https://github.com/calvinfungcn/engrelay/blob/v2.1.0/docs/reviews/add-v2-change-review-relay/release-preparation.zh-CN.md)。外部 Codex、Cursor、Claude 宿主加载仍未经验证。

## 2.0.1 — 2026-11-25

- EngRelay v2 接力手感：审查会话只能写当前变更的 relay 目录、允许范围内的 `.ai/relay/CURRENT`，以及验收已全部满足时的 `tasks.md`。`FIX REQUIRED` 和已记录的 `(a)` 只留在审查记录里；修复会话执行 `do <change-id> <WP-XX>`，同一审查会话可以继续复核。
- `plan`、`do`、`review` 结束时输出 `Next Step` 卡。正文固定五行（`Primary`、`Command` 或 `Wait`、`Axes`、`Gate` 或恢复条件、`Alternate` 或 `none`），没有备选时也不缩短。只有一个首选动作，被复制到其他会话的命令带提案名。未获授权的产品或上限阻塞，以及尚未核验恢复条件的环境阻塞，对该 WP 使用 `Command: Wait`。
- Rules 中的 Command 字段明确允许在完成且无后续命令时填写 `none`，同时保留可执行命令和 `Wait`。
- `doctor.ps1` 只读校验单行 `CURRENT` 指针，不创建、修复或删除该文件。测试夹具使用非递归 `[IO.Directory]::Delete` 清理 junction。
- `.ai/relay/CURRENT` 是单行活动提案指针。显式提案名锁定本次调用，并在首行回显 `Change: <change-id>`。有效指针供简写解析；指针缺失或失效且有多块看板时列出候选。该文件不激活流程。`doctor.ps1` 只读检查，不创建、不修复、不删除它。
- `RULES.md` + `engrelay` Skill 合计 89/150 行。`agent-rules.md` 仍为 10/18 行。
- 最终干净包检查前的实施验证：Windows PowerShell 5.1.26100.9818 与 PowerShell 7.6.10 各自在独立的一次性工作树包上运行 `test-v2-workflow.ps1`（47 次调用 / 44 项检查）和 `test-workflow-profiles.ps1`（83 次调用 / 32 项检查）。测试包由此前归档叠加当时的包文件生成，两个测试不共用同一包，因为 profile 测试会临时移走一个未选用的源文件。另在 `%TEMP%` 完成双会话复用、`Next Step` 卡和 `CURRENT` 解析的虚构演练。这些是实施阶段检查，不是最终发行包检查。
- 最终干净发行包的验证范围及限制见[2.0.1 发行准备记录](https://github.com/calvinfungcn/engrelay/blob/v2.0.1/docs/reviews/refine-v2-relay-ergonomics/release-preparation.zh-CN.md)。

## 2.0.0 — 2026-11-24

- **EngRelay v2（`WorkflowProfile=v2`）**：新增面向 OpenSpec 与多平台小额度订阅的极简跨平台接力配置（`payload/docs/ai-collaboration/v2/` → `docs/engrelay/`）：
  - `RULES.md` + 统一 `engrelay` Skill 合计硬上限 ≤ 150 行（实测 `74/150`；`agent-rules.md` `10/18`），全部 100% 原创 MIT 许可编写。
  - 三动作闭环（`plan`、`do`、`review`）：正交的风险门禁（`S|M|H`）与显式审查触发（不由 `C1–C5` 触发）、`C1–C5` × `XS|S|M|L` × `可断点|建议连续` 评估、≤15 行无仪式断点、按需定向权威查阅与完整跨仓 diff 边界、区分 `review PASS` 与验收完成及 `⚠️` 下游具名承接、两轮硬断路器拦截修复引入的 P0/P1 回归、以及跨拆分/重规划保留未完成验收累计历史。
  - **破坏性变更（新安装默认配置）**：`scripts/manage.ps1` 对未安装项目默认安装 `v2`（仍保留 `optional` 与 `SkillTarget=none`），支持 `v2` 单一宿主 `engrelay` Skill 复制、保留 `docs/engrelay.config.md` 与 `.ai/relay/`，并保持既有 `full`/`lite` 安装不隐式转换。
  - 新增只读 `v2` `doctor.ps1`、Full doctor 对 `v2` 的转发、`update-snapshot.ps1` 的 `v2` 固定源投影检查，以及 `scripts/test-v2-workflow.ps1`。
  - 验证范围与限制：已在 Windows PowerShell `5.1.26100.9818` 与 PowerShell `7.6.10` 下使用一次性完整测试包通过 `test-v2-workflow.ps1`（37 次调用 / 34 项检查）、`test-workflow-profiles.ps1`（83 次调用 / 32 项检查，未传 `-OriginalRoot`）、`test-human-doc-lifecycle.ps1`（5 项）、`test-public-package.ps1`（2 项通过 / `frozen-161` 跳过）及 PS 5.1 `test-lite-state.ps1`（121 项），并完成一次性虚构 `v2` 演练（含独立只读子代理两轮验证及独立可写第二会话基于 ≤15 行断点接续 `do`）；外部宿主加载与真实跨平台额度切换尚未在本机实测。

## 1.11.3 — 2026-11-23

- Full 增加成果就绪与分层检查：责任角色在授权范围内围绕约定的可观察成果连续实施，在复核节点前执行直接相关的开发检查并聚合修复。明确区分开发检查、受控试用与最终验收。受控试用说明已支持范围与未验证事项，不自动视为通过，也不增加负责人审批门槛；触及真实设备、资金、生产数据或外部部署的危险路径须先修复、禁用或在获授权的隔离条件下限制；H 级所需独立代码审查与修复后独立验证不能被跳过。
- Full 增加重复往返聚合整理：针对同一未完成的映射验收，连续两轮实际修复与独立复核后若仍计划开展下一次正式修复或复核，责任角色在进入下一轮前在既有记录内简短整理已确认改善、剩余阻碍及最小聚合修复与证据计划。整理不构成 verdict，不递增 Review round，不改写审查历史，也不增加默认审查上限或自动停工；一旦记录，在发生两次新的实际往返前不重复触发；与既有停滞分析重叠时合并满足；有限授权上限与人工接力保持适用。
- 缺陷分流与证据失效：真实风险（安全、身份、并发、数据、资金、业务契约）不得降级或假称通过；无显式提前或立即独立复核要求的项目机械格式修正与相关修复及后续检查合并，不单独制造正式往返；改动影响输入或覆盖行为时使旧证据失效，未受影响的相符证据继续复用。
- 入口与目标指令：保留 start 与 continue 的语义区分；目标型指令授权在范围内实现成果，但不跳过明确要求的独立审查或人工接力；显式指定单角色执行时完成授权工作后停止，不自动执行下一角色，仅在派发后继角色时准备交接与人工转交提示，保留干净关闭与负责人等待路径。
- Lite 在既有 Executor/Reviewer、队列、lite-1 字段与人工接力规则内同步成果就绪、受控试用与两次往返整理原则。
- 同步根 README、操作指南与变更日志的双语版本及虚构示例。验证限制：使用虚构可丢弃夹具的结构、静态与场景检查；不证明宿主遵循、运行时 token 节省或业务验收。

## 1.11.2 — 2026-11-17

- Full 明确人工 Agent 接力：准备并保存下一角色交接，然后停止，不执行该角色。生成命令不能一边要求交接，一边禁止准备派发。
  真正等待负责人决定时，`awaiting-owner-decision`、`Human Action Required: awaiting-decision` 与 Owner Decision Brief
  必须一致；人工接力仍为 `none`，因为它不需要业务决定或环境准备。未新增字段、验证器或运行逻辑。验证限制：契约与文档检查不证明宿主遵从。
- Full 增加共享的任务范围依据规则：Task Intake 与实质范围更新保留最小的已确认请求、决定或规范引用，区分整体目标、
  当前角色职责及实际授权，并标明推断。仅设计的指令不会撤销既有实施授权，缺少命令既不是禁止也不是授权。来源或映射
  冲突交由 Chief Designer 作最小核对，不新增 Design Review。规范 start/continue Skill、角色提示、模板、交接 schema、
  Agent 规则与操作指南统一引用该规则；未新增字段、台账、审批、验证器或运行逻辑。验证限制：仅为虚构的结构与静态检查，
  不证明宿主遵循或业务验收。

## 1.11.1 — 2026-11-17

- Full 明确设计到实施接力：设计角色结束本身不会关闭 Execution Batch。本批仍映射的已授权实施派发给实施角色；
  仅在有证据表明为独立设计交付时，才可连同父级剩余范围与一条可复制的接续请求关闭该设计批次；
  漏映射已授权实施的纯设计映射退回 Chief Designer 作最小核对，不因此新增 Design Review 或审批。
  关闭批次指引、Task Intake、角色卡、模板与操作指南统一遵循一条共享规则；未新增字段、状态、审批或运行逻辑。
- 验证限制：仅覆盖虚构路由、结构、锚点及聚焦的证据对应检查；不证明宿主始终遵循、宿主加载或业务验收。
  Lite 与验证器行为未变。

## 1.11.0 — 2026-11-15

- 审查额度不再仅凭计数阻断常规路由（对既往“默认三次即停止”属破坏性语义变化）。`Review round` 达到 3 或以上本身不阻断
  Agent 派发或可执行 `continue`；仅当本批存在有效的结构化 `review-budget-extension` 行时，才按
  `from <= Review round < through` 限制这些路由；格式错误、错批、低于 `from` 或达到 `through` 的行都会阻断。
  既有字段名、负责人决定等待与历史计数保持不变。依赖旧默认停止的交接在完整升级验证器与受管入口后路由可能不同；
  新旧包混用可能冲突，须由项目协调。
- 新增同一发现无进展规则：连续两轮修复与独立复核均无新的已核对证据缩小根因或消除阻碍，且该发现没有已独立验证的实质改善时，暂停该发现的重复循环，
  先做一次技术分析；其中可在既有授权内执行的处置照常推进，仅授权、业务、风险或实质成本问题交负责人。未新增数字上限、字段或状态。
- Lite 拒绝换行后的损坏或已到期结构化 `review-budget-extension` 授权（适用于派发与可执行继续）；普通文字、围栏示例及下一字段不授予也不限制额度。
- Full 技术处置指引不再把固定单修复循环强制导向 `REVISE`、`STOP` 或 `SPLIT`：可在既有授权内执行的原范围处置交回责任角色；`REVISE` 仅用于实质设计修订；有限上限与确认停滞的限制保持不变。
- 澄清在人工接力下，对已授权父提案的关闭后接续指引。
- 环境与证据：不可用的环境或未验证入口记为带恢复条件的缺口；不依赖该环境的已授权工作照常推进；环境与输入未变化时不重复派发已记录受阻的依赖验证；模拟结果不证明真实认证或数据入口。
- 上下文与能力提示：交接只携带最小路由与缺口，角色只读取其实际动作触发的段落；环境缺口不作为实施者的低分依据；旧交接缺少能力行仍有效，工具、模型与推理强度由用户选择。
- 验证限制：验证器与夹具检查仅覆盖结构，使用虚构的可丢弃目录；不证明宿主遵循、审查者独立性、业务验收或 token 节省。

## 1.10.4 — 2026-11-07

- 新 Full 任务在正式 Agent 派发时默认采用跨平台人工接力：保存、回读并预期核对交接后结束本轮，
  交接附顶部人工转交提示引用块，提供适用能力档位（C1–C5）建议与可复制指令；禁止自行通过子代理、
  CLI 或 API 启动下一角色。若任务约束中明确授权跨角色自动推进且宿主支持，则按授权自动前进。
  同角色微步骤及已由用户启动的可执行 `continue` 直接顺序执行，不强制每步暂停。
- Lite 支持在任务约束或项目配置偏好中明确选择人工接力，保留已批准就绪队列的默认顺序执行；保持
  11 个 lite-1 字段及既有枚举不变。
- 明确 `Human Action Required: none` 表示当前无业务决定或即时环境等待，不能证明无需人工转交；
  如实披露旧版机器消费者的误读局限。提供共享工作区与非共享／只读工具的最小安全接续路径，说明不同
  工具平台不构成独立审查。
- 这些规范与说明修改不保证全宿主 Agent 运行时遵从或 token 节省。

## 1.10.3 — 2026-11-06

- 关闭答复说明有证据的结果、剩余或未知范围、无下一角色及适用下一步。明确授权的后续工作
  在同会话进入既有 Task Intake，保留旧关闭、累计审查计数和有限额度。
- Full 入口及共享规则按实际路由读取参考，保留项目指令、新 Agent 刷新、来源恢复和边界校验。
  Operator Command 骨架为六项。Lite 保留自身批准队列，无可执行项时给出状态及 Lite 下一步。
- 这些指引修改不证明全宿主 Agent 遵从或 token 节省。

## 1.10.2 — 2026-11-03

- 明确 Full 与 Lite 跨配置的审查收敛、证据质量及关闭后边界：保留归档前覆盖全部授权验收、
  最终差异、兼容性、证据对应、文档及交付隐私的完整独立审查，一次聚合发现且不因先前 PASS 跳过；
  换名继续同一未完成验收保留实际累计计数，不重置额度；到限或关闭后授权的单次审查仅核对该有限范围，
  不自动授权三轮新修复。
- 强化声称入口、输入、环境与实际结果的证据对应（旧版本上传成功不能证明 FileId 成功；不足记未验证）。
- 有界复核复用未变输入的相符证据；共享契约变化或证据失效时沿因果影响扩大检查。
- 强化审查产物及待提交副本交付隐私，采用虚构别名、计数勘误及最小脱敏，不输出含私有值的差异。
- 有界归档核对按规范同步及产物影响定级，通过即结束，全局检查中的其他历史失败分别说明。
- 交付质量评价增加返工归因说明（实施、修复、证据判断、审查产物或未知），不将未知原因或报告自身泄露归咎于实施者。
- 五类有界虚构 Agent 场景均记录了实际观察：错误证据、局部脱敏复核、共享契约变化导致的影响范围扩大、关闭后或额度受限的审查，以及有界归档核对。这些观察不声称业务行为、包安装、新的 Lite 会话隔离结果、全宿主遵从或固定 token 节省。
- 增加源码专用的首次交接样例、双语指南和固定 OpenSpec 演练。两次修复后的
  内部 A/B 演练均在 Windows PowerShell 5.1 和 PowerShell 7 上完成本地 S 级关闭；
  先前部分完成的演练及失败尝试均保留记录。受影响的样例行为经过独立审查，
  累计审查历史保持连续。这不证明外部 G0、十分钟内完成、宿主加载或全宿主遵从；
  外部 G0 尚未完成。该样例仅存在于源码。

## 1.10.1 — 2026-10-30

- 加强 Lite 校验：可执行的 `continue` 和 dispatch 均遵守累计审查额度；有效等待、关闭及有限负责人授权沿用现有行为。
- 来源元数据仅从围栏外读取；命令须是实际动作小节中的唯一完整闭合 `text` 代码块。拒绝更长任务 ID 前缀及跨真实 H1 小节借用的命令，并保留 `text` 信息字符串的大小写不敏感兼容。格式正确的既有命令继续有效；此前误通过的格式错误交接可能会被拒绝。
- 修正 Lite 发布状态说明，同步配套的中英文人类阅读指南。
- Lite 聚焦套件在 Windows PowerShell 5.1 和 PowerShell 7 上分别通过 97/97；独立审查另有 24 次命令边界调用通过。这些检查只覆盖所述输入，不证明真实 Agent 遵从、宿主加载、业务验收或部署。

## 1.10.0 — 2026-10-25

- 对齐 Full start／continue、Common Preflight 与 Lite 阅读指引：同一会话复用已知未变的资料；新 Agent、上下文缺失、输入变化或规则疑问时重新读取。强制模块指令及已触发 Skill 仍适用。
- 增加 Lite 项目可选的工具、模型、推理、已有评审启动方式、限制与隔离偏好。留空或不可用的条目不阻塞工作、不授予权限，已有项目实例不被覆盖。
- 实施与修复交付的既有 Code Reviewer 及修复复核结论默认附建议性 1–5 分（或 `not scored`），最终回复简短复述；不新增审查、字段或文件。
- 操作指南增加有界证据示例（外置输出、单次最小取证、计数勘误、完全只读返回），Lite 队列增加完成行与整理示例，整理不自动搬迁。
- 证据示例使用虚构样本。此前第三期有界 S/M/H 与队列演练有调用证据。本次 context/feedback
  改进另有一个 S 接续和一个正常 M 实施接受独立审查；固定输入证据仅使用文本。这不证明全宿主遵从、
  token 节省、业务验收或因果改善。

- 共用受保护管理器增加固定 Lite／Full 配置、v2 清单、可信 v1.9.6 Full 升级转换
  及 Lite 项目配置保留。
- 增加 Lite 短规则、模板和只读状态／诊断工具，保持运行态隔离、独立审查、累计
  上限及明确来源核对。
- 新安装仍默认 Full，已有安装保持配置；拒绝隐式切换、私人 Lite 自动 Adopt
  及不支持的发现目标。
- 原 v1.9.6 管理器拒绝 v2 清单。保留对应管理器及恢复材料；Upgrade、重复
  Install 和 SetMode 不切换配置。Lite 仅支持 SkillTarget none，不提供进程
  自动唤醒或未完成任务自动迁移。
- 增加聚焦 PowerShell 5.1／7 子进程夹具，完成实际 Agent 的有界 S/M/H、交接
  与队列演练。独立实施验证及最终审查通过。16 次生命周期进程覆盖两个
  PowerShell 宿主下 Full／Lite 的 Install、CheckVersion、Status 和 Uninstall；
  诊断零写入，卸载保留项目自有内容。
- 仅对匹配输入复用先前的升级／拒绝和保护证据。已观察宿主上的虚构样本不证明
  全宿主／模型遵从、业务验收、零遗漏、token／延迟节省或因果改善；86.3% 比较
  仅涉及 AGENTS.md 静态字节。实际提交的干净导出与匹配快照须另有证据；本条目
  不证明宿主加载、提案归档或发布已完成。

## 1.9.6 — 2026-10-21

- 在 Chief Designer Focus 与 Implementation Engineer 的投入实质变化说明中，增加对唯一共享定义 `README.md#optional-sizing-and-effort` 的单行锚点引用，让需要估算的角色无需扩大必读清单或复制区间表即可到达共享指引。
- 将 `ai-collab-start` 第 4 步措辞统一为 `Initial role`（替代 `the first role`）。
- 开展精益规则与估算可达性场景（S1–S7）的有界试点取证，记录实际 Agent 观察、必读上下文体量与工具调用，为 P2 和上下文精简提供决策输入。
- 第 7 轮独立审查通过；累计审查历史仍为 7/7，未重置。P2 过程统计与上下文精简仍待决定。主宿主 S5–S7 样本无法运行，使用了 Codex 替代样本；候选版本与基线均能找到既有估算指引。有限样本不证明性能提升或因果效果。

## 1.9.5 — 2026-10-20

- 将能力建议行设为新 Agent 派发的必需输出：交接 `Current Status` 首行给出 `Cn` 档位，最终回复复述同一档位。该值仍是建议而非门槛；旧交接缺少该行仍有效，不回填。入口 Skill、Common Preflight、操作指南及两版 README 已同步说明。
- 在 Process Metrics 中新增可选粗略规模（产品源码 L1–L5）与人工投入说明，并说明进展依据新增证据而非交接次数；规模不作为路由门槛。
- 消除 README 与操作指南中能力行可省略的歧义。
- OpenSpec 导航确认 `improve-lean-progress-and-capability-handoff` 变更；自动过程统计仍暂缓。
- 独立审查结果为 PASS，CR-01 已验证。运行态校验器与管理器字节未变；本次未重跑历史测试套件。

## 1.9.4 — 2026-10-19

- 收窄来源匹配恢复：候选仅限审查索引链接的审查记录，以及 live 交接（含 Next output files）或当前任务按路径点名的结果或响应文件，不扫描目录。新容器若缺少真实的前序 SHA256，报告为缺少证据，不作为待应用恢复；只有旧版索引链接审查记录与旧版响应交接保留无指纹兼容分支。一个批次最多恢复一个待应用转移，同批候选存在冲突或缺证据时一个也不恢复。
- 规范角色规则新增计划结束会话与长检查检查点：即使角色不变，计划结束同一角色会话也是交接边界；长检查可保留一个外置日志检查点，并说明检查尚未通过。
- 项目采用指南说明受管块外的项目自有历史声明：由项目内协调，包更新不改写这些内容。
- 已应用判定比较转移动作对应的 Routing 段与动作段（Operator Command、Current Status（含 Continuation Command）、Owner Decision Brief，或 Review Or Task State Impact），比较前统一换行符并按围栏感知读取段落。同一修订号下的差异判为冲突；两个或以上待应用候选判为冲突。
- 接管可执行 continue 时记录实际 Current agent 并递增 `State revision`，使被取代的转移判为 advanced，不会被重放。
- 只读子代理结果由仍活跃且获准写入的 Agent 直接发布，或先在批次专用结果路径中保存为恢复容器；既有结果文件从不覆盖，写入者的回复中须说明发现。
- 恢复容器的外层围栏比其中任何反引号序列都长。
- `agent-rules.md` 与生成的托管标题改为描述所选 ai-collaboration 工作流，不再称为旧版执行。托管块替换算法未变；既有托管块在官方升级重新生成前保留原标题。
- Windows PowerShell 5.1 与 PowerShell 7 各通过恢复夹具演练 47 项，最终独立复核各通过定向检查 17 项。运行态校验器与 v1.9.3 相同，未为本次协议改动重跑其历史全套；夹具检查不证明真实 Agent 或宿主遵从。

## 1.9.3 — 2026-10-19

- 明确交接落盘：正式派发列出可写交接产物，不擅自增加无来源的 `.ai/` 写入禁令；
  真实边界会保存、回读并校验；只读子代理结果由仍活跃且获准写入的 Agent 落盘，
  若无此类 Agent，则保留完整响应交接。
- 对同批次审查或响应交接比 live 文件更新的情况，新增按来源匹配的恢复：依据指纹与
  修订号恢复，不重新计数或重放审查结论。
- `validate-runtime-state.ps1` 新增可选预期参数（`ExpectedBatchId`、`ExpectedNextAction`、
  `ExpectedNextRole`、`ExpectedReviewRound`、`ExpectedStateRevision`）。不传这些参数的
  既有调用保持原行为；新版边界须核对已决定的值。
- 这些变化只增加结构与所给值的检查及文档化流程，不唤醒进程、不认证日志、不证明宿主
  遵从，也不构成业务验收。
- Windows PowerShell 5.1 与 PowerShell 7 均通过完整校验套件 262 项、预期状态检查
  33 项和恢复协议演练 43 项。旧无指纹恢复分支仅作静态审查；这些检查不证明真实
  Agent 或宿主遵从。

## 1.9.2 — 2026-10-18

- 修复自主接续交接：远期环境预告保持中性，不要求当前人工操作；`Human Action Required`
  概括即时操作；可执行 `continue` 附带自包含的 Continuation Command；具备能力的活跃
  Agent 在现有授权内自主选择本地 CLI/IDE 宿主。真实等待、独立审查和审查上限继续生效。
- 更新规范入口指引、模板、校验器和结构回归覆盖。受影响的校验器套件在 Windows
  PowerShell 5.1 与 PowerShell 7 上各通过 229 项（新增 39 个场景，既有 190 项）；
  OpenSpec 严格校验、空白检查和限定范围的本地链接检查也通过。独立后续审查
  已确认发现的 must-fix 和回复式交接模板一致性遗漏均已修复。
- 这些检查覆盖协议结构与兼容性，不认证自然语言授权、真实 CLI/IDE 遵从、进程自动唤醒、
  真实项目部署或业务验收。

## 1.9.1 — 2026-10-18

- 说明有依据的普通 `accepted` 关闭：先定稿交接输入，对最终输入运行既有结构
  校验器，并将命令、退出码、诊断与输入对应关系记录在外置证据中，不把校验
  输出写回被检交接。在源码 OpenSpec 双语导航增加后续事项表。规则仅为
  Agent 义务，不修改校验器算法或新增机器字段。独立第三轮审查验证了技术修复；
  本批以匹配的外置证据和成功的最终结构检查收敛为普通 `accepted` 关闭。这些
  检查不认证日志真实性、Agent 或宿主遵从，也不代表业务验收。

## 1.9.0 — 2026-10-18

- Agent 派发增加 C1–C5 能力档位建议：在交接 `Current Status` 下显示一行、固定下一角色默认表，并在双语操作指南与 README 提供简短入口；仅供人工选模参考，不新增机器字段、资格门槛或宿主加载证明。
- 在规范模板与 handoff schema 中明确 OpenSpec 点号任务映射和仅引用文件的交接证据；
  检查命令、输出与退出码记录在结果文件中。
- 新增双语首次试用 Quickstart 与 README 入口，涵盖 Git 基线、PowerShell 7、显式激活、
  A/B 交接、两种 Windows 最小排错及可信离线包检查。宿主排错和完整包集合/哈希演练
  仍未实测；这些文档不证明宿主加载或业务验收。
- 为中英文 README 增加功能概览和简短任务流程示例。
- 区分选择性改编的 Compound Engineering Skill 与未捆绑的 Superpowers 引用，
  补充固定提交的 Superpowers 许可来源及再分发声明保留要求。

## 1.8.0 — 2026-10-16

- 将 `ai-collab-start` 作为推荐通用入口，在重要业务歧义时复用既有需求分析职责；保留 `ai-collab-requirements` 的名称、路径与显式需求讨论能力。
- 对照 Compound Engineering 插件提交 `50532b00de523980010d97fe950965b35382a3b7`（相对 v3.29.0 基线的 v3.30.5 比较）选择性同步方法，仅采用 PR 1791、1792、1852 相关规则；不导入整套上游生命周期或传输层。
- 为人类使用与维护说明提供独立中英文版本与互链；英文 Agent 契约不增加中文副本。
- 新增四个部署指南：`operator-guide.md`、`operator-guide.zh-CN.md`、`project-adoption.zh-CN.md`、`host-capabilities.zh-CN.md`；并登记精确的历史布局转换。
- 为公开 v1.7.0/v1.7.1 包登记精确布局转换，并为新增人类指南增加聚焦的受保护生命周期夹具。

经审查的 63 文件候选在 Windows PowerShell 5.1 与 PowerShell 7 上通过聚焦生命周期场景，涵盖升级、内容保留、冲突拒绝与卸载。OpenSpec 严格校验和空白检查通过。这些检查不证明 live Agent 行为、宿主加载、真实项目部署或业务验收。C1–C5 交接能力引导不在本版本范围内。

## 1.7.1 — 2026-10-15

- 首次安装引导展示所选 SkillTarget、目标项目的规范 Skill 路径，以及适用时的发现目录。
- 澄清默认 `none` 安装支持直接规范 Skill 阅读；新 Codex 安装可显式选择 `agents`，`codex` 为兼容保留。
- 保留原有 PowerShell 成功流与退出行为；额外引导使用信息流，可用 `6>$null` 抑制。
- 更新两种语言 README，新增英文维护者起始提示词，并在源码中归档已完成的 OpenSpec 变更与三轮 Review。
- 在 Windows PowerShell 5.1 与 PowerShell 7 上，用可丢弃夹具验证聚焦引导、生命周期保护与 v1.7.0 升级。

宿主加载、真实项目部署与业务验收仍是独立检查。本版本不包含 C1–C5 交接能力引导。

## 1.7.0 — 2026-10-14

- 引入公开 EngRelay 名称与中英 README 版本。
- 保留 ai-collaboration 安装标识与既有受管升级。
- 从拟议公开分发中移除私有项目快照、运行证据、工作站设置与旧 Git 历史。
- 对原创材料适用 MIT 许可证并保留第三方声明。
- 提供完整包清单与聚焦的 Windows PowerShell 5.1/7 证据。

这是 EngRelay 首次公开发布，源自本地 1.6.1 包。更早本地包不作为 GitHub 历史发布表示。包夹具不确立真实项目部署、宿主加载或业务验收。
