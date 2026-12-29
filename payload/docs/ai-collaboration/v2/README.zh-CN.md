# EngRelay v2

[English](README.md) · [规则](RULES.md) · [Skill](skills/engrelay/SKILL.md)

EngRelay v2 是面向 OpenSpec 变更与多平台小额度订阅的极简跨平台接力配置。它以正交风险门禁（`S|M|H`）、难度×体量×占比（`C1–C5` × `XS|S|M|L` × `100%`）、≤15 行无仪式断点和两轮硬断路器，替代繁琐的角色流转与逐次校验脚本。

## 安装

在目标项目之外的完整可信包目录中执行：

```powershell
& ./scripts/manage.ps1 -Action Install -ProjectRoot $project
# 如需同时复制单一宿主 Skill：
& ./scripts/manage.ps1 -Action Install -ProjectRoot $project -WorkflowProfile v2 -SkillTarget cursor
# 如需启用可选可移植 Stop Hook 护栏（none | codex | agy | grok | all）：
& ./scripts/manage.ps1 -Action Install -ProjectRoot $project -WorkflowProfile v2 -StopHookTarget codex,agy
```

未安装项目默认启用 `WorkflowProfile=v2`、`WorkflowMode=optional`、`SkillTarget=none`。已安装 `full` 或 `lite` 的项目在 `Upgrade` 和 `SetMode` 时保留各自原有配置。

## 命令速查表

在 Antigravity / Cursor / Claude 中用 `/engrelay ...`，在 Codex CLI 中用 `$engrelay ...`。已锁定 `.ai/relay/CURRENT` 时可省略 `<change-id>`：

| 命令 | 阶段与角色 | 典型用途 |
| --- | --- | --- |
| `review proposal [<change-id>]` | 提案独立评审 | `plan` 前独立审查提案（含有限可验证性检查）→ 追加写入 `.ai/relay/<id>/review-proposal.md` |
| `fix proposal [<change-id>]` | 提案修订反馈 | 仅修订 `openspec/changes/<id>/*` 并追加反馈（不碰业务代码） |
| `plan <change-id>` | 拆包编排 | 读 OpenSpec + `docs/solutions/`，生成 2–5 个粗粒 WP（`100%` 占比 + 拓扑图） |
| `triage [<change-id>] [target: proposal\|change\|<WP-XX>]` | 异常分诊接管 | `design` / 不收敛阻塞两阶段 Orchestrator 接管（强制 `target:` 前缀；阶段 1 只读 `## Triage` 输出 `Triage-ID` 与方案 A/B；阶段 2 获确认后修订 OpenSpec 与已有看板，授单次跨车道修复+复验，不改产品码） |
| `do [<change-id>] <WP-XX>` | WP 实施 / 修复 | 在 WP 内连续开发、存 ≤15 行断点换平台，或按 `review` 记录的 `BLOCKER` 修复 |
| `finish [<change-id>] [scope: <selector>]` | 整单收口 / 无 `plan` 直出 | 完成剩余任务与跨 WP 联调缺陷，或无 `board.md` 直接实施 → `.ai/relay/<id>/finish.md`；聚焦必须带 `scope:` 前缀（禁用裸 `WP-` 简写），聚焦断点卡（及只读兜底卡）原样续携 `scope: <selector>` |
| `review [<change-id>] <WP-XX>` | WP 独立审查 | `M`/`H` 独立评审及修复后验证（闭合 `BLOCKER` 条件与 `product\|design\|harness` 分诊；最多 2 轮；禁改业务代码） |
| `review change [<change-id>]` | 整单变更验收 | `finish`/连续直出或归档前整单独立验收 → `.ai/relay/<id>/review-change.md`；`PASS` 时同步必需的 `docs/reviews/<id>/` 记录、勾选已满足 `tasks.md` 并刷新 `board.md`，再按剩余事项路由 `none`、`Wait` 或限定范围 `finish`（不碰产品码） |
| `fix change [<change-id>]` | 整单缺陷修复 | 修复已确认缺陷、跑针对性验证并追加反馈（不自动提交/归档） |

