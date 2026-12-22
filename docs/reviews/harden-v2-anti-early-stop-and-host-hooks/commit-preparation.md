# Source commit preparation / 源码提交准备

Date / 日期：2026-12-22。

## Scope and verdict / 范围与结论

Change / 提案：`harden-v2-anti-early-stop-and-host-hooks`。Source baseline / 源码基线：`54653d779f9a5416804c85448981194ad57a621e`。

The independent complete review passed with no new must-fix findings (4/5). Implementation review rounds 1–6, C1–C9 findings, bounded owner authorizations and the original final PASS remain preserved. This source-only closeout does not create a new product acceptance checklist.

完整独立审查 PASS，无新增必须修复项（4/5）。实施审查 Round 1–6、C1–C9 缺陷、负责人定界授权及原最终 PASS 均完整保留。此次源码收尾不新增产品验收清单。

## Spec sync and archive / 规范同步及归档

Both main specs were synced before archiving: 2 modified and 3 added requirements. Delta requirement blocks match the main specs verbatim after line-ending normalization. Existing titles and Purpose sections, all unrelated requirements and all 88 + 75 original scenario headings were preserved. All 3 main specs passed strict OpenSpec validation. The change has 9/9 completed tasks and is archived at `openspec/changes/archive/2026-12-22-harden-v2-anti-early-stop-and-host-hooks/`.

先同步两份主规范（修改 2 项、新增 3 项要求），再归档提案。规范要求块经换行归一后与 delta 逐字相等；保留既有标题、Purpose、所有未涉及要求及原有 88 + 75 个场景标题。3 份主规范严格验证全部通过。提案 9/9 任务完成，归档路径如上。

## Version and delivery boundary / 版本及交付边界

This task authorizes a source commit and push, with no GitHub Release requested. Both changelogs record the changes under Unreleased. The latest published version, download links, development baseline, OpenSpec baseline, version test expectations and tracked `snapshot.json` remain 2.5.0. The additive feature suggests 2.6.0 for a future release; no 2.6.0 release date, download link or tag is claimed here.

本次授权源码提交与推送，未要求发布 GitHub Release。双语 CHANGELOG 均记入未发布小节。最新已发布版本、下载链接、开发基线、OpenSpec 基线、版本测试期望及受跟踪 `snapshot.json` 保持 2.5.0。兼容性新增功能建议下一正式发行采用 2.6.0；此处不声称已有 2.6.0 日期、下载链接或标签。

The tracked release snapshot SHA256 remains `2b9f63d580ecd5efe1857d31be886608aef7374ad1905e773621ef6fc7e490c6`. The development checkout is not an installation source. Test snapshots are generated only inside disposable package copies; a future release must export the reviewed commit, refresh the snapshot in clean staging and verify exact bytes before publication.

受跟踪发行快照 SHA256 仍为上述值。开发工作树不是安装源；测试快照仅在一次性完整包中生成。未来发行须从经审查提交导出，在干净暂存目录更新快照并核对完整字节后再发布。

## Privacy and evidence / 脱敏与证据

Review histories were copied without raw logs, private runtime state or tool caches. Their historical content was compared with the original records after line-ending normalization; new review findings are appended separately. Targeted token/private-key/private-path checks found no secret-pattern matches. The only path-pattern hits in the changed public files were the unchanged generic README example `E:/Projects/your-project`. This is a targeted check, not an exhaustive secret audit. `.gitattributes` excludes OpenSpec and Review records from installation exports.

Review 归档不含原始日志、私有运行态或工具缓存。历史内容经换行归一后与原记录逐字核对，新增审查单独追加。针对性令牌、私钥及私有路径检查未发现秘密模式命中；改动公开文件中仅 README 既有通用示例路径命中路径模式。这是定向检查，不是穷尽秘密审计。安装导出按 `.gitattributes` 排除 OpenSpec 与 Review 记录。

Real Codex CLI, Agy and Grok CLI trust/loading and non-Windows execution remain unverified. Synthetic inputs and lifecycle fixtures do not establish actual host loading or universal model adherence. Test records below distinguish fresh execution from reused matching-input evidence.

真实 Codex CLI、Agy、Grok CLI 信任/加载及非 Windows 执行仍未验证。合成输入与生命周期夹具不证明实际宿主加载或所有模型普遍遵循。后续验证记录区分新执行结果与复用的匹配输入证据。

## Bounded archive recheck / 有界归档复核

The independent reviewer returned PASS for the archive and metadata: 5 synced requirement blocks, untouched unrelated content, full review history, correct archive date and 9/9 task completion, valid bilingual index links, unchanged release snapshot and export exclusions. No product review was reopened. The staged scope contains 26 source/document files and no private runtime, cache, raw-log, backup or release-archive paths. Remote main was checked before commit and still matched the source baseline.

