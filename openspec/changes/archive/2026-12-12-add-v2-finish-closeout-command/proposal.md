# Proposal

## Why

1. **多 WP 联调缺陷与阻塞授权存在无效往返**：当下游 `WP-XX` 在 `do` 中发现源自上游 `WP-YY` 的集成缺陷时，`do` 因范围约束拒绝跨包修改，若 `Next Step` 卡仍回指自指命令 `do <change-id> <WP-XX>` 便会形成死循环；若上游 `WP-YY` 已进入 `[~] blocked`，执行侧用户在拿到 `(a)` 有限授权后往往还需额外空转一轮交接才开始真正修复，浪费额度与人工操作。
2. **缺少统一整单收口命令**：当 `board.md` 只剩最后一个未完成 WP，或负责人希望一次性完成剩余任务及跨 WP 联调缺陷并走 `review change` / `fix change` 闭环时，现有命令链缺少面向连续收口的入口与推荐路由。
3. **低复杂度 OpenSpec 变更不应强制先走 `plan`**：对于规模较小、无需拆分为多个 WP 看板的 OpenSpec 变更，强制执行 `plan` 生成 `board.md` 会带来额外仪式成本；v2 需要支持在保持 `S/M/H` 风险门禁与审查独立性的前提下直接实施并收口。

## What Changes

1. **在统一 `engrelay` Skill 中新增 `finish [<change-id>]` 执行与收口模式**（位于 `payload/docs/ai-collaboration/v2/RULES.md` 与 `payload/docs/ai-collaboration/v2/skills/engrelay/SKILL.md`，保持核心规则合计严格 `<= 150` 行）：
   - 同时支持两种入口：
     - **规划后整单收口**（存在 `board.md`）：连续完成当前剩余所有未完成 OpenSpec 任务，并在变更范围内就地修复跨 WP 联调缺陷，不再被迫退回已关闭 WP 边界反复交接；若缺陷或修复波及既有 `[x] done` 上游 WP/映射验收，MUST 在暂停断点或转入 `review change` 前立即**仅重开受影响映射验收**（将 `board.md` 对应 `Status` 恢复为 `[~] in_progress`、撤销受影响 `tasks.md` 勾选、将不再匹配的旧 `PASS` 标为已失效但严格保留原累计计数与失败签名，并刷新 Mermaid 节点、`Progress Ledger` 待验收门禁与顶部 `进度估算`），后续 `review change` 须同时覆盖重开的上游修复与剩余任务。
     - **无 `plan` 直接实施**（不存在 `board.md`）：直接以活动 `openspec/changes/<change-id>/` 为权威完成实施；在无看板时直接依据 OpenSpec 与实际改动边界独立评估正交 `Risk (S|M|H)` 与显式审查要求，**严格保留既有 `RULES.md` §1 的 `H` 分类下限**（凡触及鉴权、安全、资金、数据完整性、跨系统契约、迁移或发布门禁者必评为 `H`，不得降级为 `M` 或 `S`，必须满足独立代码审查与独立修复后验证）；同样遵循 §1 `> L` 与跨仓/独立运行边界原则，超出单一内聚里程碑或跨仓范围应改走 `plan`。
   - 将 `<= 60` 行完成摘要与可选 `<= 15` 行额度断点 `Checkpoint` 写入隔离运行态 `.ai/relay/<change-id>/finish.md`（排除在 Git 外，且永不自动激活 `optional` 模式）。
   - 仅当适用独立审查/验证要求为空（`Risk=S` 且无显式审查要求）且必需自检全部通过时直接关闭（勾选 `tasks.md`；若存在 `board.md`，同步三联动刷新表格 `Status`、Mermaid 节点与顶部 `进度估算` 至 `100%`）；若任一剩余工作涉及 `M`/`H` 或显式审查要求，不得自关，路由至独立 `review change <change-id>`。
   - 独立 `review change <change-id>` 输出 `PASS` 后，仅当当前产品输入与审查输入一致时，再次调用 `finish <change-id>` 才可在不动业务代码与不重复审查的前提下按 §7.3 镜像 `PASS` 明确覆盖的验收（输入发生漂移时拒绝镜像并重审；仅覆盖部分剩余/重开验收时只闭合已覆盖子集，严禁强行刷新 `board.md` 为 `100%`）。
   - 与 `board.md`/`wp-XX.md`/`review-change.md` 双向继承同一未完成映射验收的累计 verdict 计数、失败签名与 `[~] blocked` 状态；面对未授权阻塞（含继承阻塞）严格零写入拒绝绕过并输出 `Command: Wait`。