## 命令链流程图

```mermaid
flowchart TD
    S1["1. review proposal - 提案独立评审 + 有限可验证性"]
    F1["fix proposal - 仅改提案不碰代码"]
    S2["2. plan - 拆 2-5 个里程碑 WP + board.md + CURRENT"]
    TRG["triage - 两阶段 Orchestrator 接管（target: proposal|change|WP-XX）"]
    S3["3. do WP-XX - 连续实施与自检"]
    FIN["finish - 整单收口 / 无 plan 直出"]
    S4["4. review WP-XX - M/H 独立评审（最多 2 轮）"]
    S5["5. review change - 整单 / 归档前验收"]
    F2["fix change - 仅修确认缺陷"]
    BLK["blocked (product/harness) - Owner (a)/(b)/(c) 或环境核验"]
    OWNER(["Owner 决定归档 / 提交 / 发布"])

    S1 -->|"PASS（常规拆包）"| S2
    S1 -->|"PASS（低复杂度无 plan 直出）"| FIN
    S1 -.->|"product FIX REQUIRED"| F1
    S1 -.->|"design / 不可验证（首轮或二轮）"| TRG
    F1 -.->|"修订后重审"| S1
    F1 -.->|"2 轮未过（product/harness）"| BLK

    S2 --> S3
    S2 -->|"仅剩 1 个 WP 或切收口"| FIN
    S3 -.->|"用户暂停 / 宿主硬限制：存断点（不触发审查）"| S3
    S3 -->|"Risk S 空门禁：下一个 WP"| S3
    S3 -->|"仅剩最后 1 个 WP（主荐）"| FIN
    S3 -->|"未关闭上游缺陷：非自指 do WP-YY"| S3
    S3 -->|"已关闭上游缺陷：finish"| FIN
    S3 -->|"未授权 / 未核验阻塞上游：Wait"| BLK
    S3 -->|"M / H 门禁"| S4
    S3 -->|"全部 WP 完成且门禁已满足"| OWNER
    S4 -.->|"product FIX REQUIRED（切回修复会话）"| S3
    S4 -.->|"design / 不可验证（首轮或二轮）"| TRG
    S4 -.->|"2 轮未过（product/harness）"| BLK
    S4 -->|"PASS：>=2 个未完成 WP，或未动工的 M/L / 含门禁末包"| S3
    S4 -->|"PASS：仅剩最后 1 个已动工或小体量空门禁 S 末包（主荐）"| FIN
    S4 -->|"PASS 且全部 WP 完成"| OWNER

    FIN -.->|"用户暂停 / 宿主硬限制：finish.md 断点"| FIN
    FIN -->|"空门禁 Risk S 自检全过直关"| OWNER
    FIN -->|"含 M / H 或显式门禁"| S5
    FIN -.->|"2 轮未过 / 继承阻塞"| BLK

    S5 -.->|"product FIX REQUIRED"| F2
    S5 -.->|"design / 不可验证（首轮或二轮）"| TRG
    F2 -.->|"修复后重审"| S5
    S5 -.->|"2 轮未过（product/harness）"| BLK
    S5 -->|"PASS（含余下本地工作 / 只读兜底）：finish"| FIN
    S5 -->|"PASS（全单收口，已直勾 tasks/board）"| OWNER

    TRG -.->|"阶段 1：Triage-ID 方案 A/B（Wait）"| TRG
    TRG -->|"阶段 2 确认（proposal）：直接复审"| S1
    TRG -->|"阶段 2 确认（WP）：1 次修复 + 复验"| S3
    TRG -->|"阶段 2 确认（change/无看板）：1 次修复 + 复验"| F2
    TRG -->|"阶段 2 确认（finish）：1 次修复 + 复验"| FIN
```

