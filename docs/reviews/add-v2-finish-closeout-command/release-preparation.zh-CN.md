# EngRelay 2.3.0 发布准备

[English](release-preparation.md)

日期：2026-12-12。变更：`add-v2-finish-closeout-command`。

七项实施任务均完成。保留实施 Round 1 FIX REQUIRED 与 Round 2 PASS，提案阶段历史单独保留。[独立发布审计](2026-12-12-release-review.md)通过，无必修问题。归档和发布检查不重置审查计数。

## 归档与提交范围

提案归档至 `openspec/changes/archive/2026-12-12-add-v2-finish-closeout-command/`。主规范同步一项新增、五项修改要求，保留原标题、用途与未涉及场景。实际归档校验与干净包结果将在执行检查后的发行元数据提交中记录。

提交已审产品、受影响测试、双语说明、版本元数据、主规范与公开归档和审查摘要。私有运行态报告、夹具日志、生成的宿主 Skill 和工具缓存继续忽略。无关的本地 `skillsScope: project` 设置保留在本地，不纳入发布提交。保留 MIT 许可证与第三方声明，本变更未引入第三方提示词文本。

## 干净包检查

从源码提交使用 `git archive` 导出到 GUID 临时目录，仅在 staging 副本执行 `update-snapshot.ps1 -Version 2.3.0 -ForRelease` 生成候选清单。PowerShell 5.1 和 PowerShell 7 使用内容一致的独立包副本，日志置于安装包外。计划执行 v2 工作流、配置兼容和公开包三套受影响检查；此处结果待实际执行，不提前声明通过。

## 验证边界

现有虚构演练按已记录证据保留，不为发布整理重放已删除的代理会话。外部 Codex/Cursor/Claude 宿主加载、真实额度切换、普遍遵从、token 节省与业务验收未验证。未运行 Mermaid 渲染。检查不安装到源码仓库或真实项目。
