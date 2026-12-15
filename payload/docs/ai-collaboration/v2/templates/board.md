# Relay Board: <change-id>

- OpenSpec: `openspec/changes/<change-id>/` (`proposal.md`, `design.md`, `specs/`, `tasks.md`)
- 进度估算：已完成 `0%`（仅累加 `[x] done` 的 WP 占比；表格 `Status` 与 `占比` 为唯一权威）
- Progress Ledger (append 1 line per completed/blocked WP; retain cumulative verdicts & failure signatures per unfinished OpenSpec item):
  - `(none yet)`

## Global Constraints

1. `<Exact cross-WP contract field, column, flag, or forbidden action from OpenSpec/repo>`

## Work Packages

| WP | 模块 | OpenSpec | 风险 | 难度 | 体量/节奏 | 占比 | 审查要求 | 依赖 | 状态 | 负责/审查 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| WP-01 | `<backend>` | `<1.1>` | `H` | `C3` | `M / 可断点` | `25%` | 独立审查 + 修复后独立验证 | - | `[ ] todo` | `-` |
| WP-02 | `<app>` | `<2.1–2.2>` | `H` | `C4` | `L / 可断点` | `55%` | 独立审查 + 修复后独立验证 | WP-01 | `[ ] todo` | `-` |
| WP-03 | `<ui>` | `<3.1>` | `S` | `C2` | `XS / 可断点` | `20%` | 无（自测关闭） | WP-02 | `[ ] todo` | `-` |

```mermaid
flowchart LR
    WP01["WP-01 [ ] 后端接口"] --> WP02["WP-02 [ ] 核心链路与重放"]
    WP02 --> WP03["WP-03 [ ] 状态展示"]
```

### WP-01: <Title>
- **Shape**: `<ui|backend|concurrency|integration|docs|ops>`
- **Repo & Diff Scope**: `<primary boundary: repo path(s), base ref/range, or file boundary; not an exclusive whitelist blocking same-repo contract test-fixture adaptation>`
- **Interfaces**: Consumes `<none or upstream contract>`; Produces `<exact API/file/schema>`
- **References**: `<docs/solutions/... or none>`
- **Deferred / Handoff**: `<none or explicit downstream WP + dependency for cross-boundary checks>`
- **Done & Verify**: `<observable acceptance + exact command(s)>`