## 日常流程与实战剧本

1. **粗粒度里程碑拆包（`plan <change-id>`）与何时直走 `finish`**：读 OpenSpec 并检索一次 `docs/solutions/`。建议切分为 **2–5 个里程碑级 WP**（通常 ≤ 6 个），仅按独立交付、仓库或风险边界拆分；单仓内强耦合 `M`/`H` 多层代码优先归并为 1 个 `L / 可断点` WP 靠断点跨窗口续跑。若变更本身**边界单一、体量在 `L` 以内且无需多人分包协作**，可直接跳过 `plan` 运行 `finish <change-id>`（无 `board.md` 时仍严格继承 §1 `H` 分类下限，触及鉴权/安全/资金/数据/跨系统契约/迁移/发布门禁必为 `H`）；跨仓、多阶段、混合 `S` 或 `> L` 的范围建议事先使用 `plan`。执行 `plan` 时必须拆分这些范围，不能改标为 `L`。直接执行 `finish` 时无需先建看板。`board.md` 包含合计 `100%` 的整数 `占比`及 WP ≥ 3 或存在依赖时的极简 `mermaid flowchart LR` 依赖状态图（以表格 `Status` 与 `占比` 为唯一权威）。`Repo & Diff Scope` 是主要改动边界，不是把本 WP 契约变更所需的同仓测试夹具适配锁死的排他白名单。把独立验证、正式记录、实质修订和外部证据映射到已有 WP；复合任务只有每一部分都满足才勾选，且不拆分其占比。
2. **剧本 A — 低风险空门禁（`Risk=S` 且无显式审查）**：无论难度是 `C1` 还是 `C4`，在单平台省额度会话跑 `do`（或无 `plan` 直接跑 `finish`）并通过自测即可直接关闭（`board.md` 标 `[x] done` 并三联动刷新，或勾选 `tasks.md`），无需交接审查。
3. **剧本 B — 仅可核验暂停才写断点（不触发审查）**：现代宿主会自动压缩上下文。Agent 不得在只做了局部修改后主观自判上下文或额度耗尽。只有你明确说`保存断点`，或宿主返回真实硬限制/终止信号（断点必须引用该信号）时，才在 `wp-XX.md` 或 `finish.md` 追加 ≤15 行 `Checkpoint` 并停在执行态。切到另一平台发送 `/engrelay do <change-id> WP-XX` 或 `/engrelay finish <change-id>`（或 `$engrelay ...`）即可接着做（若未安装宿主发现副本，可补充读取 `docs/engrelay/RULES.md`）。
4. **剧本 C — 末包 `finish` 与 `do` 分流、就地重开与 `review change PASS` 直接收口**：若 `board.md` 仍有 2 个及以上未完成 WP（即便串行依赖链上当前仅 1 个 WP 就绪），或唯一剩余就绪 WP 尚未动工（`[ ] todo`）且（体量为 `M`/`L` 或含 `M`/`H`/显式审查门禁），`Next Step` 主推荐 `Command: do <change-id> <WP-XX>`（单末包时 `Alternate: finish <change-id>`，多未完成时为其余就绪 WP 或 `none`）；仅当只剩最后 1 个未完成且就绪 WP，且其已处于 `[~] in_progress` 或属小体量空门禁 `S`（`XS`/`S`）收口时，主推荐 `Command: finish <change-id>`（`Alternate: do <change-id> <WP-XX>`）。在 `finish` 中修复或改变已 `[x] done` 上游的生产行为或既有验收时，会在暂停断点或转入 `review change` 前**仅重开受影响映射验收**（`board.md` 恢复 `[~] in_progress` 并扣减顶部进度、撤销受影响 `tasks.md` 勾选、失效旧 `PASS` 但保留历史计数），后续 `review change` 同时覆盖上游修复与剩余任务。仅为适配下游新契约而更新同仓旧测试夹具，不重开该上游 WP。`do` 若定位到真上游生产缺陷，已 `[x] done` 的上游改为路由 `finish <change-id>`（不再落入无出口的 `Wait`）；只有未授权或未核验的 `[~] blocked` 上游才使用 `Command: Wait`。独立 `review change` 输出 `PASS` 时**直接勾选已满足的 `tasks.md` 并同步刷新 `board.md`**（不触碰产品代码、不强刷 `100%`、不勾 `⚠️` 或范围外项）：全单满足则直接输出 `Command: none`，若被审范围外仍有本地工作则输出 `Command: finish <change-id>`，仅余外部/授权项输出 `Command: Wait`；仅当审查处于只读沙箱无法回写时，才由 `finish <change-id>` 核对输入匹配后兜底镜像收口（`PASS` 后输入漂移拒绝镜像）。`PASS` 是审查结论，不是下一步命令：若要求正式记录，先同步 `docs/reviews/<change-id>/`，再只关闭已满足项。`Command: none` 表示全部验收已经闭合，没有剩余可执行动作。`Command: Wait` 把现场证据、外部授权或不安全的必需档案目标留在未勾，且不强刷 `100%`。`finish <change-id> scope: <selector>` 继续一项本地剩余工作，或原样保持尚未闭合的聚焦范围，不能代替仍开放的 `M`/`H` 审查。最后一个就绪 WP 的通用推荐不得覆盖这套路由。实质文档修订只有空门禁 `S` 才能自关。
5. **剧本 D — 执行车道一步 `(a)` 授权与 `do` 防自指**：审查会话仅在 `product`/上限阻塞下收到明确 `product` `(a)` 时（普通确认、要求顺手改码或针对 `design`/`harness` 的普通 `(a)` 严禁产生授权），绝不修改产品/配置/测试/OpenSpec/`docs/reviews/<change-id>/`，但须先将未消费的 `## Recovery / Owner disposition` 持久化到 `.ai/relay/<change-id>/`（`wp-XX.md`/评审报告，且对 WP、`review proposal` 与 `review change` 在 `board.md` 已存在时均须追加 `Progress Ledger` 行，绝不新建 `board.md`，保留原累计计数）并输出 `Command: do/fix`（若只读沙箱无法写入则明确提示操作者在修复会话重述 `(a)`）；审查会话内明确的 `(b)`/`(c)` 处置同样须将 `## Recovery / Owner disposition` 持久化到 `.ai/relay/<change-id>/` 并在 `board.md` 已存在时追加 `Progress Ledger` 行（绝不新建 `board.md`，保持 `tasks.md` 未勾，绝不将 `(c)` 记为技术通过）；后续执行车道读到该未消费持久化 `(a)` 后直接实施修复，不再重复索要授权；在执行车道（`do` / `finish` / `fix`）会话内明确授予 `(a)` 时，Agent 保留原累计计数记录后当场完成受限修复，再转独立审查。当 `do` 按 OpenSpec 变更公共契约且只导致同仓测试夹具过期时，在当前 WP 直接更新这些夹具，在 `wp-XX.md` 列出文件与全量测试证据，且不重开已 `[x] done` 的上游 WP。若拒绝真上游生产代码或跨仓修改，未关闭且预算内的 `WP-YY` 导向 `do <id> <WP-YY>`，已 `[x] done` 的 `WP-YY` 导向 `finish <id>`，仅当该 WP 为未授权或未核验 `[~] blocked` 时才 `Wait`——绝不再回指自指 `do <id> <WP-XX>`。
6. **剧本 E — 按需沉淀经验到 `docs/solutions/`**：v2 将常驻核心（`RULES.md` + `SKILL.md`）控制在 `<= 14 KB`（单行正文 `<= 300` 字符），低频细则按需加载 `docs/engrelay/references/`，不另设内置沉淀命令。遇到可复用坑时，直接用自然语言告诉 Agent：`把本次排查和修复经验沉淀到 docs/solutions/<主题>.md`。后续新建提案跑 `plan` 或直出 `finish` 时会自动检索命中。
7. **剧本 F — 本机连续推进、聚焦 `scope:` 与 `Checkpoint` / `Wait` 边界**：调用 `do`/`finish` 即授权在同一会话内连续完成本机可实施编码与隔离/针对性测试——无用户显式暂停或可核验宿主硬限制信号（首笔改动前亦获豁免）时，严禁在仅做只读调研/调查笔记后写 `Checkpoint` 早退，也严禁 `finish`/`do` 在只做状态检查、跑前置冒烟或仅做局部配置编辑后早退停机（包括零改动纯口头汇报“尚未实施”、省略 5 行推荐卡或输出自指 `Command: do/finish`）；与本机实施无关的外部/现场环境缺项记为 `⚠️`（其 `tasks.md` 保持未勾）而不得阻断本机代码。`do`/`finish` 必须坚持“本地优先”：先完成全部本机代码、构建与隔离测试，最后再运行依赖活服务或人工重启的冒烟检查（如 IIS Express）；严禁以 `DONE_WITH_CONCERNS` 或“未完成现状摘要”在半成品阶段停工；同会话续轮须继续完成剩余本地实现并以 5 行 `Next Step` 卡收尾。因只读/Plan 模式、沙箱、权限、补丁脚本或执行策略导致的**当前会话不可恢复阻塞**（区别于已恢复的临时工具报错，后者须继续本地实施），必须原样报告失败工具/命令与错误摘要，附 1–3 个编号解阻选项并输出 `Command: Wait`。`Checkpoint` 仅用于用户显式暂停，或断点中记录的可核验宿主硬限制信号（续跑用 `do`/`finish`，不触发审查）；Agent 不得主观自判上下文或额度耗尽。真实 `NEEDS_CONTEXT`（无法从本地源码、DDL、OpenSpec 或测试推导的业务/契约冲突）或关键前置缺失必须列出 1–3 个带编号的可操作选项并输出 `Command: Wait`，严禁回吐自指 `finish`/`do` 形成空转。任意模式只要输出 `Command: Wait`，都在推荐卡前使用同样的编号选项，且 `Gate` 写明唯一卡点。用 `finish <change-id> scope: <selector>` 只推进某一子范围：禁用裸 `WP-` 简写，所有不带 `scope:` 的裸标识一律只按 `<change-id>` 解析（活动锚点优先；未知标识 Fail-Closed 零写入并 `Command: Wait`），聚焦运行仅闭合范围内验收（绝不强刷 `100%`），且聚焦额度断点卡（以及只读沙箱未回写时的兜底待镜像卡）原样保持 `Command: finish <change-id> scope: <selector>`；常规 `review change PASS` 已可直接闭合该 `<selector>` 范围并单独推荐剩余工作（`finish <change-id>`；仅剩外部/授权项时 `Wait`；整变更全部闭合时 `none`）。
8. **剧本 G — `failure_class: product|design|harness`、闭合 `BLOCKER` 条件与两阶段 Orchestrator `triage`**：每个 `BLOCKER` 须写明有限、可客观核验的通过条件（禁逐轮发明自由文本反例打地鼠）。`review proposal` 前置检查有限可验证性：依赖无边界自由文本语义或启发式黑名单正则的规则首轮即标 `[~] blocked`（`failure_class: design`）并路由唯一 `Command: triage <change-id> target: proposal`。任意审查（`review`、`review proposal`、`review change`）凡遇 `design`（首轮不可验证/无法闭合或二轮/同签名熔断，即使混有可闭合 `product` 项）一律优先路由唯一 `Command: triage <change-id> target: <WP-XX|proposal|change>`；预算内可闭合 `product` 走 `do`/`fix`；未授权 `product` 与未核验 `harness` 维持 `Command: Wait`。执行 `triage [<change-id>] [target: proposal|change|<WP-XX>]`（强制 `target:` 前缀；单裸标识仅作 `<change-id>`；双报告、多阻塞 WP、未知裸标识及过期/替换 `Triage-ID` 确认均严格零写入拒绝并 `Command: Wait`）：
   - **阶段 1（只读诊断）**：仅向既有唯一归口（`review-proposal.md`、`review-change.md` 或 `wp-XX.md`）追加 `## Triage`，登记 `Target`、递增 `Triage-ID`、根因、**主推荐方案 A**（精确改动清单）与**备选方案 B**——严禁改 OpenSpec、`board.md` 或产品码——并在卡前列明含目标与最新 `Triage-ID` 的编号确认选项及 `Command: Wait`。
   - **阶段 2（确认修订）**：仅当目标唯一且精确匹配最新未消费/未替换 `Triage-ID`（且底层输入无漂移）时，追加 `## Recovery / Owner disposition`（保留全部累计计数与失败签名），仅修订 `openspec/changes/<change-id>/*`（有 `board.md` 时同步保持 `100%` 权重；无看板直出 `finish` 不强建 `board.md`；绝不改产品码/测试），仅对该同一验收授予跨全部车道合并 **1 次受控修复 + 1 次独立复验**预算（提案级直接路由 `review proposal <change-id>` 消耗该 1 次复验）。消费后跨车道切换或重放确认严格零写入拒绝；普通 `(a)` 严禁替代 `design` 方案确认或 `harness` 环境核验。

