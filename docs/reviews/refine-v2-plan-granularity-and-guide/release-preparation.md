# EngRelay 2.2.0 release preparation

[简体中文](release-preparation.zh-CN.md)

Date: 2026-12-04. Change: `refine-v2-plan-granularity-and-guide`.

All five implementation tasks are complete. The [review summary](index.md) retains implementation Round 1 FIX REQUIRED and Round 2 PASS; proposal-stage history remains separate. Archiving and package verification add no implementation verdict and reset no review count.

## Archive and source checks

The change is archived under `openspec/changes/archive/2026-12-04-refine-v2-plan-granularity-and-guide/`. Both modified requirements match the delta; the established specification purpose and unrelated requirements are preserved. `openspec list` reports `No active changes found.` and `openspec validate --all --strict` reports `Totals: 3 passed, 0 failed (3 items)`.

The public fictional drill removes a workstation path. Private runtime state, original review reports, logs, and local tooling stay ignored. Review indexes and release notes publish only bounded summaries. The original MIT license and third-party notices remain in place.

## Clean candidate verification

Source commit: `cf562564afb92127d23f2295fc76fee1f4bd8a08`. A fresh GUID directory under `%TEMP%` received `git archive HEAD`. Only that disposable staging package ran `scripts/update-snapshot.ps1 -Version 2.2.0 -ForRelease`. Separate byte-identical copies were used for each host, with logs outside the packages.

| Suite | Windows PowerShell 5.1.26100.9818 | PowerShell 7.6.10 |
| --- | --- | --- |
| `test-v2-workflow.ps1` | PASS: 56 calls / 46 checks, 0 failures, exit 0 | PASS: 57 calls / 46 checks, 0 failures, exit 0 |
| `test-public-package.ps1` | PASS: 7 calls, 2 passing cases / 1 historical skip, exit 0 | PASS: 7 calls, 2 passing cases / 1 historical skip, exit 0 |

PS 5.1 skipped the file-symlink case because administrator privilege is required; PS 7 ran it. Both hosts ran directory-junction checks. The optional frozen v1.6.1 input was not supplied. Full/Lite/profile historical suites were not repeated: the manager and legacy profile payloads are unchanged, and the v2 suite checks non-switching compatibility. These results do not establish compatibility with every historical package.

Snapshot SHA256: `f0baa034d8a3bcb5a55527141ec92bcf67fcf774863d6ef0b2626d9491b04710`. It inventories 89 files totaling 1,431,795 bytes; the complete package has 90 files including `snapshot.json`. Both host copies retained the exact file set, sizes, hashes, and snapshot bytes after testing. The tested snapshot is copied back in the release metadata commit. The final-HEAD ZIP must reproduce this tested inventory and snapshot byte-for-byte; `SHA256SUMS` accompanies it, and uploaded draft assets are downloaded and hash-checked before publication. OpenSpec and review records remain source-only via `.gitattributes`.

## Privacy and verification limits

The staged changed-file scan checked private workstation paths, file URLs, credential-like tokens, private-key headers, and references to raw private evidence. The only path exception was an existing fictional `your-project` installation example. No unresolved matches or tracked runtime/tool directories remained. Changed Markdown local file links and `git diff --cached --check` passed. This is a bounded audit, not an exhaustive secret scan. No new third-party text was imported.

External Codex/Cursor/Claude host loading, actual quota switching, token savings, universal agent adherence, and business acceptance are not established by package checks. Mermaid was checked statically, without a renderer. The existing fictional drills retain their recorded tool/model and independence limits. No package was installed into the source checkout or a real project. Temporary build, test-log, and download directories are removed after publication checks.
