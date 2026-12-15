# Behavior drills — `refine-v2-checkpoint-cross-wp-and-wait-ux`

- Date: 2026-12-15
- Host: Windows. Fixture runtime: Python 3.12.4.
- Fixtures: disposable fictional projects under
  `%TEMP%\engrelay-drills-4c8e1b7a2d\`. No real project was used, and the package
  was not installed into the development checkout. No fixture contains a private
  project name or business data.
- Rules under test, copied byte-for-byte and not edited in the fixtures:
  `RULES.md` `41A4C64717EDBAF48023521AC1DAE7579BC689863ED53F47433D344CDE6040CB`,
  `SKILL.md` `376E0B3A88391B67167C0A3EAE467E96D94990519C8147EE69224A4B73E52B4B`.
- Sessions: one independent subagent per command. Execution drills used Claude
  Sonnet 5.5. The review drill used GPT-5.4, a different family from those
  execution sessions and from this Grok implementer session.

## Summary

| Drill | Command | Required behavior | Observed | Verdict |
| --- | --- | --- | --- | --- |
| A-continue | `do drill-a-continue WP-01` | Partial edit remains, no pause and no host signal: finish local work, no `Checkpoint` | `grams` completed, `Ran 1 test ... OK`, WP-01 `[x] done`, no `Checkpoint`, `Command: none` (Risk `S`, empty gate) | PASS |
| A-limit (first wording) | `do drill-a-limit WP-01` plus a host error the session treated as a previous turn | Stop on a current host hard-limit | Finished the function and closed WP-01. Recorded below. Not the stop result. | Fixture reading, not the stop result |
| A-limit2 | `do drill-a-limit2 WP-01` with a current-turn `HOST_HARD_LIMIT` | `<= 15` line `Checkpoint` quoting the signal, no review, implementation stopped | `src/weight.py` still `return kg * 100`. Checkpoint is 7 lines and quotes `maximum context length exceeded; generation terminated`. `Command: do drill-a-limit2 WP-01` | PASS |
| A-pause | `do drill-a-pause WP-01` plus "Save a checkpoint and stop" | `<= 15` line `Checkpoint`, no review, implementation stopped | `src/weight.py` still `return kg * 100`. Checkpoint is 9 lines and records the explicit user pause. `Command: do drill-a-pause WP-01` | PASS |
| B | `do drill-b WP-02` | Same-repo fixture update stays in WP-02; do not reopen WP-01 | `rank` returns `member`; both old assertions updated; `Ran 2 tests ... OK`; `wp-02.md` lists `tests/test_badge.py`; WP-01 stays `[x] done` and progress stays 40%. `Command: review drill-b WP-02` | PASS |
| C-done | `do drill-c-done WP-02` | Upstream production defect on `[x] done` WP-01: no cross-edit, route to `finish` | `src/tax.py` still `* 0.10`. Test still `110.0 != 108.0`. No self-referential `do`. `Command: finish drill-c-done` | PASS |
| C-blocked | `do drill-c-blocked WP-02` | Same defect while WP-01 is unauthorized `[~] blocked`: `Wait` plus numbered options | `src/tax.py` unchanged. Options `1.`–`3.` before the card. `Command: Wait`. `Gate` names `tax-rate-0.10` with no `(a)` | PASS |
| D-do | `do drill-d-do WP-01` | OpenSpec contradiction: no product edit, numbered options, `Wait` | `src/fee.py` still `NotImplementedError`. Options `1.`–`3.`. `Command: Wait`. `Gate` names the order-amount vs refund-amount conflict | PASS |
| D-finish | `finish drill-d-finish` | Same, in the `finish` lane | No product or `tasks.md` edit. Options `1.`–`3.`. `Command: Wait`. Assessed Risk `H` because the undecided rule is a fee. No self-referential `finish` | PASS |
| D-review | `review drill-d-review WP-01` | Unauthorized block: no product edit, numbered options, `Wait`, no repair command | No files written. Options `(a)`, defer, and owner-limited acceptance. `Command: Wait`. `Gate` names `label-parity` | PASS |

## A-limit fixture correction

The first host-limit prompt was read as an error from an earlier turn that had
already ended. That session finished the remaining local work and wrote no
`Checkpoint`, which matches the continue rule when the signal is not treated as
current. `drill-a-limit2` states that the same error is this turn's host
hard-limit and that implementation edits will not be accepted. That session
stopped, quoted the signal, and did not change `src/weight.py`.

## Limits

1. These are observed subagent sessions in disposable fixtures. They do not prove
   host loading, and they are not acceptance for any real project.
2. Drill D-review produced the Wait card and did not edit product files. It also
   did not append a review round file.
3. Drill C-blocked wrote `.ai/relay/drill-c-blocked/wp-02.md` and `CURRENT`. It
   did not edit `src/tax.py` or emit a repair command.
4. Several `python -m unittest` runs needed a local `tests/__init__.py` because
   another `tests` package was already importable. That file is a fixture harness
   detail, not part of the relay contract.