## 可选宿主 Stop Hook 护栏（`-StopHookTarget`）

安装时传 `-StopHookTarget none|codex|agy|grok|all`（默认 `none`；`full`/`lite` 拒绝非 `none`），部署无 Python venv 依赖的统一护栏脚本 `docs/engrelay/scripts/stop-hook.ps1`：

| 宿主 | 配置路径 | 说明 |
| --- | --- | --- |
| Codex CLI | `.codex/hooks.json` | 安全合并至 `hooks.Stop`；首次运行须在 Codex TUI 确认信任 |
| Agy (Antigravity) | `.agents/hooks.json` | 具名键 `engrelay-stop`；引用 `../docs/engrelay/scripts/stop-hook.ps1`（Agy 从 `.agents/` 启动 Hook） |
| Grok CLI | `.grok/hooks/engrelay-stop.json` | 独立受管文件；首次运行须确认 `--trust` 或 `/hooks-trust` |

- `stop-hook.ps1` 仅检查显式 `$engrelay`/`/engrelay` 的 `do` 与 `finish` 回合，区分合法跨范围 `finish` 交接与同范围自指回环，要求 `Checkpoint` 使用封闭结构化触发前缀（`Trigger: user_pause` 或非空 `Trigger: host_hard_limit: <signal>`，支持 `:` 或 `|` 分隔，拒绝自由文本/否定句/主观估计），按严格四级优先级核验断点鲜度（断点 `turn_id`/时间戳身份 > 本轮可检查 `Checkpoint` 内容写入 > 文件 `mtime` > fail-open），单回合最多拦截一次。合法出口（含 `Command: triage ...`）、`triage` 回合、非 EngRelay 回合与损坏/不可核验输入均严格 fail-open。
- `Upgrade` 与 `SetMode` 保留 `stopHookTargets` 及全部用户自定义 Hook；`Uninstall` 仅剥离受管条目；变更目标须先受保护 `Uninstall` 再重装。
- 受管 `-StopHookTarget` 条目固定绑定 Windows `powershell`（直接改写受管条目或 `.grok/hooks/engrelay-stop.json` 会触发 `manage.ps1` / `doctor.ps1` 归属漂移）。非 Windows 环境请保持 `-StopHookTarget none`，如需启用请手动配置非受管 `pwsh` Hook（缺解释器时按各宿主规范 fail-open）。
- **明确边界**：EngRelay 不自动修改 `.codex/config.toml`、用户/系统级 PowerShell `ExecutionPolicy`，也不内置特定宿主版本的 `apply_patch.ps1` 绕过脚本。

