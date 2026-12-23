## MODIFIED Requirements

### Requirement: Profile-specific deployment from one complete package

发行 SHALL 使用统一版本与完整 snapshot；安装校验完整来源后仅部署所选配置集合。`v2` SHALL 部署 `docs/engrelay/` 15 文件集合（含 `references/*.md`、`scripts/common.ps1`、`scripts/relay-ctl.ps1` 与 `scripts/stop-hook.ps1`）、`docs/engrelay.config.md` 与精简入口，支持 `SkillTarget` 与可选 `-StopHookTarget`（默认 `none`），SHALL NOT 安装 `full`/`lite` 文件。管理器 SHALL 兼容升级旧版 10 文件（`v2.5.0–v2.6.0`，含/不含 Hook）与 9 文件（无 `stop-hook.ps1`）布局并拒绝篡改指纹；`full`/`lite` SHALL 拒绝非 `none` Hook。

#### Scenario: A complete package installs v2

- **WHEN** 完整可信包以 `v2` 配置（显式或默认）安装到空白夹具
- **THEN** 目标包含 `docs/engrelay/` 规定 15 文件集合（含 `RULES.md`、`skills/engrelay/SKILL.md`、`references/*.md`、模板、`scripts/common.ps1`、`scripts/doctor.ps1`、`scripts/stop-hook.ps1`、`scripts/relay-ctl.ps1`）、`docs/engrelay.config.md` 与精简受管入口，默认不创建任何宿主 `hooks.json`，不混入 `full` 手册、七个 Skill 或 `lite` 文件

#### Scenario: Prior v2.5.0 and v2.6.0 10-file installs upgrade cleanly with or without stop hooks

- **WHEN** 已有受官方管理的 `v2.5.0–v2.6.0` 项目（10 文件布局，分别为未启用 Hook 或已启用 `-StopHookTarget codex,agy` 且包含用户自定义 Hook、项目配置与 `.ai/relay/` 运行态）使用新包执行 `CheckVersion`、`Status` 与 `Upgrade`
- **THEN** `CheckVersion` 报告 `upgrade=available`，`Status` 与 `Upgrade` 正常通过，升级补齐 `scripts/common.ps1`、`scripts/relay-ctl.ps1` 与 `references/*.md`，完整保留 `docs/engrelay.config.md`、`.ai/relay/`、`stopHookTargets` 与用户自定义 Hook，且升级后 `doctor.ps1` 退出码为 `0`

#### Scenario: Prior v2.0 to v2.4.1 9-file installs without stop-hook.ps1 upgrade cleanly

- **WHEN** 已有受官方管理的旧版 9 文件 `v2` 项目（无 `stop-hook.ps1` 与 `stopHookTargets`）使用新包执行 `CheckVersion` 与 `Upgrade`
- **THEN** `CheckVersion` 报告 `upgrade=available`，`Upgrade` 补齐 `stop-hook.ps1`、`common.ps1`、`relay-ctl.ps1` 与 `references/*.md`，且升级后 `doctor.ps1` 退出码为 `0`；被篡改的旧布局指纹仍被严格拒绝且零写入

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

- **WHEN** 来源包缺少 snapshot 列明的 `full`、`lite` 或 `v2` 文件，而操作者只请求任一配置
- **THEN** 仍拒绝来源不完整，不能把配置投影当作跳过完整性检查的授权

#### Scenario: Unsupported Lite discovery target

- **WHEN** Lite 安装请求非 none 的 SkillTarget
- **THEN** 写入前说明当前 Lite 使用显式规范读取，项目文件和安装状态不变
