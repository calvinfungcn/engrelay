# v2 workflow test evidence — `harden-v2-finish-continuous-execution`

- Date: 2026-12-13
- Script: `scripts/test-v2-workflow.ps1` (unchanged by this change)
- Package source: disposable release staging directory built from the **final** working-tree
  bytes of tracked files minus `export-ignore` paths (`openspec/`, `docs/reviews/`,
  `examples/handoff-demo/`), 89 files + regenerated `snapshot.json` (`-Version 2.3.0
  -ForRelease`). Root workspace `snapshot.json` was **not** modified. The development checkout
  was never used as an installation target.
- Byte sets exercised:
  - pre-`fix change` round: `RULES.md` `40332C83…`, `SKILL.md` `7F5116BF…`
  - post-`fix change` round (authoritative): `RULES.md`
    `C687E334759CA93EF05E8D492B726280E9F8EED5087231E32E9230C7FDCF0D4B`, `SKILL.md`
    `77C572293F31870C11420198FD45CE9EFC461FE72DD15BA9A4F89DA42A11C825`

## Results

| Host | Command | Result |
| --- | --- | --- |
| Windows PowerShell `5.1.26100.10248` | `test-v2-workflow.ps1 -PackageRoot <final staging>` | `PASS: 62 v2 calls; 48 outcome checks.` (0 failures) |
| PowerShell 7 | patched copy, symlink cases forced to skip, pre-final staging (historical) | `PASS: 62 v2 calls; 48 outcome checks.` (exit 0) |
| Windows PowerShell `5.1.26100.10248` | post-`fix change` staging | `PASS: 62 v2 calls; 48 outcome checks.` (0 failures), exit `0` |
| PowerShell `7.7.1` | patched copy, symlink cases forced to skip, post-`fix change` staging | `PASS: 62 v2 calls; 48 outcome checks.` (0 failures), exit `0` |

Budget and projection assertions reported by the suite:

- `v2 RULES+SKILL line budget <= 150 (actual 132)` — `RULES.md` 67 + `SKILL.md` 65
- `v2 agent-rules line budget <= 18 (actual 10)`
- `Doctor reports core line budget`
- v2 install projection: exactly 10 files
  (`LICENSE`, `README.md`, `README.zh-CN.md`, `RULES.md`, `agent-rules.md`,
  `scripts/doctor.ps1`, `skills/engrelay/SKILL.md`, `templates/board.md`,
  `templates/project-config.md`, `templates/wp.md`) — unchanged from the pre-change baseline.

## Skipped / failing cases and why they are not caused by this change

1. **File-symlink cases (`V2-20`, `V2-23`) on Windows PowerShell 5.1** — skipped by the
   script itself: `SKIP V2-20 file symlink case: Administrator privilege required for this
   operation.` This is the pre-existing behavior recorded in earlier releases.
2. **Full suite under PowerShell 7** — the unmodified script aborts inside its own `Tree`
   helper (`Get-FileHash` on a temp fixture symlink):
   `Could not find a part of the path '…\change-review-pointer\.ai\relay\file-symlink\review-change.md'`.
   The identical failure was reproduced on a **pristine `git archive HEAD` export** (no edits
   from this change), so it is environmental/harness-related and not introduced here.
   PowerShell 7 coverage of this change was therefore obtained from a patched copy of the
   script in `%TEMP%` that forces only the two file-symlink cases to take the script's own
   skip path; every other assertion, including the line budget, install projection, doctor
   checks and lifecycle calls, ran unchanged. See "PowerShell 7 patched run" below.

## PowerShell 7 patched run

- Command: patched copy of the script in `%TEMP%` (only `New-Item -ItemType SymbolicLink`
  replaced so the two file-symlink cases take the script's own skip path), run with
  `pwsh -NoProfile -ExecutionPolicy Bypass`.
- Output: `SKIP V2-20 file symlink case: FORCED-SKIP`, `SKIP V2-23 file symlink case:
  FORCED-SKIP`, `PASS: 62 v2 calls; 48 outcome checks.`, exit code `0`.
- Authoritative post-`fix change` run: host `PowerShell 7.7.1`; patched copy
  `%TEMP%\test-v2-workflow-fix-nosymlink.ps1`; `-PackageRoot
  %TEMP%\engrelay-stage-fix-c4bb16adc1134c2ca585dfbbe36dc310` (post-`fix change` bytes,
  `RULES.md` `C687E334…` / `SKILL.md` `77C57229…`); `-LogPath
  %TEMP%\engrelay-v2-fix-pwsh7.json`. Output `SKIP V2-20 file symlink case: FORCED-SKIP`,
  `SKIP V2-23 file symlink case: FORCED-SKIP`, `PASS: 62 v2 calls; 48 outcome checks.`;
  exit code `0`; the log reports `hostVersion=7.7.1`, `calls=62`, `checks=48`, `failures=0`.
  The junction-rejection cases inside `V2-20`/`V2-23` still executed and passed; only the two
  file-symlink cases took the forced skip path.
- Historical (superseded) run: the earlier completed PowerShell 7 run used the staging package
  built **before** the final one-line rewording inside `SKILL.md` (step 3 wording
  de-duplication). That edit keeps `SKILL.md` at 65 lines and changes no assertion surface; the
  post-`fix change` run above is the authoritative PowerShell 7 result.
- Input match: `payload/` bytes are unchanged since both post-`fix change` runs (working-tree
  `RULES.md` / `SKILL.md` hashes still equal the staging hashes listed above). After those runs
  only evidence prose changed — `docs/reviews/harden-v2-finish-continuous-execution/**`
  (export-ignored, outside the package) and the bilingual root `CHANGELOG*.md` entries that
  record these results; no `payload/`, `scripts/`, or root `snapshot.json` byte changed, and
  the suite asserts none of those prose files.
- Limits: the two file-symlink cases are not covered on PowerShell 7 in this environment
  (they are also skipped on PowerShell 5.1 here for lack of administrator privilege), and the
  unmodified script cannot complete under PowerShell 7 on this workstation (see item 2 above,
  reproduced on a pristine `HEAD` export).

## Not covered

- External Codex / Cursor / Claude host loading remains unverified locally.
- `test-workflow-profiles.ps1`, `test-public-package.ps1`, `test-human-doc-lifecycle.ps1` and
  `test-lite-state.ps1` were not re-run: this change touches only v2 rule/Skill prose and
  bilingual documentation, with no manager, profile, or installer payload changes.
