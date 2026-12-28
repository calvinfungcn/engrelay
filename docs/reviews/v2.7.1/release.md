# EngRelay 2.7.1 release verification / 发行验证

Date / 日期：2026-12-28。

## Scope / 变更范围

Patch release refining EngRelay v2 protocol routing, continuous execution, and review-session authorization persistence on top of `v2.7.0`:
- Last-WP `finish` vs `do` routing: recommends `do <change-id> <WP-XX>` whenever `>= 2` unfinished WPs remain (including serial chains) or when the single remaining ready WP is unstarted (`[ ] todo`) and sized `M`/`L` or carries an `M`/`H`/explicit review gate (`Alternate: finish <change-id>` for a single remaining WP); recommends `finish <change-id>` as primary only when that single remaining ready WP is already `[~] in_progress` or a small empty-gate `S` (`XS`/`S`) closeout.
- Continuous local-first execution in `do`/`finish` (including same-session follow-up turns): finish all local code, builds, and isolated tests before live-server or manual-restart runtime smoke checks, never use `DONE_WITH_CONCERNS` for partial unfinished local work, and emit the 5-line `Next Step` card on follow-up turns.
- Persisted `product` `(a)` owner dispositions in review sessions: persist unconsumed `## Recovery / Owner disposition` to `.ai/relay/<change-id>/` and existing `board.md` `Progress Ledger` without editing product code or creating a new `board.md`, warn explicitly if a read-only sandbox blocks writes, and keep `design` (`triage`), `harness` (`Wait`), and ordinary confirmations isolated.
- Synchronized `openspec/specs/engrelay-v2-relay/spec.md`, bilingual `README` / v2 docs / `templates/wp.md`, and deterministic routing & `(a)` isolation assertions in `scripts/test-v2-workflow.ps1`.

基于 `v2.7.0` 的补丁发行版，聚焦 EngRelay v2 协议分流、连续执行与审查会话授权持久化修复：
- 末包 `finish`/`do` 分流：剩余 `>= 2` 个未完成 WP（含串行链），或唯一剩余就绪 WP 仍为 `[ ] todo` 且体量为 `M`/`L` 或含 `M`/`H`/显式审查门禁时主荐 `do`（单末包 `Alternate: finish`）；仅当唯一剩余就绪 WP 已处于 `[~] in_progress` 或属小体量空门禁 `S`（`XS`/`S`）收口时主荐 `finish`。
- `do`/`finish`（含同会话续轮）本地优先：先完成全部本机代码、构建与隔离测试再跑活服务或人工重启冒烟，严禁以 `DONE_WITH_CONCERNS` 汇报半成品进度，续轮末尾仍输出 5 行 `Next Step` 卡。
- 审查会话 `product` `(a)` 持久化：不改产品代码且不强建 `board.md`，将未消费的 `## Recovery / Owner disposition` 落盘至 `.ai/relay/<change-id>/` 及已有 `board.md` `Progress Ledger`（只读沙箱写不进去时显式警告），严格隔离 `design`（`triage`）、`harness`（`Wait`）与普通确认。
- 同步更新 `openspec/specs/engrelay-v2-relay/spec.md`、双语 `README` / v2 文档 / `templates/wp.md`，并在 `scripts/test-v2-workflow.ps1` 补齐确定性路由与 `(a)` 隔离断言。

## Package and provenance / 包与来源

Source commit (fixes + 2.7.1 metadata): `511fbe40915b25791b1d144ca0080f2dd74f6070`. A clean `git archive` export was used; its own `scripts/update-snapshot.ps1 -Version 2.7.1 -ForRelease` generated the staging snapshot. Only that verified `snapshot.json` was copied back in commit `fa52da7b5058297bd9398a83e49028f7eaf75468`. A fresh `git archive` of `fa52da7` matches all 97 tested package files (96 inventory files + `snapshot.json`) by exact file set, byte size, and SHA256. This release record under `docs/reviews/` is excluded from installation exports via `.gitattributes`.

源码提交（修复与 2.7.1 元数据）为 `511fbe4`。使用干净 `git archive` 导出，并仅在暂存包内运行包自身快照脚本生成 2.7.1 快照；验证后回填 `snapshot.json`，提交为 `fa52da7`。该提交重新导出的全部 97 个文件（96 项清单文件 + `snapshot.json`）与暂存包的文件集合、字节数及 SHA256 完全一致。本 `docs/reviews/` 发布记录按 `.gitattributes` 规则不进入安装包导出。

- Version: 2.7.1; inventory: 96 files, 1,750,195 bytes, plus `snapshot.json`.
- Snapshot SHA256: `cab013aef432df02abf7433c4215850595f79b6870a22ee4b07b7b6947bba986`.
- `engrelay-2.7.1.zip`: 552,748 bytes, 97 entries (explicit `ZipArchive` forward-slash entry names, 0 backslash entries, 97 unique literal paths).
- ZIP SHA256: `35609220a6437550cc2080ee89601e0fe68ed134c7d823ed656a99d570a1ed69`.
- `SHA256SUMS`: 85 bytes, containing the ZIP digest and filename.

## Final candidate checks / 最终候选检查

- Core protocol budget on final `2.7.1` package: `RULES.md` = 10,421 bytes (max line 92 chars), `SKILL.md` = 3,401 bytes (max line 87 chars), total = 13,822 bytes (`<= 14,336` bytes ceiling; `<= 300` chars/line).
- Encoding checks: `payload/docs/ai-collaboration/v2/scripts/stop-hook.ps1` and `scripts/test-v2-workflow.ps1` retain UTF-8 BOM (`EF BB BF`).
- `test-public-package.ps1` on final `fa52da7` clean archive (Windows PowerShell 5.1.26100.10248): exit 0; `new-install-status-doctor-uninstall` PASS, `owned-file-drift-zero-write-refusal` PASS, `frozen-161-codex-upgrade-status-doctor-uninstall` SKIP (`PreviousPackageRoot` not supplied); `snapshotSha256` verified against `cab013ae...`.
- Note on sandboxed junction tests: `test-v2-workflow.ps1` and `test-workflow-profiles.ps1` include Windows Junction security tests (`New-Item -ItemType Junction`) that require an unsandboxed local Windows shell; run both suites locally before publishing the tag/release.

最终 `2.7.1` 包核心协议字节数：`RULES.md` 10,421 字节（最长行 92 字符）、`SKILL.md` 3,401 字节（最长行 87 字符）、合计 13,822 字节（低于 `14,336` 字节上限、单行低于 `300` 字符）；`stop-hook.ps1` 与 `test-v2-workflow.ps1` 保持 UTF-8 BOM（`EF BB BF`）。最终 `fa52da7` 干净导出在 Windows PowerShell 5.1 下通过 `test-public-package.ps1`（exit 0，安装/状态/版本/诊断/卸载与篡改零写入拒绝全部通过）。因受限沙箱环境禁止创建 Windows Junction，`test-v2-workflow.ps1` 与 `test-workflow-profiles.ps1` 需在本机非沙箱终端复跑确认后再对外推送。

## Privacy and limits / 脱敏与限制

Tracked diffs since `v2.7.0` (`a30926e`) were scanned for local workspace paths, user profile paths, and internal repository identifiers with 0 matches. Local `.ai/release/` staging outputs remain untracked and excluded from the repository and installation ZIP.

自 `v2.7.0`（`a30926e`）以来的全部受跟踪变更已执行定向脱敏扫描（本机路径、用户目录与私有项目标识），均零命中。本地 `.ai/release/` 暂存产物未受跟踪且不进入仓库与安装压缩包。
