# EngRelay 2.2.0 release preparation

[简体中文](release-preparation.zh-CN.md)

Date: 2026-12-04. Change: `refine-v2-plan-granularity-and-guide`.

All five implementation tasks are complete. The [review summary](index.md) retains implementation Round 1 FIX REQUIRED and Round 2 PASS; proposal-stage history remains separate. Archiving and package verification add no implementation verdict and reset no review count.

## Archive and source checks

The change is archived under `openspec/changes/archive/2026-12-04-refine-v2-plan-granularity-and-guide/`. Both modified requirements match the delta; the established specification purpose and unrelated requirements are preserved. `openspec list` reports `No active changes found.` and `openspec validate --all --strict` reports `Totals: 3 passed, 0 failed (3 items)`.

The public fictional drill removes a workstation path. Private runtime state, original review reports, logs, and local tooling stay ignored. Review indexes and release notes publish only bounded summaries. The original MIT license and third-party notices remain in place.

## Clean candidate verification

Release preparation targets 2.2.0. The first source commit precedes a fresh `git archive` export; only that disposable staging package regenerates `snapshot.json` with `-Version 2.2.0 -ForRelease`. Final clean-package results and input identity will be recorded here before publication. External Codex/Cursor/Claude host loading, actual quota switching, token savings, and universal agent adherence are not established by package checks. Mermaid was checked statically, without a renderer.
