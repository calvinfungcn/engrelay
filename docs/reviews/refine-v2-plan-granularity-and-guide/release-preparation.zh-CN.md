# EngRelay 2.2.0 发行准备

[English](release-preparation.md)

日期：2026-12-04。变更：`refine-v2-plan-granularity-and-guide`。

五项实施任务均已完成。[审查摘要](index.zh-CN.md)保留实施第 1 轮 FIX REQUIRED 和第 2 轮 PASS；提案阶段历史单独保留。归档与包验证不新增实施 verdict，也不重置审查计数。

## 归档与源码检查

变更已归档至 `openspec/changes/archive/2026-12-04-refine-v2-plan-granularity-and-guide/`。两个修改需求与增量一致；既有主规范 Purpose 和无关需求均保留。`openspec list` 输出 `No active changes found.`，`openspec validate --all --strict` 输出 `Totals: 3 passed, 0 failed (3 items)`。

公开虚构演练记录已去除本机路径。私有运行态、原始审查报告、日志和本机工具继续忽略；审查索引和发行说明只发布有界摘要。原 MIT 许可证及第三方声明保留。

## 干净候选包验证

发行准备目标为 2.2.0。先提交源码，再以 `git archive` 干净导出；仅在一次性 staging 包运行 `-Version 2.2.0 -ForRelease` 生成 `snapshot.json`。最终干净包结果及输入标识将在发布前补录。包检查不能证明外部 Codex/Cursor/Claude 宿主实际加载、真实额度切换、token 节省或所有 Agent 遵从。Mermaid 仅作静态检查，未运行渲染器。
