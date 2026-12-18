## Round 1

- **Change**: `streamline-post-review-closeout`
- **Verdict**: `FIX REQUIRED`
- **Reviewer**: Antigravity / Gemini 4 Neon (High)，独立会话，未参与提案编写或修订。提案累计 1 轮，未阻塞。
- **Scope & Inputs (SHA256)**:
  - `proposal.md`: `C8BB749AFC81C4B92D0192516A3EDA4BDD7DE2A7D60248B69D6CB0015C82EC80`
  - `design.md`: `28D4A4F141234DB8EBB500D27A11A3D3A4490C8D8DEDA98595EB2EA327BD8CC4`
  - `tasks.md`: `B1653DE0EC0D9F5155E6D7CAC60C07109CD0228BA3245661F5543502F2117494`
  - `specs/engrelay-v2-relay/spec.md`: `E86E6697864EB7D262C3B0DD6387E91EB3A1C2A51115428B5A5F54B8F5312989`
  - 对照现行 `openspec/specs/engrelay-v2-relay/spec.md`、`payload/docs/ai-collaboration/v2/RULES.md`、`SKILL.md`、`AGENTS.md`、`docs/development.md`。

### BLOCKER
- **B1 [P1, substantive-doc-gate-bypass]** `design.md` Decision 2 (L29)、Decision 3 (L33) 与 `spec.md` `尚有实质文档修正` (L168–170, L172–179)。Decision 3 仅豁免纯粹转录/索引/进度/已有证据引用差异，但 Decision 2 示例与 `spec.md` L170 允许执行者在 `finish demo scope: 4.2` 完成**实质架构文档修订**后，仅凭自检“验收语义未变”或“无新门禁”直接关闭 `4.2` 并 `Wait`，忽略 `4.2` 自身（或其所属 WP）原本可能存在的 `M`/`H`/显式审查门禁或 §1 `H` 下限。请拆清两件事：(1) 未改动产品/配置/测试逻辑或验收语义时，已通过的无关旧项继续继承 `PASS` 不重开；(2) 新修订的实质文档项自身仅在适用门禁为空（`Risk S`、无显式审查要求、不属于未解除的 `M`/`H` WP 且不触及 §1 `H` 下限）时才可自关，否则仅对该未审项路由 `review change <change-id>`。
- **B2 [P1, active-scope-routing-conflict]** `spec.md` L52 (`Actionable next-step recommendation card`) 与 `design.md` Decision 2 (L27)、`spec.md` L174 冲突且存在路由歧义：(1) `design.md` L27 与 `spec.md` L174 要求**已有聚焦范围未闭合时原样保留 `scope: <selector>`**，而 `spec.md` L52 要求优先缩小输出 `scope: <selector>`；(2) `design.md` L27 “没有唯一安全目标时给出编号选项并 Wait”置于剩余工作路由中，未区分“正式记录目标不安全/冲突（应 `Wait`）”与“无聚焦或聚焦闭合后仍余多项本地可执行任务（应路由 `finish <change-id>`，且 `spec.md` L52 遗漏了原主规范 L346 单就绪 WP 的 `do` 备选）”；(3) `spec.md` L52 末尾只读沙箱兜底仅提无法写 `tasks.md`/`board.md`，遗漏同样无法写 `docs/reviews/<change-id>/` 的情况。请统一优先级并对齐三处文本。
- **B3 [P1, tasks-violate-no-git-release-boundary]** `tasks.md` 3.2 (L19) 与 `AGENTS.md`、`docs/development.md` (L59–92) 及 `RULES.md` §7.2 冲突。3.2 在实施清单内要求用 `git archive` 发布暂存目录生成核对完整快照并按发布流程处理基线快照；但实施与 `review change` 阶段禁止擅自提交 Git 或改写根工作区 `snapshot.json`，未提交时 `git archive HEAD` 仅导出旧基线，导致 3.2 要么越权要么无法闭环。请将 3.2 改为在一次性完整工作树包副本上验证排除项与临时快照、明确禁改根 `snapshot.json` 与禁提交/归档/发布，并将 `git archive HEAD` 发布导出移至非勾选的 `Workflow follow-up`。

### NOTE
- **N1（150 行硬预算）**：现行 `RULES.md`（67 行）+ `SKILL.md`（65 行）已占 `132/150` 行，仅余 18 行；建议在 `tasks.md` 1.1 明确 `<= 150` 行预算并写全 `payload/docs/ai-collaboration/v2/skills/engrelay/SKILL.md`。
- **N2（交审前预检对齐）**：`design.md` L33 要求 `finish` 交审前预检“本地文档及正式记录目标，避免预填 `PASS`”，`spec.md` L162 仅写“预检本地文档”且缺对应 Scenario；建议补齐并纳入演练。
- **N3（路径基准与非 PASS 写禁令对齐）**：建议在 `design.md` Decision 1 明确 `docs/reviews/<change-id>/` 以 OpenSpec 变更所在主仓根解析，并在 `spec.md` L76（`FIX REQUIRED`/会话内 `(a)` 保持只读场景）同步列明禁止写入 `docs/reviews/<change-id>/`。

