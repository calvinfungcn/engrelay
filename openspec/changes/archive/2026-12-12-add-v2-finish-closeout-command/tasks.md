# Tasks

## 1. 核心规则与统一 Skill 更新（150 行预算内）

- [x] 1.1 更新 `payload/docs/ai-collaboration/v2/RULES.md`：新增 `finish [<change-id>]` 执行与无 `plan` 直出规则（含 `.ai/relay/<id>/finish.md` `<= 60` 行摘要与 `<= 15` 行断点、无看板严格沿用 §1 `S/M/H` 下限与 `> L` 边界、波及既有 `[x]` 验收时于断点或转审前仅重开受影响验收并刷新 `tasks.md`/`board.md` 与保留历史计数、空门禁自关 vs `review change`、独立 `review change PASS` 输入匹配且覆盖对应验收后无重审镜像收口及漂移/部分覆盖拒绝、`finish` 与 `change` 共用活动锚点）、`do` 遇上游 WP 缺陷拒改越界时禁止输出自指 `do <id> <WP-XX>` 约束、§5.2 `finish` 累计历史继承、§5.3 区分审查车道只读停机与执行车道会话内一步 `(a)` 记录并当场修复，以及 §6.1 末包首选 `finish` 与单命令推荐卡规则；核对正文保持全原创 MIT 且与 `SKILL.md` 合并总行数 `<= 150` 行。
- [x] 1.2 更新 `payload/docs/ai-collaboration/v2/skills/engrelay/SKILL.md`：同步 frontmatter `description`、`Target lock` 锚点规则、`plan`/`do`/`review` 在仅剩最后 1 个未完成 WP 时推荐 `Command: finish <change-id>` 与 `Alternate: do <change-id> <WP-XX>`、`review proposal PASS` 推荐 `Alternate: finish <change-id>`、`review change PASS` 待镜像时推荐 `Command: finish <change-id>`、`do` 上游缺陷防自指路由，以及 `## Mode: finish [<change-id>]`（含 §1 `H` 下限、Reopen-on-Edit 与输入匹配/范围覆盖镜像护栏）和执行车道一步 `(a)` 执行指令；通过行计数检查验证 `RULES.md + SKILL.md <= 150` 行、`agent-rules.md <= 18` 行且 v2 10 文件安装投影不变。

## 2. 只读诊断 `doctor.ps1` 与双宿主脚本测试

- [x] 2.1 更新 `payload/docs/ai-collaboration/v2/scripts/doctor.ps1`：新增 `.ai/relay` 下 `finish.md` 全扫描（经 `Safe-Path` 校验并输出 `Finish closeout records found=<N>; read-only inspected.`），并在无 `board.md` 时识别有效直出状态（`$id -ne 'archive'` 且存在 `openspec/changes/<id>/` 与 `.ai/relay/<id>/finish.md` → `Active relay change=$id (valid: direct finish, no board)`）；保持严格零写入并保留既有 `V2-19` 输出字符串不变。
- [x] 2.2 扩展 `scripts/test-v2-workflow.ps1`：新增针对 `finish.md` 与无 `plan` 直出 `CURRENT` 指针的双宿主只读测试（有效直出指针退出 0 零写入、缺失 `openspec/changes/<id>` 或 `archive` 指针报失效、独立非 `CURRENT` 指向目录含重解析点/目录连接点/可选文件软链的 `finish.md` 触发 `Safe-Path` 退出 1 零写入），并在 Windows PowerShell 5.1（及已安装时的 PowerShell 7 `pwsh`）运行 `scripts/test-v2-workflow.ps1`、`scripts/test-install-matrix.ps1` 与 `scripts/test-release-export.ps1` 验证全通过且 `coreLines <= 150`。（注：本仓实际回归脚本为 `scripts/test-v2-workflow.ps1` 与 `scripts/test-workflow-profiles.ps1`，已在两台宿主全通过。）

## 3. 虚构临时目录独立子代理行为演练与核验

