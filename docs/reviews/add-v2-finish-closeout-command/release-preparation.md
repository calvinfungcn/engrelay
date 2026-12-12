# EngRelay 2.3.0 release preparation

[简体中文](release-preparation.zh-CN.md)

Date: 2026-12-12. Change: `add-v2-finish-closeout-command`.

All seven implementation tasks are complete. Implementation Round 1 FIX REQUIRED and Round 2 PASS remain intact; proposal-stage history is separate. The [supplemental release audit](2026-12-12-release-review.md) passed without must-fix findings. Archiving and release checks reset no review count.

## Archive and publication scope

The change is archived under `openspec/changes/archive/2026-12-12-add-v2-finish-closeout-command/`. The main specification receives one added and five modified requirements, preserving the established title, purpose and unrelated scenarios. All six requirement bodies match the delta and all 39 scenario headings are present. `openspec validate add-v2-finish-closeout-command --strict` passed before archive. After archive, `openspec list` reports `No active changes found.`; both `openspec validate --specs --strict` and `openspec validate --all --strict` report `Totals: 3 passed, 0 failed (3 items)`.

Submit the reviewed product, focused test changes, bilingual guidance, version metadata, main specification and public archive/review summaries. Private runtime reports, fixture logs, generated host Skills and tool caches remain ignored. The unrelated local `skillsScope: project` setting is retained locally and excluded from the release commit. The original MIT license and third-party notices are preserved; this change imports no third-party prompt text.

## Clean-package checks

Source commit: `6f6c375ba1dc87edb316cd8920842476f55eb57b`. It was exported with `git archive` into a GUID-named temporary directory. Only its staging copy ran `update-snapshot.ps1 -Version 2.3.0 -ForRelease`. Separate byte-identical packages were checked with logs outside them.

| Suite | Windows PowerShell 5.1.26100.10248 | PowerShell 7.7.1 |
| --- | --- | --- |
| test-v2-workflow.ps1 | PASS: 62 calls / 48 checks / 0 failures | PASS: 64 calls / 48 checks / 0 failures |
| test-workflow-profiles.ps1 | PASS: 83 calls / 32 checks / 0 failures, exit 0 | PASS: 83 calls / 32 checks / 0 failures, exit 0 |
| test-public-package.ps1 | PASS: 7 calls, 2 passing cases / 1 historical skip, exit 0 | PASS: 7 calls, 2 passing cases / 1 historical skip, exit 0 |

PS 5.1 skipped the two optional file-symlink cases for insufficient privilege; PS 7 ran both. Both hosts ran junction checks. The frozen v1.6.1 input was not supplied. Older implementation results on PS 7.6.10 remain historical evidence, not the current release run.

The initial private aggregator misread a stale LASTEXITCODE from an intended negative child case after each v2 suite had emitted PASS with zero-failure logs. Its aggregation check was corrected; matching completed v2 results were reused and only the remaining suites were launched in child processes. This did not change the package or repeat the v2 suites.

Snapshot SHA256: `d3678dd2627f4438eb0a8ba11b5435ad1bf5d2bdf82c6654c27411ddd12b255c`. It inventories 89 files totaling 1,456,889 bytes; the package contains 90 files including snapshot.json. Both host copies retained the exact file set, lengths, file hashes and snapshot bytes after testing. The tested snapshot is copied back in the release metadata commit. The final-HEAD ZIP must match this inventory and snapshot; its SHA256 accompanies the ZIP, and uploaded draft assets are downloaded and hash-checked before publication.

The changed-file privacy scan found no unresolved workstation-path or credential-pattern matches; local Markdown file links and `git diff --cached --check` passed. Only reviewed source, archive records and redacted summaries are committed. This is a bounded audit, not an exhaustive secret scan. OpenSpec and review records remain source-only through `.gitattributes`.

## Limits

The existing fictional drills are recorded evidence; their deleted agent sessions are not replayed for release bookkeeping. External Codex/Cursor/Claude host loading, actual quota switching, universal agent adherence, token savings and business acceptance remain unverified. Mermaid rendering is not exercised. No installation into this source checkout or a real project is authorized by these checks.
