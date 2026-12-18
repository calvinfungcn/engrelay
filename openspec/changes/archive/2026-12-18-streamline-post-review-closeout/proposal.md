# Proposal

## Why

独立审查已经给出 PASS 时，若项目要求将结论写入正式评审记录，现有白名单仍要求执行者再开一次 finish 转录。复合验收还会把文档修正、独立验证和现场证据混在一起，使用户难以判断再次执行的原因。

## What Changes

- 允许 review change 在 PASS 后同步当前变更明确要求的正式评审记录，保留独立性与历史，写入失败可安全续接。
- 让审查和 finish 按剩余事项选择 none、Wait 或限定范围的 finish，明确哪些变化需要重新审查。
- 在提案评审和计划阶段提示按责任与证据拆分验收，保留已有复合任务及 WP 权重。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

- `engrelay-v2-relay`：调整独立审查写入权限、收尾交接、有效结论继承和验收映射。

## Impact

涉及 v2 RULES、规范 Skill、交接示例、双语文档及一次性夹具验证。保留命令、五行卡片、角色与安装路径。排除 Lite、Full、运行时编排、真实项目修改和发布。
