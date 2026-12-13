# EngRelay 2.4.0 release review

[简体中文](release.zh-CN.md)

## Review outcome

Independent review passed after corrections. The archived proposal and implementation each retained the original Round 1 FIX REQUIRED and Round 2 PASS. The subsequent direct closeout adjustment was reviewed against the current main specification alongside the archived work. This release review did not change those counters.

The bilingual guides now distinguish the split rules inside `plan` from upfront advice for direct `finish`. They explain that a writable change review closes covered items on PASS. A reviewer cannot edit the product, tests, design or requirements. The Skill now agrees with the card rule for one remaining ready WP.

## Partial PASS drill

An independent agent read the rules and reviewed a fictional M change with three items. Only A was in scope. Its document matched the sample identifier and evidence. The agent wrote a Round 1 PASS report and active pointer, checked A, refreshed the ledger, table and graph, and moved progress from 0% to 30%. B needed an external result and C still needed local work. Both stayed unchecked. The card recommended `finish sample` with `do sample WP-03` as the alternative. Hashes of the product document, evidence, finish record, proposal, design and specification stayed unchanged.

The [earlier drills](behavior-drills.md) and [working-tree checks](v2-workflow-test.md) describe earlier inputs. The new drill did not execute the subsequent external-only branch, a real quota interruption or external host loading.

## Clean package

The release export from `0d2554a` contained 89 inventoried files (1,481,718 bytes) plus the snapshot. OpenSpec strict validation passed all three specs. No changes remained active.

- Windows PowerShell 5.1.26100.10248 passed 62 v2 calls and 48 checks. Two optional file symlink cases were skipped for insufficient privileges.
- PowerShell 7.7.1 passed 64 v2 calls and 48 checks with the unmodified suite, including both file symlink cases.
- Both hosts passed 83 profile calls and 32 checks each. Each public package run passed fresh installation and drift rejection. The optional frozen v1.6.1 upgrade was skipped because that package was not supplied.
- Snapshot SHA256 `e6db6ec16698752f108f47f139151accad8a1340fcbd14224f6fb756b67e38f8`.
