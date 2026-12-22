# Design

## Context

动机与问题背景见 [proposal.md](./proposal.md)。现行 EngRelay v2（基线 `3d75ef6`，`RULES.md` 67 行 + `SKILL.md` 65 行 = `132/150` 行）将工作流压成三类动作：`plan`（开工前拆包）、`do`/`finish`/`fix`（代码执行与修复）、`review`（只读独立审查）。在真实高风险变更的多轮迭代中暴露出四个联动缺口：
1. `failure_class` 仅含 `product | harness`，无法表达“提案/契约/拆包本身有缺陷”；
2. 审查者提出 `BLOCKER` 未强制附带闭合通过条件，且熔断时只机械抛出 `(a)/(b)/(c)`，不做根因分诊；
3. 开干后缺少合法的 Orchestrator 接管入口（无看板直出 `finish` 流程更无法借道 `plan`）；
4. 执行车道 `fix change` 禁止改 OpenSpec，导致在缺陷契约内被迫反复修补丁。

## Goals / Non-Goals

**Goals:**
- 在不突破 `RULES.md` + `SKILL.md` 合计 `<= 150` 行预算的前提下，补齐“Reviewer 熔断分诊（`product|design|harness`）→ Orchestrator `triage` 两阶段接管（诊断提案 + 负责人确认后修订契约）→ 交回执行与独立复验”闭环。
- 兼容有 `board.md`（WP 模式）与无 `board.md`（直出 `finish` 模式）两类工作流，不引入新运行态碎片文件。
- 保留 `M`/`H` 独立审查隔离、累计失败历史不可篡改以及 `stop-hook.ps1` 合法出口兼容。

**Non-Goals:**
- 不在选项 1 下授权 `triage` 绕过人类自动修改 OpenSpec 或裁剪业务范围。
- 不允许 `triage` 直接修改产品源码或测试文件（维持 Orchestrator 与 Implementation 职责清晰分离）。
- 不引入常驻编排引擎、自动会话拉起，不改动 `manage.ps1`、manifest v2 结构、`doctor.ps1` 文件集或 `full`/`lite` 协议。

## Decisions

### 1. 三分法 `failure_class: product | design | harness` + 闭合通过条件 + 唯一分支优先级
- **决策**：
  - 将 `failure_class` 扩展为 `product`（清晰契约下的局部实现或可闭合提案缺陷）、`design`（OpenSpec 契约自相矛盾、不可有限验证、WP 边界失当或同一签名连续两轮仍不收敛）与 `harness`（环境/编码/沙箱/工具链问题）。
  - 要求每个 `BLOCKER` 写明有限、可客观核验的通过条件；若 WP `review`、`review proposal` 或 `review change` 在**首轮**即发现原契约本身无法闭合定义通过条件，或在第 2 轮/同签名触发 `design` 熔断，MUST 立即标 `[~] blocked` 并定性 `failure_class: design`，禁止每轮临时新增自然语言反例。
  - **严格路由优先级**（消除 `triage` vs `Wait` 与首轮 `fix proposal` 冲突）：
    1. **`design` 分诊优先**：WP、提案与变更审查凡出现首轮不可有限验证/无法闭合契约或二轮/同签名 `design` 熔断（含同轮混有可闭合 `product` 项时），均附 2–4 行根因分诊并给出**唯一 `Command: triage <change-id> target: <WP-XX|proposal|change>`**（不输出 `Wait`，也不走预算内 `fix proposal`/`fix change`/`do`）；
    2. **普通预算内可闭合 `product`**：在 2 轮预算内（或已记录 `product` 适用 `(a)`）走 `do <change-id> <WP-XX>` / `fix proposal <change-id>` / `fix change <change-id>`；
    3. **未授权 `product`/上限熔断与未核验 `harness`**：维持 `Command: Wait`（附 1–3 个编号选项，禁输出可执行修复或原样重跑命令）。
- **理由**：由最了解差异的 Reviewer 完成初步分诊，把“猜是不是提案有问题”的认知负担从人类转移给 Orchestrator，同时以闭合通过条件与唯一分支优先级杜绝打地鼠与路由冲突。
- **替代方案**：维持二元分类、全靠人工判断 → 放弃，正是导致反复无效 `(a)` 与“降智感”的直接原因。