### ⚠️ Cannot verify
- `openspec validate streamline-post-review-closeout --strict` 在当前沙箱访问全局 npm 目录报 `EPERM` 未能执行（已人工核对 3 项 `MODIFIED Requirements` 标题与主规范一致及 `WHEN`/`THEN` 结构，实际 CLI 严格校验需在可执行环境中运行确认）。
- 本轮为提案只读审查；150 行预算落位、虚构夹具跨会话演练及 `scripts/test-v2-workflow.ps1` 回归待实施阶段验证。

## Revision Feedback (Round 1)

- 修订前四份输入 SHA256 与 Round 1 一致。保留原裁决、签名和累计 1 轮，待独立复查。
- B1 已修订。设计决策 2、3 与规范分别判断既有 PASS 和新增实质文档门禁，补充 H 级复审与空门禁自关对照场景。
- B2 已修订。设计决策 2 与五行卡场景统一未闭合聚焦优先、单项聚焦、多项整单、单就绪 WP 备选、档案只读补写和不安全目标等待。
- B3 已修订。任务 3.2 仅在一次性工作树包副本验证临时快照，禁止改根快照或提交、归档、发布。发布导出移至非勾选后续说明。
- N1 已采纳。任务 1.1 写全规范路径并核对合计 150 行上限。
- N2 已采纳。规范和任务 2.1 增补交审前预检目标与禁止预填 PASS 的演练。
- N3 已采纳。设计与规范明确主仓根路径，非 PASS 及会话内授权场景明确禁止写正式档案。
- openspec validate streamline-post-review-closeout --strict 通过，仅验证提案结构。未实施产品改动或运行行为夹具。

## Round 2

- **Change**: `streamline-post-review-closeout`
- **Verdict**: `PASS`
- **Reviewer**: Antigravity / Gemini 4 Neon (High)，沿用首轮独立审查会话，未参与提案编写或修订。提案累计 2 轮，未阻塞。
- **Scope & Inputs (SHA256)**:
  - `proposal.md`: `C8BB749AFC81C4B92D0192516A3EDA4BDD7DE2A7D60248B69D6CB0015C82EC80`（未改动）
  - `design.md`: `ABF7730225792CA87977B4F9F3194E9CA9F46DECF9190B5D7B776375DD564D48`
  - `tasks.md`: `4B46602ED5427092FF2F9BF692A42830C637D86C40CCB0BE27976BA2D097E8D5`
  - `specs/engrelay-v2-relay/spec.md`: `AE2ACD6FBF5D4C3ECCF68726DF7D8C20ED44F4299394C3A70EA626BE38E0CDB9`
  - `git status -s` 仅包含 `openspec/changes/streamline-post-review-closeout/*`，无产品或测试文件改动。

### BLOCKER
- 无。修订范围内未发现新增阻断问题。
- **B1 (`substantive-doc-gate-bypass`) 已解决**：`design.md` 决策 2/3 与 `spec.md`（L180–189）明确区分既有 `PASS` 继承与新修订实质文档自身门禁，补齐 `H` 门禁复审与空门禁自关对照场景，并纳入 `tasks.md` 2.1 演练。
- **B2 (`active-scope-routing-conflict`) 已解决**：`design.md` 决策 2 与 `spec.md`（L52、L168–174）逐句统一路由优先级（未闭合聚焦原样保留优先、无聚焦/闭合后单项聚焦与多项整单 `finish`、单就绪 WP 备选 `do`、只读兜底覆盖 `docs/reviews/<change-id>/` 与 `tasks.md`/`board.md`、仅正式记录目标不安全/冲突才 `Wait`）。
- **B3 (`tasks-violate-no-git-release-boundary`) 已解决**：`tasks.md` 3.2 改为一次性完整工作树包副本验证并明确禁改根 `snapshot.json`、禁提交/归档/发布，`git archive HEAD` 发布导出已移至非勾选 `Workflow follow-up`。

### NOTE
- 首轮 N1–N3 均已采纳（`tasks.md` 1.1 明确 150 行预算与完整 `SKILL.md` 路径；`spec.md` L162/L164–166 与 `tasks.md` 2.1 补齐交审前目标预检与禁预填 `PASS`；`design.md` L21 与 `spec.md` L76/L146 明确主仓根解析及非 `PASS`/会话内 `(a)` 禁写 `docs/reviews/<change-id>/`）。
- 实施阶段注意 `RULES.md` + `SKILL.md` 当前 `132/150` 行（仅余 18 行），规则表述须高度精炼以守住 150 行硬预算。

### ⚠️ Cannot verify
- 本会话沙箱内 `openspec validate --strict` 仍受全局 npm 目录 `EPERM` 限制未复跑（修订反馈记录已通过，仅验证结构）。
- 本轮仅复审提案；150 行预算落位、虚构夹具跨会话演练及 `scripts/test-v2-workflow.ps1` 回归待实施阶段验证。
