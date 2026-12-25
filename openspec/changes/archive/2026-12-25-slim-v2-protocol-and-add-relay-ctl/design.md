# Design

## Context

`v2.6.0` 基线（`9923836`）中，`RULES.md` + `SKILL.md` 受单一逻辑行数 `<= 150` 约束，已膨胀至 57,809 字节（平均 >400 B/行）。同时 `scripts/manage.ps1` 通过固定 `$files` 清单校验 v2 部署指纹，因此将 v2 部署集合从 10 文件扩展为 15 文件时，若不显式兼容旧布局指纹，会导致所有存量 `v2.5.0–v2.6.0` 项目在 `Upgrade` / `Status` / `Uninstall` 时报 `Invalid v2 deployment fingerprint or layout`。

## Goals / Non-Goals

- **Goals**:
  1. 在不丢失任何 `v2.6.0` 行为契约的前提下，将常驻核心（`RULES.md` + `SKILL.md`）降至 `<= 14,336` 字节且单行正文 `<= 300` 字符。
  2. 提供零依赖、Fail-Closed 的 `relay-ctl.ps1` 辅助脚本与可诊断的 `stop-hook.ps1 -Explain`。
  3. 通过 `common.ps1` 消除 v2 脚本间的重复安全/编码/Trigger 工具代码，并保证 `stop-hook.ps1` 缺失依赖时仍 fail-open。
  4. 无缝兼容旧版 v2 9 文件与 10 文件（含/不含 `-StopHookTarget`）布局升级。
- **Non-Goals**:
  1. 不改写 `manage.ps1` 内部模块结构（留作独立后续变更）。
  2. 不改动 `full`/`lite` 协议内容或 manifest v2 schema。
  3. 不刷新根目录 `snapshot.json`，不在本变更内宣称真实宿主 E2E 已通过。

## Decisions

### 1. 双指标核心预算与按需参考分层
- 将 `doctor.ps1` 与 `test-v2-workflow.ps1` 的核心预算改为：
  - `RULES.md` + `SKILL.md` 字节总和 `<= 14,336`（14 KB）。
  - 非围栏代码块、非 Markdown 表格行（`^\s*\|`）、非独立 URL/引用链接行（`^\s*(?:-\s*)?https?://` 或 `^\s*\[[^\]]+\]:\s*https?://`）的单行字符长度 `<= 300`。
- 低频细则拆入 `docs/engrelay/references/` 并在 `RULES.md` 与 `SKILL.md` 中显式索引：
  - `references/triage-protocol.md`：两轮熔断、`failure_class`、`triage` 两阶段协议、`(a)` 与单次跨车道预算。
  - `references/change-review-and-archive.md`：`review|fix proposal|change`、追加报告、正式记录白名单与安全边界、同验收继承、只读准入。
  - `references/edge-cases.md`：`CURRENT` 双阶段锁与强制前缀、`scope:` 聚焦、`Reopen-on-Edit`、同仓夹具 vs 上游缺陷、只读沙箱 `PASS` 镜像兜底、不可恢复工具阻塞。

### 2. 零契约丢失映射表（vs `v2.6.0`）

| `v2.6.0` 契约要点 | 归属位置 |
| --- | --- |
| `never pre-fill \`PASS\`` 与交审前预检 | `RULES.md`（`finish`） |
| `docs/reviews/<change-id>/`、`do not copy private logs`、`primary repo root`、`link escape`、`consume a review round` | `references/change-review-and-archive.md` |
| `` `review proposal` writes only `review-proposal.md` ``、`Other review modes` 禁写归档、`review proposal PASS` 路由 | `references/change-review-and-archive.md` & `RULES.md` |
| `overrides the last-ready-WP default`、`do not narrow`、单剩余项 scoped `finish` / 多项无聚焦 `finish` | `RULES.md` & `references/change-review-and-archive.md` & `references/edge-cases.md` |
| `composite task`、`parallel checklist` 禁令 | `RULES.md`（`plan`） |
| `DONE\|DONE_WITH_CONCERNS\|NEEDS_CONTEXT\|BLOCKED` 四态与处置 | `RULES.md`（`do`） |
| `extension, path, or commit`、`empty \`S\` gate`、`not §1 \`H\``、不可证明输入匹配重开受影响项 | `references/edge-cases.md` |
| `` Write only `.ai/relay/<change-id>/` `` | `RULES.md`（`review`） |

