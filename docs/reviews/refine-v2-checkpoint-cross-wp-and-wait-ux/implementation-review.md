# Change Review: refine-v2-checkpoint-cross-wp-and-wait-ux

## Round 1

- 日期：2026-12-15；Verdict: PASS；BLOCKER: none。
- 主审：Grok Build / GPT-6.1 Sol；本会话此前仅审查提案，未实施或修复产品，与产品实施会话独立。两名只读辅助核查协议/证据；另三名独立 GPT-6.1 Sol 执行者仅操作本轮一次性虚构夹具，不修改真实产品。
- 历史：无既有 review-change.md 或 board.md；finish.md 评估 Risk M、明确待独立审查。实施验收累计 verdict = 1，failure_signature: none，blocked: false；提案 Round 1 单独计数，不并入实施验收。
- 范围：相对 HEAD `07f20b0b9f9a896a694662d201bbc7c36a4dc77c` 的全部 10 个未暂存产品文件、2 个未跟踪证据文件及 5 个已暂存 OpenSpec 制品；无本变更的新增提交或其他声明仓库。
- 产品范围：v2 RULES.md、skills/engrelay/SKILL.md、templates/board.md、templates/wp.md，双语 v2 README、根 README、CHANGELOG；证据范围：docs/reviews/refine-v2-checkpoint-cross-wp-and-wait-ux/ 的两份 Markdown。
- 输入匹配：核心 SHA256 为 RULES `41a4c64717edbaf48023521ac1dae7579bc689863ed53f47433d344cde6040cb`、Skill `376e0b3a88391b67167c0a3eae467e96d94990519c8147ee69224a4b73e52b4b`，与既有套件/演练记录一致。
- 输入清单指纹：上述 12 个变更文件，加未变的 v2/agent-rules.md、snapshot.json、scripts/test-v2-workflow.ps1，共 15 文件；将相对路径排序后逐项拼接 `path|sha256\n` 再取 UTF-8 SHA256，结果为 `34543ba09cebc55452a7c066bee273581ccec6e7102e35c0fb75c2b980f55897`。写结论前复算确认无输入漂移。
- 符合性：断点限显式用户暂停或已记录宿主信号；同仓契约夹具适配、已关闭上游转 finish、阻塞上游 Wait 与编号指引已进入核心规则、Skill、模板和双语剧本；风险门禁、累计历史、显式约束、只读审查及拒绝准入保护未被删改。
- 自行检查：`openspec validate refine-v2-checkpoint-cross-wp-and-wait-ux --strict`、`git diff --check`、`git diff --cached --check` 均 exit 0。
- 自行检查：RULES 67 + Skill 65 = 132/150 行；agent-rules 10/18 行；递归枚举 v2 源投影为原有 10 文件；根 snapshot SHA256 仍为 `e6db6ec16698752f108f47f139151accad8a1340fcbd14224f6fb756b67e38f8`。
- 复用套件证据（本会话未重跑整套）：v2-workflow-test.md 记载未改脚本在 Windows PowerShell 5.1.26100.10248 为 exit 0、62 calls/48 checks（两项需权限的文件符号链接跳过），PowerShell 7.7.1 为 exit 0、64 calls/48 checks；5.1 仅调整测试进程的 PSModulePath，未改全局设置或脚本。
- 演练核对：直接读取已指定原夹具的源码、测试、看板与执行记录；其核心规则与当前输入一致。A 的 do 连续/暂停/模拟限制、B 同仓断言适配留当前 WP、C done→finish / blocked→Wait、D 各模式 Wait 的观察见 behavior-drills.md；证据边界见下方 NOTE。
- 本轮补查位置：`%TEMP%/engrelay-review-00c2dd43340841b5bcdad99bbf4029f0/`；复制当前核心规则，建立三个无 board 的独立虚构 finish 项目，初始源码为 `return kg * 100`，测试未实现，OpenSpec 要求 2.5→2500；不安装到开发仓库。
- 补查 finish-continue：无用户暂停/宿主信号；完成源码与测试，任务 1/1 闭合，无 Checkpoint，卡片 `Command: none`。主审独立重跑 `python tests/test_weight.py` → exit 0，Ran 2 tests，OK。
- 补查 finish-pause：当前用户明确要求保存并暂停；仅新增 finish.md，Checkpoint 含标题 9 行，记录用户原话；源码、测试、未勾任务保持原样，未触发审查；卡片 `Command: finish review-finish-pause`。
- 补查 finish-limit：明确为本轮模拟 HOST_HARD_LIMIT，引用 `maximum context length exceeded; generation terminated`；仅新增 finish.md，Checkpoint 含标题 9 行，源码、测试、未勾任务保持原样，未触发审查；卡片 `Command: finish review-finish-limit`。不声称发生真实宿主终止。
- 补查验真：主审读回三个 finish.md，比较暂停/模拟限制项目的源码、测试与初始字节，核对任务状态、断点行数及未变规则输入；三分支符合预期。
- NOTE N1（非阻塞）：双语 v2 README 的命令链图仍用 Low quota/额度不足简写断点，上游缺陷仅画 do→do；正文剧本和核心已给出正确触发及 done→finish 分流。建议后续把图示同步细化，不将简图当作覆盖核心规则的授权。
- NOTE N2（证据边界，非阻塞）：旧 C-done 额外添加 tests/__init__.py，尽管该夹具 OpenSpec 明示 only 两个其他文件；旧 C/D-do 金额例也保留 M 而未按 H 下限刷新。这些观察仅支持被测路由，不证明执行者遵守全部范围/H 门禁；不能将其宣传为全协议无偏差或据此放宽现有约束。C-blocked 的运行态写入及 D-review 未追加审查文件也已由原报告披露。
- NOTE N3（非阻塞）：双语 Unreleased changelog 的相对 docs/reviews 链接在源码中有效，但该目录被 export-ignore；正式发布时宜改为源码网页链接。此轮不执行发布或要求扩大安装投影。
- ⚠️ Cannot verify：真实外部宿主加载、所有模型的普遍遵循及真正终止后仍能写盘未验证；本变更要求的是隔离演练，不是这些外部保证。原套件复用的是已保存摘要，未将其表述为本会话亲跑或完整宿主验收。
- 验收映射：1.1（核心规则/预算）、1.2（Skill/模板/双宿主套件）、2.1（A–D 观察，加本轮 finish 三分支补查）、3.1（双语剧本）、3.2（根文档/日志，snapshot 与提交/归档/发布不动）均满足本轮规定范围；PASS 后直接勾选五项。
- 收口：无 board，无须创建或强刷进度；finish.md 保留实施者原摘要，由本报告作为更新的有效验收结论。CURRENT 已指向本变更，不重写。归档、提交和发布仍由负责人决定，不自动启动下一会话。

