## MODIFIED Requirements

### Requirement: Profile-specific deployment from one complete package

发行 SHALL 使用统一版本与完整 snapshot；安装校验完整来源后仅部署所选配置集合。`v2` SHALL 部署 `docs/engrelay/`（含 `scripts/stop-hook.ps1`）、`docs/engrelay.config.md` 与精简入口，支持 `SkillTarget=none` 及单一宿主发现目标，并支持显式可选 `-StopHookTarget`（默认 `none`，可组合 `codex`、`agy`、`grok` 或 `all`），SHALL NOT 安装 `full` 或 `lite` 专属文件。`full` 与 `lite` SHALL 拒绝非 `none` 的 `-StopHookTarget`。

#### Scenario: A complete package installs v2

- **WHEN** 完整可信包以 `v2` 配置（显式或默认）安装到空白夹具
- **THEN** 目标包含 `docs/engrelay/` 规定集合（含 `RULES.md`、`skills/engrelay/SKILL.md`、模板、`doctor.ps1`、`scripts/stop-hook.ps1`）、`docs/engrelay.config.md` 与精简受管入口，默认不创建任何宿主 `hooks.json`，不混入 `full` 手册、七个 Skill 或 `lite` 文件

#### Scenario: v2 deploys unified Skill to selected host target

- **WHEN** 操作者使用 `WorkflowProfile=v2` 与非 `none` 的有效 `SkillTarget` 安装
- **THEN** 除 `docs/engrelay/` 规范文件外，仅将统一的 `engrelay/SKILL.md` 复制到对应宿主发现目录，并在清单记录归属

#### Scenario: v2 deploys selected stop-hook targets without altering defaults

- **WHEN** 操作者以 `WorkflowProfile=v2` 并显式传入 `-StopHookTarget codex,agy` 或 `-StopHookTarget all` 安装
- **THEN** 仅部署所选宿主的 `Stop` Hook 配置并在清单中记录 `stopHookTargets` 与归属；未传 `-StopHookTarget` 时保持默认零 Hook 部署

#### Scenario: Full and Lite reject stop-hook targets

- **WHEN** 操作者以 `WorkflowProfile=full` 或 `WorkflowProfile=lite` 并指定非 `none` 的 `-StopHookTarget`
- **THEN** 管理器在任何目标写入前拒绝请求，并保持项目文件与安装状态不变

#### Scenario: Full install excludes v2 and Lite subtrees

- **WHEN** 操作者显式使用 `WorkflowProfile=full` 安装
- **THEN** 目标仅部署 `full` 集合，排除 `docs/ai-collaboration/v2/` 与 `docs/ai-collaboration/lite/`

#### Scenario: A complete package installs Lite

- **WHEN** 完整可信包以 lite 配置安装到空白夹具
- **THEN** 目标包含 docs/engrelay-lite/ 的规定集合及受管入口，不混入 Full 契约、七个 Skill 或 v2 文件

#### Scenario: Package file outside the selected profile is missing

- **WHEN** 来源包缺少 snapshot 列明的 `full` 或 `lite` 文件，而操作者只请求 `v2`（或任一配置）
- **THEN** 仍拒绝来源不完整，不能把配置投影当作跳过完整性检查的授权

#### Scenario: Unsupported Lite discovery target

- **WHEN** Lite 安装请求非 none 的 SkillTarget
- **THEN** 写入前说明当前 Lite 使用显式规范读取，项目文件和安装状态不变

## ADDED Requirements

### Requirement: Safe managed installation and ownership of host stop hooks

官方管理器 SHALL 为 v2 的 `-StopHookTarget` 提供结构化归属保护：Codex CLI 合并至 `.codex/hooks.json`，Agy 以具名键 `engrelay-stop` 合并至 `.agents/hooks.json`，Grok CLI 部署独立文件 `.grok/hooks/engrelay-stop.json`。安装 MUST 保留用户既有 Hook；遇损坏 JSON、冲突条目或漂移文件 MUST 在写入前 fail-closed。`Upgrade` 与 `SetMode` MUST 保留 Hook 目标及用户条目；`Uninstall` MUST 仅移除受管条目并按剩余内容决定删留文件。变更目标须经卸载或显式受保护流程。

#### Scenario: Install merges into existing Codex and Agy hooks.json without clobbering user hooks

- **WHEN** 目标项目已存在含用户自定义 Hook 的 `.codex/hooks.json` 和 `.agents/hooks.json`，操作者运行 `Install -StopHookTarget codex,agy`
- **THEN** 管理器在保留所有用户既有顶层键与 Hook 条目的前提下追加受管 `Stop` 条目，记录原始备份与归属信息，并在清单中标注 `preexisting=true`

#### Scenario: Grok standalone hook file refuses conflicting preexisting content

- **WHEN** 目标项目已存在内容不同的 `.grok/hooks/engrelay-stop.json` 且未受官方清单管理，操作者运行 `Install -StopHookTarget grok`
- **THEN** 管理器在任何目标写入前拒绝并说明冲突，保留原文件不变

#### Scenario: Corrupted JSON or conflicting managed key fails closed with zero writes

- **WHEN** 目标 `.codex/hooks.json` 或 `.agents/hooks.json` 含损坏 JSON、类型不符，或已存在非受管的同名 `engrelay-stop` 键
- **THEN** 管理器在目标写入前拒绝操作，不覆盖原文件且不修改安装清单

#### Scenario: Upgrade and SetMode preserve managed hooks and user additions

- **WHEN** 已安装含 `Stop` Hook 的 v2 项目中用户后续新增了其他自定义 Hook，随后执行 `SetMode` 或 `Upgrade`
- **THEN** 保留原 `stopHookTargets` 与全部用户自定义 Hook，仅按需要更新受管条目与 `docs/engrelay/scripts/stop-hook.ps1`

#### Scenario: Uninstall removes only managed hook entries and preserves remaining user content

- **WHEN** 对含合并 Hook 的项目执行 `Uninstall`
- **THEN** `.grok/hooks/engrelay-stop.json`（若非预存在）被删除；`.codex/hooks.json` 与 `.agents/hooks.json` 仅移除受管条目，若仍含用户其他配置则保留文件，若完全为空且原本不存在则删除文件及安装新建的空父目录

#### Scenario: Changing StopHookTarget on an active install is rejected

- **WHEN** 已安装 v2 项目运行 `Install` 并传入与当前清单不同的 `-StopHookTarget`
- **THEN** 管理器在写入前拒绝并提示先执行受保护 `Uninstall` 后再重装目标组合，不静默增删 Hook
