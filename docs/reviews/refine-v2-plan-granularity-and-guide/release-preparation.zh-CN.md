# EngRelay 2.2.0 发行准备

[English](release-preparation.md)

日期：2026-12-04。变更：`refine-v2-plan-granularity-and-guide`。

五项实施任务均已完成。[审查摘要](index.zh-CN.md)保留实施第 1 轮 FIX REQUIRED 和第 2 轮 PASS；提案阶段历史单独保留。归档与包验证不新增实施 verdict，也不重置审查计数。

## 归档与源码检查

变更已归档至 `openspec/changes/archive/2026-12-04-refine-v2-plan-granularity-and-guide/`。两个修改需求与增量一致；既有主规范 Purpose 和无关需求均保留。`openspec list` 输出 `No active changes found.`，`openspec validate --all --strict` 输出 `Totals: 3 passed, 0 failed (3 items)`。

公开虚构演练记录已去除本机路径。私有运行态、原始审查报告、日志和本机工具继续忽略；审查索引和发行说明只发布有界摘要。原 MIT 许可证及第三方声明保留。

## 干净候选包验证

源码提交：`cf562564afb92127d23f2295fc76fee1f4bd8a08`。在 `%TEMP%` 新建 GUID 目录并用 `git archive HEAD` 导出。仅在该一次性 staging 包运行 `scripts/update-snapshot.ps1 -Version 2.2.0 -ForRelease`。两个宿主分别使用字节相同的独立副本，日志保存在包外。

| 套件 | Windows PowerShell 5.1.26100.9818 | PowerShell 7.6.10 |
| --- | --- | --- |
| `test-v2-workflow.ps1` | PASS：56 次调用 / 46 项检查，0 失败，exit 0 | PASS：57 次调用 / 46 项检查，0 失败，exit 0 |
| `test-public-package.ps1` | PASS：7 次调用，2 项通过 / 1 项历史用例跳过，exit 0 | PASS：7 次调用，2 项通过 / 1 项历史用例跳过，exit 0 |

PS 5.1 因需要管理员权限而跳过文件符号链接用例；PS 7 执行了该用例。两个宿主均执行目录 junction 检查。未提供可选的冻结 v1.6.1 输入。因包管理器及旧配置载荷未改动，未重复 Full/Lite/profile 历史套件；v2 套件已检查不自动切换配置的兼容性。这些结果不能证明与所有历史包兼容。

快照 SHA256：`f0baa034d8a3bcb5a55527141ec92bcf67fcf774863d6ef0b2626d9491b04710`。清单含 89 个文件、共 1,431,795 字节；完整包连同 `snapshot.json` 共 90 个文件。两个宿主副本在测试后均保持精确文件集、大小、哈希及快照字节不变。经测快照在发行元数据提交中拷回源码。最终 HEAD 的 ZIP 必须逐字节匹配该经测清单与快照，附带 `SHA256SUMS`；上传草稿资产后下载核对哈希，再公开发布。OpenSpec 和 Review 记录通过 `.gitattributes` 保持仅供源码仓使用。

## 脱敏与验证限制

已对暂存的变更文件扫描私有本机路径、文件 URL、凭据特征、私钥头及原始私有证据引用。唯一路径例外为既有的虚构 `your-project` 安装示例；无未解决命中，也未跟踪运行态或本机工具目录。变更 Markdown 的本地文件链接与 `git diff --cached --check` 均通过。这是有界审计，不是穷尽秘密扫描；没有引入新的第三方文本。

包检查不能证明外部 Codex/Cursor/Claude 宿主实际加载、真实额度切换、token 节省、所有 Agent 遵从或业务验收。Mermaid 仅作静态检查，未运行渲染器。既有虚构演练保留其实际工具/模型及独立性限制。没有将包安装到源码仓或真实项目。发布核对后清理临时构建、测试日志和下载目录。
