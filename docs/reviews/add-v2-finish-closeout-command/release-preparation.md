# EngRelay 2.3.0 release preparation

[简体中文](release-preparation.zh-CN.md)

Date: 2026-12-12. Change: `add-v2-finish-closeout-command`.

All seven implementation tasks are complete. Implementation Round 1 FIX REQUIRED and Round 2 PASS remain intact; proposal-stage history is separate. The [supplemental release audit](2026-12-12-release-review.md) passed without must-fix findings. Archiving and release checks reset no review count.

## Archive and publication scope

The change is archived under `openspec/changes/archive/2026-12-12-add-v2-finish-closeout-command/`. The main specification receives one added and five modified requirements, preserving the established title, purpose and unrelated scenarios. Final archive validation and clean-package results will be recorded in the release metadata commit after executing those checks.

Submit the reviewed product, focused test changes, bilingual guidance, version metadata, main specification and public archive/review summaries. Private runtime reports, fixture logs, generated host Skills and tool caches remain ignored. The unrelated local `skillsScope: project` setting is retained locally and excluded from the release commit. The original MIT license and third-party notices are preserved; this change imports no third-party prompt text.

## Clean-package checks

The source commit is exported with `git archive` into a GUID-named temporary directory. Its staging copy of `update-snapshot.ps1 -Version 2.3.0 -ForRelease` generates the candidate inventory. Separate identical package copies are reserved for PowerShell 5.1 and PowerShell 7; logs remain outside the installation packages. Planned focused suites are v2 workflow, workflow profiles and public package. Results are pending execution, not claimed as passed here.

## Limits

The existing fictional drills are recorded evidence; their deleted agent sessions are not replayed for release bookkeeping. External Codex/Cursor/Claude host loading, actual quota switching, universal agent adherence, token savings and business acceptance remain unverified. Mermaid rendering is not exercised. No installation into this source checkout or a real project is authorized by these checks.