- [x] 3.1 在隔离 `%TEMP%` 虚构项目夹具中完成全部 5 项行为演练并将核验记录保存至 `docs/reviews/add-v2-finish-closeout-command/`：
  - Drill A（无 `plan` `H` 边界分类、独立修复后验证与漂移拒绝）：对无 `board.md` 且触及鉴权/共享契约边界的虚构变更执行 `finish <change-id>`，验证严格按 §1 下限评为 `H`（不降级 `M`/`S`）并拒绝自关、路由 `review change <change-id>`；当 `review change` Round 1 报出 `H` 级 `BLOCKER` 且实施者仅完成自检修复后，验证 `finish` 不得镜像关闭 `tasks.md`；随后独立 `review change` 完成修复后独立验证并输出 `PASS`；再构造负向漂移用例（`PASS` 后修改产品源码），验证 `finish` 拒绝镜像并重路由 `review change`，最终在输入重新匹配且验证通过的 `PASS` 下由 `finish <change-id>` 无重审镜像勾选 `tasks.md` 并输出 `Command: none`。
  - Drill B（无 `plan` 低风险直关）：对无 `board.md` 且无显式审查要求的 Risk `S` 虚构变更执行 `finish <change-id>`，验证自检通过后直接写入 `finish.md`、勾选 `tasks.md` 并输出 `Command: none`。
  - Drill C（末包推荐、受影响已完成 WP 重开及部分 `PASS` 拒绝强行 `100%`）：验证多 WP 看板仅剩最后 1 个 WP 时推荐 `Command: finish <change-id>` 与 `Alternate: do <change-id> <WP-XX>`；在 `finish` 中就地修复源自已标 `[x] done` 上游 WP 的跨包联调缺陷，核验在 `Checkpoint` 暂停及转入 `review change` 前的中间态——仅受波及上游 WP 从 `[x] done` 重开为 `[~] in_progress`、撤销受影响 `tasks.md` 勾选、失效旧 `PASS`（保留累计历史计数）并刷新 Mermaid 节点、`Progress Ledger` 与顶部进度（扣减权重），且未受影响已完成 WP 保持 `[x] done`；构造负向部分 `PASS` 用例（`review change PASS` 仅覆盖部分剩余/重开验收），验证 `finish` 仅闭合已覆盖子集且拒绝强行将 `board.md` 标为 `100%`；最终在同时覆盖重开上游修复与剩余任务的全量 `review change PASS` 下由 `finish` 按 §7.3 三联动关闭 `board.md` 至 `100%` 并勾选 `tasks.md`。
  - Drill D（阻塞拒绝、一步 `(a)` 与 `do` 防自指）：验证未授权 `[~] blocked` 时 `finish` 严格零写入拒绝（保持 `CURRENT` 字节/缺省不变并输出 `Command: Wait`）；对比执行车道会话内收到显式 `(a)` 后保留计数当场修复 vs 审查车道保持只读停机；验证 `do <id> <WP-XX>` 遇上游缺陷时不再输出自指 `do <id> <WP-XX>`。
  - Drill E（断点与隔离）：验证 `finish` 额度不足追加 `<= 15` 行 `Checkpoint` 不触发审查且可跨平台续跑；验证存在 `finish.md` 与 `CURRENT` 时 `WorkflowMode: optional` 永不自动激活或写入。

## 4. 双语文档与变更日志同步

- [x] 4.1 同步更新 `payload/docs/ai-collaboration/v2/README.md` 与 `payload/docs/ai-collaboration/v2/README.zh-CN.md`：更新 8 命令速查表（加入 `finish [<change-id>]`）、更新包含无 `plan` 直出与末包 `finish` 收口的 Mermaid 命令链流程图，并在日常剧本中明确何种低复杂度内聚变更适合直走 `finish`、何时遇到 `> L`/跨仓/多独立交付阶段必须改走 `plan`；检查两份文件双语对齐且无任何私有项目名称或路径。
- [x] 4.2 同步更新根目录 `README.md`、`README.zh-CN.md`、`CHANGELOG.md` 与 `CHANGELOG.zh-CN.md`，记录本变更引入的 `finish` 命令、直出无 `plan` 路径、一步 `(a)` 执行与防自指路由；本步严禁改动根工作区 `snapshot.json` 或自动提交/归档/发布。

## Workflow follow-up

- 完成第 1–4 节实施与虚构目录演练后，由独立审查会话执行 `review change add-v2-finish-closeout-command` 完成变更级审查与修复闭环。
- 经负责人确认后归档 OpenSpec 变更 `add-v2-finish-closeout-command`，按发布规范在干净暂存目录重新生成 `snapshot.json`（不修改开发态工作区发布包外多余状态），并等待明确的 Git 提交/发布指令。