2. **消除执行车道自指僵局与二次交接摩擦**：
   - **禁止自指死路卡**：当 `do <change-id> <WP-XX>` 因上游 `WP-YY` 缺陷受阻且拒绝越界改码时，不得输出 `Command: do <change-id> <WP-XX>`，必须给出真正可执行的下一条命令（未耗尽预算的上游 `do <change-id> <WP-YY>`、`finish <change-id>`，或在 `WP-YY` 已阻塞时输出 `Command: Wait`）。
   - **区分审查车道只读停止与执行车道一步 `(a)` 授权即修**：`review` / `review proposal` / `review change` 即使在会话内收到 `(a)` 仍严守只读边界（记录后立即停止，不改代码/提案）；而处于执行车道（`do` / `finish` / `fix proposal` / `fix change`）时，若负责人在当前会话明确给出 `(a)` 有限额外周期授权，执行会话记录 `(a)`（保留累计计数）并立即在该有限范围内实施修复，无需多空转一轮交接。
3. **升级 `Next Step` 五行推荐卡路由**：
   - 当 `board.md` 仅剩最后 1 个未完成且就绪的 WP（其余 WP 均已 `[x] done`）时，主推荐 `Command` 设为 `finish <change-id>`，将 `do <change-id> <WP-XX>` 放在 `Alternate`。
   - `review proposal <change-id>` 判定 `PASS` 时，主推荐 `Command: plan <change-id>`，并将 `finish <change-id>` 置于 `Alternate` 以承接低复杂度跳过 `plan` 的直出场景。
   - `review change <change-id>` 判定 `PASS` 时，若仍有 `board.md` 或 `tasks.md` 待按 §7.3 镜像收口则推荐 `Command: finish <change-id>`；若均已收口闭环则推荐 `Command: none`。
4. **扩展只读诊断 `doctor.ps1` 与测试覆盖**：
   - `payload/docs/ai-collaboration/v2/scripts/doctor.ps1` 增加 `.ai/relay/*/finish.md` 的 `Safe-Path` 只读巡检（拒绝重解析点与路径穿越，零写入），并在 `.ai/relay/CURRENT` 指向尚无 `board.md` 但存在 `openspec/changes/<id>/` 与 `.ai/relay/<id>/finish.md` 的活动变更时识别其有效直出状态。
   - 在 `scripts/test-v2-workflow.ps1` 增补对应双宿主测试（有效直出指针、缺锚点失效、重解析点/软链拒绝）。
5. **同步双语说明与变更日志**：
   - 同步更新 `payload/docs/ai-collaboration/v2/README.md`、`payload/docs/ai-collaboration/v2/README.zh-CN.md`（更新 8 命令速查表、命令链 Mermaid 流程图及无 `plan` / 末包收口剧本）、根目录 `README.md`、`README.zh-CN.md`、`CHANGELOG.md` 与 `CHANGELOG.zh-CN.md`。

## Capabilities

### New Capabilities

（无）

### Modified Capabilities

- `engrelay-v2-relay`: 新增 `finish [<change-id>]` 整单收口与无 `plan` 直接实施协议、`.ai/relay/<change-id>/finish.md` 运行态与 `doctor.ps1` 只读支持、最后 WP 推荐路由、执行车道一步 `(a)` 授权修复与 `do` 防自指推荐卡约束。

## Impact

- **受影响文件（仅在实施阶段修改）**：
  - 核心规范与 Skill：`payload/docs/ai-collaboration/v2/RULES.md`、`payload/docs/ai-collaboration/v2/skills/engrelay/SKILL.md`
  - 只读诊断与测试：`payload/docs/ai-collaboration/v2/scripts/doctor.ps1`、`scripts/test-v2-workflow.ps1`
  - 双语文档与变更日志：`payload/docs/ai-collaboration/v2/README.md`、`payload/docs/ai-collaboration/v2/README.zh-CN.md`、`README.md`、`README.zh-CN.md`、`CHANGELOG.md`、`CHANGELOG.zh-CN.md`
  - 演练记录：`docs/reviews/add-v2-finish-closeout-command/`
- **明确不改（Non-Goals）**：
  - 不修改 `workflow-profiles` 与 `collaboration-package` 能力规范。
  - 不新增 Skill 名称、不增加载荷文件数量（保持 v2 固定 10 文件安装投影）、不改动 `agent-rules.md`（`<= 18` 行）、`manage.ps1`、`update-snapshot.ps1`、`full` 或 `lite`。
  - 本提案阶段不修改任何产品/载荷/测试/文档文件，不生成发布 `snapshot.json`，也不自动执行 Git 提交、归档或发布。