### 2. Orchestrator 异常接管模式 `triage [<change-id>] [target: proposal|change|<WP-XX>]`（选项 1 两阶段边界 + 显式消歧 + 单次跨车道消费）
- **决策**：新增 `triage [<change-id>] [target: proposal|change|<WP-XX>]` 与 `plan` 同归 Orchestrator 职责：
  - **词法消歧与归口选择（零新文件类型）**：
    - `target:` 前缀强制（与 `finish scope:` 保持一致），严禁使用裸 `WP-XX`、`proposal` 或 `change` 作为目标简写。任何单个裸标识（例如 `triage WP-01`、`triage WP-99`）一律仅按 `<change-id>` 解析活动锚点（`openspec/changes/<id>/` 排除 `archive/` 或既有 `board.md`）；若存在活动变更 `WP-01` 且 `CURRENT` 指向另一变更 `A`，`triage WP-01` 锁定变更 `WP-01`（`triage target: WP-01` 或 `triage A target: WP-01` 才指向 `A` 的 `WP-01`）；未知裸标识或无 `target:` 前缀的双裸参一律零写入拒绝（含 `CURRENT`）并输出编号消歧指引与 `Command: Wait`。
    - 归口映射固定为 `target: proposal` → `review-proposal.md`、`target: change` → `review-change.md`、`target: <WP-XX>` → `wp-XX.md`（不新建 `triage.md`，既有 `doctor.ps1` 无需新增文件类型）。所有跨会话审查推荐卡均显式输出 `triage <change-id> target: <WP-XX|proposal|change>`。
    - 省略 `target:` 时扫描该变更下全部未决可分诊归口：恰有 1 个时自动选中并回显 `Target:`；0 个时零写入拒绝并正常路由；2 个及以上（如双报告 `review-proposal.md` + `review-change.md`，或多个阻塞 WP `WP-01` + `WP-02`）一律零写入拒绝（含 `CURRENT`），列出编号消歧命令并输出 `Command: Wait`。
  - **阶段 1（只读诊断与方案提案，`Triage-ID` 绑定）**：读取 OpenSpec、`review-*.md`、`board.md`/`finish.md` 与失败源码，在唯一归口记录追加 `## Triage`，显式登记 `Target`、递增 `Triage-ID`（如 `proposal-T1`、`change-T1`、`WP-01-T2`）、依赖轮次/输入基线、根因归类、**主推荐方案 A**（精确改动清单）与 **备选方案 B**；紧邻推荐卡前列 1–3 个带明确目标与 `Triage-ID` 的可复制确认选项并输出 `Command: Wait`；本阶段严禁修改 OpenSpec、`board.md` 或产品代码。新一次阶段 1 诊断递增 `Triage-ID` 并声明取代旧方案。
  - **阶段 2（严格匹配确认、契约修订与跨车道单次恢复授权）**：
    - 写入前 MUST 重读磁盘目标报告：仅当目标唯一、确认精确匹配磁盘最新未消费/未替换 `Triage-ID` 与有效选项、且底层轮次/契约输入未发生未审漂移时才允许写入（同会话即时回复绑定本回合刚输出的 `Triage-ID` 且须磁盘复核未被并发替换；跨会话续跑确认 MUST 显式匹配最新 `Triage-ID`）。若目标歧义、确认缺失最新 `Triage-ID`、引用已被替换的旧 `Triage-ID` 或输入已漂移，严格零写入拒绝（含 `CURRENT`）并给出带最新 `Triage-ID` 的编号消歧指引与 `Command: Wait`。
    - 通过校验后追加 `## Recovery / Owner disposition`（登记已确认 `Triage-ID`、归属映射验收与单次预算标记，**完整保留原累计计数与失败签名不清零**）。若确认契约修订，仅修订 `openspec/changes/<change-id>/*`（若已存在 `board.md` 则同步调整且维持 `100%` 权重，无看板直出 `finish` 绝不强建 `board.md`），执行 `openspec validate <change-id> --strict`（如可用），绝不修改产品代码或测试；若确认延后/有限接受则仅记录处置并保持对应 `tasks.md` 未勾。
    - **非替代准入与单次跨车道消费**：普通 `(a)` 仅适用于 `product`/上限阻塞，严禁在 `do`/`finish`/`fix` 中替代 `design` 的 `triage` 方案确认或 `harness` 的环境恢复核验。获确认的 `triage` 阶段 2 修订仅对**该同一未完成映射验收**授予跨全部执行/审查车道合并至多 **1 次受控修复 + 1 次独立复验**预算（提案级因阶段 2 已直接修订 OpenSpec，直接路由 `review proposal <change-id>` 消耗该 1 次独立复验）；该预算一经任意车道（`do`、`fix change`、`finish`）使用并进入独立复验即标记消费，跨车道切换或重放同一确认记录 MUST 零写入拒绝，不再授予额外预算。
  - **独立性保证**：`triage` 修订契约后仍须经独立审查会话验证代码与契约落地，不可自审自关。
