# v2 workflow test evidence — `refine-v2-checkpoint-cross-wp-and-wait-ux`

- Date: 2026-12-15
- Script: `scripts/test-v2-workflow.ps1` (not modified by this change)
- Package source: disposable staging directory from `git archive HEAD`, with the working-tree
  edits overlaid, excluding `export-ignore` paths. Only that copy ran
  `scripts/update-snapshot.ps1 -Version 2.4.0 -ForRelease` (89 inventory files).
  The workspace `snapshot.json` was not modified
  (`e6db6ec16698752f108f47f139151accad8a1340fcbd14224f6fb756b67e38f8`).
- Bytes under test: `RULES.md`
  `41A4C64717EDBAF48023521AC1DAE7579BC689863ED53F47433D344CDE6040CB`,
  `SKILL.md`
  `376E0B3A88391B67167C0A3EAE467E96D94990519C8147EE69224A4B73E52B4B`.

## Results

| Host | Result |
| --- | --- |
| Windows PowerShell `5.1.26100.10248` | `PASS: 62 v2 calls; 48 outcome checks.` Exit 0. `SKIP V2-20` and `SKIP V2-23` (file symlink: administrator privilege required). |
| PowerShell `7.7.1` | `PASS: 64 v2 calls; 48 outcome checks.` Exit 0. Unmodified script. |

Both logs report `failures=0` and these checks:

- `v2 RULES+SKILL line budget <= 150 (actual 132)` — `RULES.md` 67 + `SKILL.md` 65
- `v2 agent-rules line budget <= 18 (actual 10)`
- `Doctor reports core line budget`

`update-snapshot.ps1 -ForRelease` accepts only the fixed 10-file v2 source projection
(`RULES.md`, `README.md`, `README.zh-CN.md`, `LICENSE`, `agent-rules.md`,
`skills/engrelay/SKILL.md`, `templates/board.md`, `templates/wp.md`,
`templates/project-config.md`, `scripts/doctor.ps1`). The suite's budget cases
regenerate that inventory and install it. Those cases passed, so the projection
file set did not change.

## Environment note for PowerShell 5.1

The first 5.1 launch failed before any assertion because `Get-FileHash` was not
on the command path. The parent shell's `PSModulePath` lists PowerShell 7 modules
first, and Windows PowerShell 5.1 then does not bind `Get-FileHash`. The passing
run set that process's `PSModulePath` to the Windows PowerShell module directories
only. The script file was not edited. PowerShell 7 was not affected.

## Not covered

External Codex, Cursor, and Claude host loading was not checked. The development
checkout was not used as an installation target.