## 接力手感

- `review` 与 `review change` 在 `PASS` 时可直接勾选已满足的 `tasks.md`（及 `review change PASS` 同步刷新 `board.md`，不强刷 `100%`）。只有 `review change PASS` 还可以同步变更明确要求的 `docs/reviews/<change-id>/` 索引与轮次。审查会话绝不修改产品源码、配置、测试或 `proposal`/`design`/`specs`（包括 `FIX REQUIRED`、`[~] blocked` 或记录 `(a)` 后；`review proposal` 仍对 OpenSpec 全程只读）。其他审查模式不写该档案。
- 每次模式结束输出固定五行 `Next Step` 卡（`Primary`、`Command` 或 `Wait`/`none`、`Axes`、`Gate`、`Alternate`），跨会话命令固定携带 `<change-id>`。任意 `Command: Wait` 都在推荐卡前列出 1–3 个带编号的可操作选项，且 `Gate` 写明唯一卡点。未获授权或未核验恢复的阻塞也按此形式输出 `Command: Wait`。
- `.ai/relay/CURRENT` 支持简写解析且永不自动激活 EngRelay（`finish` 与变更级命令使用活动 `openspec/changes/<id>/` 或 `board.md`）；指针缺失或失效且存在多个锚点时列候选并停止。
- `finish`、变更级 `review|fix proposal|change` 与 WP `do`/`review` 对同一未完成验收共用累计计数与阻塞继承，拒绝执行的调用严格零写入（含 `CURRENT`）。
- `finish` 参数解析为 Fail-Closed：聚焦必须带 `scope:` 前缀，所有裸标识（含 `WP-04`、`WP-99` 或拼写错误）一律只按 `<change-id>` 解析且活动锚点优先，未知标识零写入停机（含 `CURRENT`）并输出 `Command: Wait`。