- **替代方案**：
  - 将恢复塞进 `plan` → 放弃，跳过 `plan` 的直出 `finish` 项目无 `board.md`，复用 `plan` 语义冲突；
  - 省略 `target:` 仅用可选位置参数 `[<WP-XX>]` → 放弃，双报告、多阻塞 WP 及 `WP-01` 形变更名会导致不可消歧的解析与续跑错配；
  - 选项 2（纯技术契约由 `triage` 不问人类直接改写 OpenSpec）→ 经负责人拍板放弃，选用更稳妥的选项 1（Orchestrator 备好方案，负责人一句话确认再落盘）。

### 3. `review proposal` 前置有限可验证性检查与核心 150 行预算控制
- **决策**：
  - 在 `review proposal` 流程中明确有限可验证性检查：对依赖无边界自由文本语义/黑名单正则的机器校验，首轮即定性 `failure_class: design`（`[~] blocked`）并路由唯一 `Command: triage <change-id> target: proposal`，建议改为封闭结构化字段/枚举或降级人工审查。
  - 预算规划：当前 `RULES.md`（67 行）+ `SKILL.md`（65 行）= `132/150` 行，剩余 18 行。将三分法、分支优先级、非替代准入与单次消费规则紧凑并入 `RULES.md` 既有 §5/§6/§7（零新增行）并新增 `§8. triage Mode`（约 4–5 行），在 `SKILL.md` 既有 Target lock/各 Mode 内紧缩更新并新增 `Mode: triage`（约 5–6 行），控制总行数 `<= 146/150` 行，并继续以 `test-v2-workflow.ps1` 硬断言守护 `<= 150` 行。

### 4. `stop-hook.ps1` 与 `wp.md` 模板最小联动
- **决策**：
  - `payload/docs/ai-collaboration/v2/scripts/stop-hook.ps1` 的 `Test-ReplyAllowsExit` 将 `triage` 加入合法退出命令正则 `^(?:Wait|none|review|plan|fix|triage)(?:\s|:|$)`（天然放行 `Command: triage <change-id> target: <WP-XX|proposal|change>` 与 `Command: triage <change-id>`）；`Parse-ExplicitUserCommand` 仍仅匹配 `do|finish`，因此 `$engrelay triage ...` / `/engrelay triage ...` 天然作为非执行回合放行。保持 UTF-8 BOM（`EF BB BF`）。
  - `payload/docs/ai-collaboration/v2/templates/wp.md` 的 `Round 2` 区块同步体现 `failure_class: product|design|harness`、`triage <change-id> target: <WP-XX>` 路由说明与 `Triage-ID` / 单次恢复消费说明。

## Risks / Trade-offs

- **[滥用 `design` 绕过正常代码修复]** 若审查者把普通编码疏漏误判为 `design`，会增加一次 `triage` 往返 → 在规则中明确仅当契约矛盾、不可有限验证、拆包错误或同签名连续两轮不收敛时才定性 `design`。
- **[150 行硬预算收紧]** 新增 `triage` 模式会消耗大部分剩余行数余量 → 采用段落内紧缩写法并同步由 `test-v2-workflow.ps1` 校验 `<= 150` 行，避免后续演进超标。
- **[修订契约后的二次回归]** 契约修订后执行修复可能偶发无关小问题（如编码/BOM）→ 明确 `triage` 阶段 2 获确认后授予新方案完整 `1` 轮受控修复 + 独立复验预算，同时保留完整历史计数防止失控。
- **[PS 5.1 编码回归风险]** 编辑 `stop-hook.ps1` 与 `test-v2-workflow.ps1` 若丢 UTF-8 BOM 会在 CP936 下报解析错 → 任务 `1.2` 与 `2.3` 显式校验首字节 `EF BB BF` 与原生 PS 5.1 `Parser.ParseFile` 零错误。
