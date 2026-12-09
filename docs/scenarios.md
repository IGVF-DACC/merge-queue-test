# Merge-queue demo scenarios

This repo copies igvfd's `dev` setup (CircleCI OAuth integration, `ci/circleci: <job>`
commit statuses, required checks, linear history, squash merges) so that the proposals in
igvfd's `merge-queue-plan.md` can be tried here with real PRs.

Create a scenario's branches and PRs with `scripts/demo/scenario.sh <id>`. Record what
happens in [results.md](results.md).

## Switches
| Want | Do |
|---|---|
| `test` job fails | add `ci/fail/<branch>` |
| PR checks pass, but the merge-queue build fails | add `ci/fail-in-queue/<branch>` |
| `test` job fails about half the time | add `ci/flaky/<branch>` |
| `check-mappings` fails | edit `src/mqdemo/schemas/*.json` without running `python scripts/generate_mappings.py` |
| Slower or faster CI | `DEMO_SLEEP` in `.circleci/config.yml` (default 90 s) |

## Settings phases (changed in GitHub/CircleCI UI)
| Phase | `dev` branch protection | CircleCI "Only build pull requests" |
|---|---|---|
| **P0 baseline** (today's igvfd) | require PR; required checks `ci/circleci: lint`, `ci/circleci: test`, `ci/circleci: check-mappings`; **strict ON**; linear history ON; no queue | as found |
| **P1 queue, PR-only builds** | strict **OFF**; **Require merge queue** ON (squash, concurrency 2, group 1–5, wait 1 min, only merge non-failing ON, **timeout 10 min**) | **ON** |
| **P2 queue final** | as P1, with timeout 30 min | **OFF** (or a `gh-readonly-queue/.*` override) |
| **P2-strict** (only for S2b) | P2 + strict **ON** | OFF |
| **P2-nomap** (optional, M2-neg) | P2 without `check-mappings` required | OFF |

## Scenarios
| ID | Phase | How to run | Expected |
|---|---|---|---|
| S0 | P0 | Merge s0-a, then try s0-b | s0-b shows "out of date". "Update branch" triggers a second full run, so k PRs take k+(k−1) runs. |
| S1 | P1 | Queue s1-a | No `gh-readonly-queue/dev/*` pipeline. Statuses stay pending, and the entry is ejected at the timeout (community #38199). |
| S2 | P2 | Queue s2-a | A queue pipeline runs. `dev` gets one squash commit whose SHA is the tested SHA. The queue branch is deleted. |
| S2b | P2-strict | Queue s2b-a, then s2b-b once s2b-a has landed | Answers whether strict is enforced when a PR is queued. |
| S3 | P2 | Create s3-a, merge something else, queue s3-a | It can be queued without "Update branch". |
| S4 | P2 | Queue s4-a, s4-b, s4-c quickly | One queue build per entry. Pushes to `dev` are one per merged group. |
| S5 | P2 | Queue a, b, c in order | b fails in the queue and is ejected. c is rebuilt without b. a and c land. |
| S6 | P2 | Queue s6-a, then s6-b | Both are green alone. The combined build fails (ImportError), so s6-b is ejected. |
| S7 | P2 | Queue s7-a, then s7-b | s7-b conflicts with the PR ahead and is removed. Rebase it after s7-a lands, then re-queue. |
| S8 | P2 | Merge s8-base, then try s8-a | s8-a can't be queued (conflict with `dev`) until rebased. |
| M1 | P2 | Queue m1-a, then m1-b | Both regenerate `lab.json`, so the hash and index_name lines conflict and m1-b is removed before CI runs. Rebase, regenerate, re-queue. |
| M2 | P2 | Queue m2-a, then m2-b | Textually clean, but `sample.json` is stale in the combination. `check-mappings` fails in the queue and m2-b is ejected. |
| M2-neg | P2-nomap | Same as M2 | The stale mapping lands on `dev` and the `dev` push build goes red. This shows `check-mappings` must stay required. |
| M3 | P2 | Queue m3-a and m3-b | Both land without a rebase. |
| S9 | P2 | Re-run s9-a's checks until green, then queue it | If the queue run fails, the PR is ejected and not merged. |
| S10 | P2 | Queue s10-a, then s10-b | s10-b conflicts with the PR ahead and is removed. |
| S11 | → P0 | Turn the queue off and strict on | Open PRs show "out of date" again. No code changes needed. |