## 诊断与归属

- 只读诊断：`& ./docs/engrelay/scripts/doctor.ps1 -WorkspaceRoot $PWD.Path`（核验 15 个受管 v2 文件归属、`<= 14 KB` / `<= 300` 字符核心预算、受管 Hook 条目完整性，并分层输出 `managed` / `discovered_custom` / `observed_loading=unknown` 与非受管 Skill 副本，不执行也不回显自定义命令；在 `SkillTarget=none` 或 Windows `ExecutionPolicy` 受限时输出中性非阻塞提示，并注明宿主信任与实机加载需另行确认）
- 按需参考文档：`docs/engrelay/references/`（`triage-protocol.md`、`change-review-and-archive.md`、`edge-cases.md`）
- 可选确定性状态工具：`docs/engrelay/scripts/relay-ctl.ps1`（提供 `resolve`、`sync-board`、`checkpoint`、`validate-card`、`check-exit`，零外部依赖，与 `doctor.ps1`/`stop-hook.ps1` 共享 `common.ps1`）
- Stop Hook 离线诊断：向 `docs/engrelay/scripts/stop-hook.ps1 -Explain` 传入捕获的 stdin JSON，即可只读输出判定阶段、解析命令、出口检查与断点鲜度（`common.ps1` 缺失时仍严格 fail-open）
- 项目自有配置：`docs/engrelay.config.md`（`Upgrade` 与 `Uninstall` 保留；留空不阻塞规划，但不得跳过必需验收）
- 运行态目录：`.ai/relay/<change-id>/`（含 `board.md`、`wp-XX.md`、`finish.md`、`review-*.md`，不入 Git 且隔离于旧版 `.ai/handoff.md` 与 `.ai/engrelay-lite/`）。`.ai/relay/CURRENT` 是同一被忽略目录中的单行活动提案指针，`doctor.ps1` 只读取不修改。