### 3. `manage.ps1` 三层 v2 布局识别（`-V2Layout`）
将 `Get-BasePlan` 与 `Get-Plan` 的 `[switch]$LegacyV2NoStopHook` 替换为 `[ValidateSet('current','v2-legacy-10file','v2-legacy-no-stop-hook')][string]$V2Layout = 'current'`：
- `current`：15 文件（含 `common.ps1`、`relay-ctl.ps1`、`references/*.md`）。
- `v2-legacy-10file`：10 文件（`v2.5.0–v2.6.0`，含 `stop-hook.ps1`），在 `Get-InstalledLayout` 中使用清单记录的 `$stateHooks` 进行精确指纹比对，因此无 Hook 与已启用 `codex`/`agy`/`grok`/`all` 的存量项目均可平滑升级。
- `v2-legacy-no-stop-hook`：9 文件（`v2.0.0–v2.4.1`，无 `stop-hook.ps1`），仅在 `$stateHooks.Count -eq 0` 时参与比对。
- 未通过任一合法布局指纹比对的清单继续抛出 `Invalid v2 deployment fingerprint or layout` 并保持零写入。

### 4. `common.ps1`、`stop-hook.ps1` 与 `relay-ctl.ps1` 安全与健壮性
- **`common.ps1`**（纯 ASCII、无 BOM）：提供 `Test-EngRelayChangeId`、`Read-EngRelayUtf8`、`Get-EngRelaySha256`、`Test-EngRelayNoReparse`、`Resolve-EngRelaySafePath`（先对 `$Base` 执行 `[IO.Path]::GetFullPath($Base).TrimEnd('\','/')`）、`Test-EngRelayCheckpointTriggerValue`。
- **`stop-hook.ps1`**（保留 UTF-8 BOM `EF BB BF`）：先定义 `Emit-Allow` / `Emit-Block` 与 `$script:diag`，再将 dot-source `common.ps1` 放入 `try/catch`，缺失或损坏时以 `common_load_failed` fail-open（`exit 0`，Agy 输出 `{}`）。新增 `-Explain` 输出结构化 JSON 诊断。
- **`relay-ctl.ps1`**（纯 ASCII、无 BOM）：
  - `resolve`：先读取并检查 `.ai/relay/CURRENT`；若文件存在但为空、含换行或不符合 `Test-EngRelayChangeId` 则立即 Fail-Closed（`status='invalid_current'`，`exit 1`）。仅在 `CURRENT` 缺失或语法合法但锚点已失效时才回退至唯一候选；候选扫描通过 `Safe-Path` 拒绝任何重解析点/junction。
  - `sync-board`：实现反引号感知且支持 `\|` 转义的 `Split-MarkdownTableRow`；从表头行（`^\|\s*WP\s*\|`）动态识别 `Weight`/`占比` 与 `Status`/`状态` 列索引；拒绝 `$LedgerNote` 内嵌 CR/LF；在 `Progress Ledger` 小节内替换 `(none yet)` 或按时间顺序**追加**到已有条目末尾；输出 `mermaidUpdated` 与 `progressUpdated`。
  - `checkpoint`：写入前调用 `Test-AnchorExists` 校验活动锚点存在（不存在则报错且零写入）；拒绝 `Trigger`/`TurnId`/`Scope` 内嵌 CR/LF；按序列化后真实换行计数强制 `<= 15` 行。
  - `validate-card`：剥离空行与可选 `Next Step` 标题，分离位于 `Primary:` 前的编号选项行（`^[1-3]\.\s+\S+`），校验正文恰好 5 行非空键（`Primary`/`Command`/`Axes`/`Gate`/`Alternate`）；校验 `Command` 语法属于合法 v2 命令/保留字（`none`/`Wait`）；`Command: Wait` 强制要求 1–3 条编号选项，非 `Wait` 禁止携带编号选项。

### 5. 编码与测试策略
- 含非 ASCII 字符的 `stop-hook.ps1` 与 `test-v2-workflow.ps1` 必须保留 UTF-8 BOM（`EF BB BF`），确保原生 Windows PowerShell 5.1（CP936）零解析错误。其余 `.ps1` 文件保持纯 ASCII（无 BOM）。
- 全部生命周期测试在一次性 `$env:TEMP` staging 包运行，根目录 `snapshot.json` 保持不动；同时在 Windows PowerShell 5.1 与 PowerShell 7（`pwsh`）上执行全量受影响测试并验证真实 `git archive 9923836`（`v2.6.0`）平滑升级路径。

## Risks / Trade-offs

- **[Risk] 按需参考可能被小模型漏读**：通过在 `RULES.md` 与 `SKILL.md` 的触发点明确写出 `references/*.md` 路径与触发条件缓解；后续通过 `.ai/docs/engrelay-v2-e2e-verification-runbook.zh-CN.md` 在真实宿主采集遵循率数据。
- **[Risk] 字节预算限制后续规则叠加**：后续每新增常驻规则前需先评估能否下沉至 `relay-ctl.ps1`/`stop-hook.ps1` 或 `references/`，避免再次膨胀。
- **[Risk] `test-v2-workflow.ps1` 旧版 10 文件升级测试复杂度**：通过构造 9 文件与 10 文件合成包（及外部真实 `git archive 9923836` 验证）双保险覆盖。