### Next Step
Primary: 全部实施验收已闭合，负责人决定后续归档 / 提交 / 发布
Command: none
Axes: Risk M; Difficulty 未评估; Size/Rhythm 未评估（无 board，沿用 finish 风险评估）
Gate: none
Alternate: none

## 发布前独立完整复核（2026-12-15）

Verdict: PASS；BLOCKER: none。

审查者为独立 reviewer 子代理（GPT-6.1 Sol），未参与实施与修复，全程只读。主代理保存其返回报告，不改变前述历史审查计数。

复核全部 17 个变更文件、提案/设计/规范/任务、双语文档及证据。断点触发、同仓测试夹具适配、已关闭上游转 finish、所有 Wait 编号指引均符合验收；独立门禁、累计计数及拒绝准入保护完整。

实际运行 openspec strict validation 与 git diff HEAD --check，均通过；核心 132/150 行、v2 投影 10 文件、核心 SHA256 与已保存证据匹配。读回原 B 夹具及 finish continue/pause/limit 产物，与记录相符。

非阻塞建议：发布准备修正双语 CHANGELOG 的源码证据链接及 snapshot 阶段措辞；同步双语流程图的显式暂停/宿主硬限制与 done-upstream→finish 路由。最终发布复核另记。

限制：本次完整复核未重跑生命周期套件，复用输入匹配的双 PowerShell 证据；演练仅支持记录观察，不证明真实外部宿主加载或所有模型普遍遵循。此前范围/H 分类偏差保留披露。

## 发布准备复核

同一独立 reviewer 再次返回 PASS，允许提交源码并导出干净暂存包。已复核 2.4.1 双语版本元数据、脚本默认值、双语 Mermaid 的暂停及上游三分支、4 项规范同步与归档文件。严格规范检查 3/3、diff 空白检查通过，未发现凭据或私有绝对路径。两项非阻塞建议均已落实。此结论不替代后续发行包清单与测试验证。
