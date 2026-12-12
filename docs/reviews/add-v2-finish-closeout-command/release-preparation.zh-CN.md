# EngRelay 2.3.0 发布准备

[English](release-preparation.md)

日期：2026-12-12。变更：`add-v2-finish-closeout-command`。

七项实施任务均完成。保留实施 Round 1 FIX REQUIRED 与 Round 2 PASS，提案阶段历史单独保留。[独立发布审计](2026-12-12-release-review.md)通过，无必修问题。归档和发布检查不重置审查计数。

## 归档与提交范围

提案归档至 `openspec/changes/archive/2026-12-12-add-v2-finish-closeout-command/`。主规范同步一项新增、五项修改要求，保留原标题、用途与未涉及场景。六个需求正文均与增量一致，39 个场景标题齐全。归档前 `openspec validate add-v2-finish-closeout-command --strict` 通过。归档后 `openspec list` 返回 `No active changes found.`；`openspec validate --specs --strict` 和 `openspec validate --all --strict` 均返回 `Totals: 3 passed, 0 failed (3 items)`。

提交已审产品、受影响测试、双语说明、版本元数据、主规范与公开归档和审查摘要。私有运行态报告、夹具日志、生成的宿主 Skill 和工具缓存继续忽略。无关的本地 `skillsScope: project` 设置保留在本地，不纳入发布提交。保留 MIT 许可证与第三方声明，本变更未引入第三方提示词文本。

## 干净包检查

源码提交：`6f6c375ba1dc87edb316cd8920842476f55eb57b`。使用 `git archive` 导出到 GUID 临时目录，仅在 staging 副本执行 `update-snapshot.ps1 -Version 2.3.0 -ForRelease` 生成清单。两个宿主使用字节一致的独立包副本，日志置于安装包外。

| 检查脚本 | Windows PowerShell 5.1.26100.10248 | PowerShell 7.7.1 |
| --- | --- | --- |
| test-v2-workflow.ps1 | PASS：62 次调用 / 48 项检查 / 0 失败 | PASS：64 次调用 / 48 项检查 / 0 失败 |
| test-workflow-profiles.ps1 | PASS：83 次调用 / 32 项检查 / 0 失败，退出 0 | PASS：83 次调用 / 32 项检查 / 0 失败，退出 0 |
| test-public-package.ps1 | PASS：7 次调用，2 项通过 / 1 项历史用例跳过，退出 0 | PASS：7 次调用，2 项通过 / 1 项历史用例跳过，退出 0 |

PS 5.1 因权限不足跳过两个可选文件符号链接用例，PS 7 均已执行；两者均执行了目录连接点检查。未提供 v1.6.1 冻结历史包，因此该升级用例跳过。原实施记录中的 PS 7.6.10 结果保留为历史证据，不改称本次发行结果。

最初的私有汇总脚本在 v2 套件已输出 PASS 且日志零失败之后，误读预期失败子用例遗留的 LASTEXITCODE。修正汇总检查后复用输入一致的 v2 已完成结果，仅以独立子进程执行剩余套件；未修改包内容，也未重跑 v2 套件。

快照 SHA256：`d3678dd2627f4438eb0a8ba11b5435ad1bf5d2bdf82c6654c27411ddd12b255c`。清单包含 89 个文件、合计 1,456,889 字节，完整包连同 snapshot.json 共 90 文件。测试后两个包副本的文件集、长度、文件哈希和快照字节仍完全一致。测试过的快照在发行元数据提交中覆回源码。最终 HEAD 压缩包须与该清单和快照一致；随包提供 SHA256，上传草稿附件后下载核对哈希，再公开发布。

提交文件脱敏扫描未发现未处置的本机路径或凭证特征；本地 Markdown 文件链接及 `git diff --cached --check` 通过。仅提交已审源码、归档和脱敏摘要；这属于有限审计，不能视为穷尽扫描。OpenSpec 和审查记录继续由 `.gitattributes` 排除在安装导出之外。

## 验证边界

现有虚构演练按已记录证据保留，不为发布整理重放已删除的代理会话。外部 Codex/Cursor/Claude 宿主加载、真实额度切换、普遍遵从、token 节省与业务验收未验证。未运行 Mermaid 渲染。检查不安装到源码仓库或真实项目。
