# Merge-queue demo results

| ID | Date | Settings | CircleCI pipelines (PR / queue / dev) | Wall-clock | Outcome | Matches igvfd plan? |
|---|---|---|---|---|---|---|
| S0 | 2026-12-09 | P0 (as a **ruleset**, not a classic rule) | 3 / 0 / 2 (PR: s0-a, s0-b, s0-b after rebase; dev: one per merge) | ~4.5 min from PRs opened to both merged (PR CI ~1m50s each; the extra run after the rebase added ~2 min) | s0-a merged. s0-b went `BEHIND` and its merge was refused (`Repository rule violations found: 3 of 3 required status checks are expected`). Update-branch (rebase) → new SHA → full new CI run → merged. Linear history, 2 squash commits. | Yes: k+(k−1) = 3 PR runs for k=2, as the plan says. |
| S1 | | P1 | | | | |
| S2 | | P2 | | | | |
| S2b | | P2-strict | | | | |
| S3 | | P2 | | | | |
| S4 | | P2 | | | | |
| S5 | | P2 | | | | |
| S6 | | P2 | | | | |
| S7 | | P2 | | | | |
| S8 | | P2 | | | | |
| M1 | | P2 | | | | |
| M2 | | P2 | | | | |
| M2-neg | | P2-nomap | | | | |
| M3 | | P2 | | | | |
| S9 | | P2 | | | | |
| S10 | | P2 | | | | |
| S11 | | P0 | | | | |

## Notes

- P0 was applied as a repository ruleset (id 29151031, named `dev`), not a classic branch-protection rule, so `GET /branches/dev/protection` returns 404 and the rules show up only under `/rules/branches/dev`. Same behaviour for S0. igvfd uses a classic rule, so the merge-queue settings in later phases may sit in a different part of the UI.
- Under a ruleset, refusing a behind PR gives the message "3 of 3 required status checks are expected" rather than "branch is out of date".
