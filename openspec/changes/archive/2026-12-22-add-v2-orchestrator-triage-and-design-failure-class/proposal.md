# Proposal

## Why

当前 EngRelay v2 的断路器仅区分 `failure_class: product | harness`，当审查反复熔断的根因实际位于 OpenSpec 提案/契约缺陷、拆包边界不当或不可有限验证的验收规则（例如要求用正则解析无限自由文本）时，Reviewer 只能机械输出 `(a)/(b)/(c)` 甩给人类自行分析是否继续授权，而 `fix change` 又严禁修订 OpenSpec，只能被迫在同一份有缺陷的契约内反复打补丁，导致多轮“修复→审查”死循环并浪费大量时间与 token。同时，v2 的 Orchestrator（`plan`）只在开工前拆包，实施熔断后缺乏合法的 Orchestrator 异常接管入口（尤其对跳过 `plan` 直接走 `finish` 的无看板变更），也缺少提案阶段的“有限可验证性”前置检查。

## What Changes

- **三分法 `failure_class` 与 Reviewer 强制熔断分诊**：
  - 将 `failure_class` 扩展为 **`product | design | harness`**，新增 `design` 类专门标记提案/规格/契约缺陷、不可有限验证的需求或 WP 拆包边界问题。
  - 要求 Reviewer 提出 `BLOCKER` 时给出**有限、可客观核验的通过条件**；若在 WP `review`、`review proposal` 或 `review change` 的**首轮**即发现原契约无法闭合定义通过条件/不可有限验证，或在第 2 轮/连续同签名触发 `design` 熔断（含不收敛卡死），MUST 直接定性为 `failure_class: design`（`[~] blocked`），禁止每轮临时发明新自然语言变体打地鼠。
  - 明确唯一分支优先级：`failure_class: design`（首轮不可有限验证或二轮/同签名熔断）在 WP、提案与变更审查中**统一给出唯一 `Command: triage <change-id> target: <WP-XX|proposal|change>`**（优先级高于预算内 `fix` 与 `Wait`）；普通预算内可闭合 `product` 走 `do` / `fix proposal` / `fix change`；未授权 `product` 熔断与未核验恢复 `harness` 仍保持 `Command: Wait`。
- **新增 Orchestrator 异常接管模式 `triage [<change-id>] [target: proposal|change|<WP-XX>]`（选项 1 两阶段边界 + 显式消歧）**：
  - **显式目标消歧与只读准入**：`target:` 前缀强制（禁用裸 `WP-XX`/`proposal`/`change` 简写），任何裸单标识一律仅按 `<change-id>` 解析活动锚点（与 `finish scope:` 词法规则一致）；省略 `target:` 仅在目标变更下存在唯一未决归口时自动选中，双报告、多阻塞 WP、未知裸标识或过期/替换方案确认一律零写入拒绝（含保持 `CURRENT` 不变）并输出带编号消歧指引与 `Command: Wait`。
  - **阶段 1（只读诊断与方案提案）**：完整读取 OpenSpec、审查报告、运行态与失败代码，在唯一归口记录（`wp-XX.md`、`review-change.md` 或 `review-proposal.md`，不新增碎片状态文件）追加携带 `Target` 与递增 `Triage-ID`（如 `change-T1`）的 `## Triage`，输出根因结论 + **主推荐方案 A**（含精确改动清单）+ **备选方案 B**，附带目标与 `Triage-ID` 的编号确认选项与 `Command: Wait`；阶段 1 严禁修改 OpenSpec、看板或产品代码。
  - **阶段 2（获唯一匹配确认后修订契约并授予单次跨车道恢复预算）**：仅当确认唯一匹配归口目标且匹配磁盘上最新未消费/未替换 `Triage-ID` 时，记录 `## Recovery / Owner disposition`（严格保留原累计计数与失败签名审计历史不清零），同步修订 `openspec/changes/<change-id>/*`（有 `board.md` 时同步调整且维持 `100%` 权重；无看板直出 `finish` 不强制新建看板），绝不直接改产品源码/测试；为该同一映射验收授予**跨全部执行与审查车道合并仅 `1` 次**的受控修复 + 独立复验预算（提案级已直接修订 OpenSpec，直接路由 `review proposal <change-id>` 独立复验），消费后跨车道切换或重放同一确认不再授预算；普通 `(a)` 仅适用于 `product`/上限阻塞，严禁替代 `design` 方案确认或 `harness` 环境恢复核验。
- **上游预防：`review proposal` 有限可验证性检查**：
  - 在 `review proposal` 中明确检查自动化校验或验收规则是否可有限客观验证，对依赖无边界自由文本语义或启发式黑名单的设计提前建议改为封闭结构化字段/枚举或降级人工审查。
- **配套护栏与文档同步**：
  - 更新 `payload/docs/ai-collaboration/v2/scripts/stop-hook.ps1` 将 `triage` 纳入合法非回环退出命令白名单（并保持 `triage` 回合作为非执行模式直接放行），在 `scripts/test-v2-workflow.ps1` 补充回归断言（保留两文件 UTF-8 BOM `EF BB BF`）。
  - 更新 `payload/docs/ai-collaboration/v2/{RULES.md,skills/engrelay/SKILL.md,templates/wp.md}`（严守 `RULES.md` + `SKILL.md` 合计 `<= 150` 行硬预算）及根目录与 v2 中英文 README。
- **边界与非目标**：不引入常驻调度器或自动拉起会话；不赋予 Orchestrator 绕过人类擅自裁剪业务范围、降级 `M`/`H` 独立审查门禁或直接修改产品代码的权限；不修改 `full`/`lite` 配置、安装路径或 manifest v2 结构。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

- `engrelay-v2-relay`：扩展 `failure_class` 为 `product|design|harness`、新增 `BLOCKER` 闭合通过条件与 Reviewer 熔断分诊、新增两阶段 Orchestrator `triage` 异常接管模式、补充 `review proposal` 有限可验证性检查及 `stop-hook.ps1` 对 `triage` 出口的放行支持。

## Impact

- **受影响文件**：`payload/docs/ai-collaboration/v2/{RULES.md,skills/engrelay/SKILL.md,templates/wp.md,scripts/stop-hook.ps1,README.md,README.zh-CN.md}`、根目录 `README.md` / `README.zh-CN.md`、`scripts/test-v2-workflow.ps1` 及一次性行为演练夹具。
- **兼容性**：完全兼容现有安装目录、`manage.ps1` 参数、manifest v2、`.ai/relay/CURRENT` 与 `doctor.ps1`；不改写历史快照与真实项目。