独立 reviewer 对归档与元数据复核 PASS：5 个同步要求块、未涉及内容、完整审查历史、归档日期及 9/9 任务、双语索引链接、既有发行快照与导出排除均正确。未重开产品审查。暂存范围为 26 个源码/文档文件，无私有运行态、缓存、原始日志、备份或发行压缩包。提交前远程 main 仍与源码基线一致。

## Reviewed implementation inputs / 经审查实施输入

SHA256 values below identify unchanged implementation inputs across the historical final PASS, the complete review and the current independent tests. Bookkeeping, synced main specs and bilingual Unreleased entries do not change these implementation bytes.

下列 SHA256 标识历史最终 PASS、本次完整审查与独立测试所对应的相同实施输入。归档、主规范同步及双语未发布条目不改变这些实施字节。

| File / 文件 | SHA256 |
| --- | --- |
| scripts/manage.ps1 | f95695ca57427e41f700d7746f8a2606fde359cb41a3a69bcf78309456276aec |
| scripts/test-v2-workflow.ps1 | 95d6a189c26edef7cffba21d42eeaf0bb811862a72c1d3f1910ce599d20707aa |
| scripts/update-snapshot.ps1 | 1704801bffc430d19201b7ed47d3b80a47c92a0917bd1b22d00895b6d85c6e38 |
| payload/docs/ai-collaboration/v2/scripts/stop-hook.ps1 | c9e3a01c5cf06f028756a85a78093354aec4f10276091eba3b3e18007be581b5 |
| payload/docs/ai-collaboration/v2/scripts/doctor.ps1 | b9eb1328f10577bfafc0929ff3d429351959235f20e8f3b102dcd9acbe02b241 |
| payload/docs/ai-collaboration/v2/RULES.md | 56d38220880cd1049b4b70a2788dfc2388cbad3ce5e262b7eaf525887fd07b78 |
| payload/docs/ai-collaboration/v2/skills/engrelay/SKILL.md | 750303ff672b2fb632639d854dfb6a66b8f36d453131e65ef79c09ed6ed736e2 |

## Fresh independent verification / 本次独立验证

The independent verifier ran `scripts/test-v2-workflow.ps1 -PackageRoot <disposable-package>` through native `-NoProfile -ExecutionPolicy Bypass -File` child processes. Execution-policy and module-path adjustments were process-local. The package contains the reviewed working-tree source, excludes development/runtime trees under the export rules, and has a temporary snapshot generated only inside that copy.

独立 verifier 在一次性完整包中通过原生子进程执行上述 v2 脚本（`-NoProfile -ExecutionPolicy Bypass -File`）。执行策略与模块路径调整仅限测试进程。测试包包含经审查的工作树源码，按导出规则排除开发及运行态目录，临时快照仅在副本内生成。

- Windows PowerShell 5.1.26100.10248: PASS, 252 v2 calls and 469 outcome checks. V2-20 and V2-23 file-symlink cases skipped because administrator privilege was unavailable.
- PowerShell 7.7.1: PASS, 254 v2 calls and 469 outcome checks, native process exit 0. No skipped cases; both file-symlink cases ran.

- Windows PowerShell 5.1.26100.10248：PASS，252 次调用、469 项检查；V2-20、V2-23 文件符号链接用例因缺管理员权限跳过。
- PowerShell 7.7.1：PASS，254 次调用、469 项检查，原生进程退出码 0；无跳过，两项文件符号链接均执行。

After the two Unreleased changelog updates were copied into the disposable package, its temporary snapshot was regenerated: 90 inventory files, 1,684,259 bytes; snapshot SHA256 `7b0ff30a5cbf2ffb8bc3c6c8e80fd4ff543f0f7801e30d72f97cb69ea84bd52c`. All 90 file sizes and hashes matched, and 14 checked source/package inputs matched. The implementation scripts remained unchanged, so the changelog-only refresh did not require repeating the suites. The temporary snapshot version is 2.5.0 for the fixture expectations; this test package is not a published release and its snapshot is not copied back to the source.

双语未发布条目复制到一次性包后重新生成临时快照：90 个清单文件、1,684,259 字节，快照 SHA256 如上。90/90 文件大小与哈希匹配，14 个所核对源码/包输入匹配。实施脚本未变，仅 CHANGELOG 字节更新不重复运行套件。临时快照使用 2.5.0 满足夹具版本期望；该测试包并非已发布发行包，快照不回写源码。

Final strict OpenSpec validation passed all 3 main specs; diff whitespace checks and the 132/150 core-line budget passed. Raw fixture logs remain in ignored local storage outside the package and are not committed. Real host and non-Windows limitations above remain open optional follow-up.

最终严格 OpenSpec 验证 3 份主规范全部通过，差异格式检查及核心 132/150 行预算通过。原始夹具日志保存在包外的本地忽略目录，不提交。真实宿主与非 Windows 限制仍作为可选后续保留。
