# Delta for engrelay-v2-relay

## MODIFIED Requirements

### Requirement: OpenSpec orchestrator slicing and contract extraction

在 `plan` 模式下，Orchestrator SHALL 读取活动 OpenSpec 变更的提案、规范、设计与 `tasks.md` 并一次性检索 `docs/solutions/`，按独立交付、仓库或风险边界切分为粗粒度里程碑 WP（建议 2–5 个），避免将单仓强耦合模块按技术分层横切为长串行 `M`/`H` 碎包；`board.md` SHALL 列出 `Global Constraints`、`Interfaces`、仓库/diff 边界与必跑命令，并在 WP ≥ 3 或存在依赖时附极简 `mermaid flowchart LR` 依赖状态图（以表格 `Status` 为唯一权威）。

#### Scenario: Slicing respects reviewer independence and boundary contracts

- **WHEN** 用户在活动 OpenSpec 变更上调用 `plan` 模式
- **THEN** Orchestrator 生成 `.ai/relay/<change-id>/board.md`，每个 WP 均包含 OpenSpec 映射、精确接口契约、仓库与范围边界、全局红线及验证命令，且不包含仅修改单个类型或字段的微包

#### Scenario: Knowledge lookup happens once during planning

- **WHEN** 项目存在 `docs/solutions/` 经验文档
- **THEN** `plan` 模式在拆包时检索一次并将命中的路径写入相关 WP 的参考项，后续 `do` 与 `review` 阶段无需重复全库检索

#### Scenario: Coarse milestone slicing avoids serial high-risk fragmentation

- **WHEN** 单仓内多技术层模块高度耦合且需要跨多个会话额度完成同一高风险阶段
- **THEN** Orchestrator 优先将该阶段归并为 `L / 可断点` 粗粒度里程碑 WP 并依靠 `<= 15` 行断点跨平台接力，而非按分层拆成多个必须依次串行独立审查的局部 `H` 碎包

#### Scenario: Board includes dependency topology graph with WP table as sole authority

- **WHEN** `plan` 生成的 WP 数量达到 3 个及以上或存在 WP 间依赖关系，且后续 `do` / `review` 关闭 WP 或按 §7.3 镜像变更级 `PASS` 时
- **THEN** `board.md` 在 `## Work Packages` 下方包含带双引号节点标签与简短状态标记的 `mermaid flowchart LR` 依赖状态图，状态变更时一并更新表格 `Status`、对应节点行与顶部 `进度估算` 百分比；图、表或进度偶发不一致时以 WP 表格 `Status` 与 `占比` 列为唯一权威

#### Scenario: Continuous single-repo execution with change-level review preserves gates

- **WHEN** 用户在实施中途或开始阶段选择连续完成单仓内聚实现并在收口后由独立会话运行 `review change <change-id>`
- **THEN** `review change` 按既有 §7.2/§7.3 对 `board.md` 与 `tasks.md` 保持只读、继承同验收累计 `BLOCKER`/历史并完成所需 `M`/`H` 独立审查与修复后独立验证；后续 WP 会话将该报告 `PASS` 镜像写入 `board.md`（同步刷新 `Status`、节点与顶部进度）并勾选 `tasks.md` 直接收口，无需重复一轮 WP 审查

### Requirement: Two-axis difficulty and workload estimation

`plan` 模式 SHALL 在风险分级之外，为每个 WP 评定难度（`C1`–`C5`）、形态、体量（`XS|S|M|L`）、节奏（`可断点|建议连续`）与工作量占比（`Weight` / `占比`，整数百分比且总和恒为 `100%`，建议按 `5%` 步长粗估，仅累加 `[x] done` WP）。`L` 为单仓内聚可独立审查里程碑上限（`可断点` 可跨多额度窗口续跑）；跨仓、多阶段或超该上限 `> L` 范围 MUST 拆分，严禁改标为 `L` 规避；评估与占比均 SHALL NOT 触发审查门禁。

#### Scenario: Oversized scope triggers mandatory split

- **WHEN** 某候选 WP 跨越多仓库或独立运行边界、包含多个可独立交付与审查的阶段、混合可干净隔离的低风险 `S` 子集，或形成超出单一内聚里程碑且无法有界审查的巨型范围（`> L` / `XL`）
- **THEN** Orchestrator MUST 按真实边界拆分为多个 `<= L` 的独立或串联 WP，严禁通过改标为 `L` 规避拆分；反之单仓内同一高耦合内聚里程碑虽需跨越多个平台额度窗口，只要可在 `L` 内有界审查即保持为单一 `L / 可断点` WP 并靠断点续跑而非横切为串行碎包

#### Scenario: Estimation enables platform and reset-window selection

- **WHEN** 用户在执行前查看 `.ai/relay/<change-id>/board.md`
- **THEN** 每个 WP 均明确展示 `S/M/H` 风险、`C1`–`C5` 难度、`XS`–`L` 体量及 `可断点|建议连续` 标记，使用户可据此匹配订阅平台与等待重置时机，且 `S/C4` 无显式审查要求时不额外要求独立审查

#### Scenario: Workload weights sum to 100 percent and count only done WPs

- **WHEN** `plan` 生成 `board.md` 且随后某 WP 在 `do`、`review` 或 §7.3 镜像 `PASS` 下完成关闭
- **THEN** 所有 WP 的整数占比之和恒等于 `100%`（建议按 `5%` 步长粗估），且关闭时同步重算顶部 `进度估算`——仅累加 `[x] done` 的 WP 占比，不计入 `[~] in_progress`、`[~] blocked` 或待收口条目，占比也不影响任何 `S/M/H` 审查门禁

#### Scenario: Re-planning rebalances weights to 100 percent without changing review gates

- **WHEN** 实施过程中因范围调整对未完成 WP 进行拆分或合并重规划
- **THEN** 更新后的 WP 列表重新配平至合计 `100%`，同时保留既有累计审查历史与失败签名，且重分配后的占比不引入或免除独立审查门禁
