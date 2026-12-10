# Merge-queue demo results

| ID | Date | Settings | CircleCI pipelines (PR / queue / dev) | Wall-clock | Outcome | Matches igvfd plan? |
|---|---|---|---|---|---|---|
| S0 | 2026-12-09 | P0 (as a **ruleset**, not a classic rule) | 3 / 0 / 2 (PR: s0-a, s0-b, s0-b after rebase; dev: one per merge) | ~4.5 min from PRs opened to both merged (PR CI ~1m50s each; the extra run after the rebase added ~2 min) | s0-a merged. s0-b went `BEHIND` and its merge was refused (`Repository rule violations found: 3 of 3 required status checks are expected`). Update-branch (rebase) → new SHA → full new CI run → merged. Linear history, 2 squash commits. | Yes: k+(k−1) = 3 PR runs for k=2, as the plan says. |
| S1 | | P1 | | | | |
| S2 | 2026-12-09 | P2 (ruleset) | 1 / 1 / 1 | ~3m15s from enqueue (00:10:43) to merged (00:13:56): ~20 s until the queue branch appeared, ~2m10s of CI, ~35 s from green to merge | Queue branch `gh-readonly-queue/dev/pr-4-6a1e50b…` appeared, all 3 statuses reported on its SHA `4fe039c`, `dev` moved forward by one squash commit **equal to that SHA** (parent = old `dev`), queue branch and head branch deleted. The `dev` push then started a 2nd CircleCI workflow on the same SHA, whose statuses replace the queue's. | Yes. Confirms the OAuth + "Only build PRs" OFF setup works with no config change, and the plan's line 43 point that the `dev` push run re-tests the exact queued SHA. |
| S2b | 2026-12-09 | P2-strict (ruleset: queue + strict ON) | 2 / 2 / 2 (no rebase run) | s2b-a ~2m40s from enqueue to merged; s2b-b ~2m15s | s2b-a queued and landed (`49c967b`). s2b-b was then 1 commit behind `dev` (`behind_by=1`), yet its `mergeStateStatus` stayed `CLEAN` (under P0 it was `BEHIND`). `enqueuePullRequest` **accepted it**. The queue built it on current `dev` and it landed as `e87e8ac` (= queue SHA) with its PR head unchanged (`b6fd8cb`). No update-branch and no second PR run. | **Answers the open question in igvfd plan "Consequences" item 2: no.** With a ruleset, strict is *not* enforced when a PR enters the queue, so it doesn't bring back the rebase loop or double runs. Turning strict OFF (item 3) is still the tidy choice, but here it's harmless either way. **Caveat:** tested with a ruleset; igvfd uses a classic rule, which wasn't tested. |
| S2b-classic | 2026-12-10 | P2-strict as a **classic** rule (ruleset disabled): strict ON + queue (squash, 2, 1–5, wait 5 min, ALLGREEN, 30 min) | 2 / 2 / 2 (no rebase run) | #7 ~2m40s from enqueue to merged; #8 ~2m40s | Same as the ruleset run. #7 landed (`0152b23`). #8 was then `behind_by=1`, still `CLEAN`, was accepted by `enqueuePullRequest`, and landed as `c1f559b` (= queue SHA) with its PR head unchanged (`5af2466`). | **Confirms with igvfd's kind of rule:** strict is not enforced when a PR enters the queue, so it doesn't undo the queue (igvfd plan "Consequences" item 2: no). |
| S3 | 2026-12-09 | P2 (ruleset) | 1 / 1 / 1 | ~2m40s from enqueue to merged | PR #3 was opened before S2 and was 1 commit behind `dev` after S2 landed. With strict OFF it showed `CLEAN` (not `BEHIND`), was queued with no update (head SHA unchanged), was built on current `dev`, and landed as `21488f2` (= queue SHA). | Yes (plan's "behind `dev` but merges cleanly" row). |
| S4 | 2026-12-10 | P2 (classic rule) | 3 / 3 / 2 | ~5m05s from queueing all 3 (01:00:09–12) to the last one landing (01:05:14) | One queue entry and one queue build per PR, each stacked on the one ahead: `pr-9` on `c1f559b`, `pr-10` on #9's commit, and `pr-11` on #10's. #9 and #10 built in parallel (concurrency 2) and landed **together in one push** (`dev` jumped `c1f559b`→`54dc300`). #11 was only built once a slot freed up, and landed in a second push. `dev` got **3 squash commits** (one per PR, not one combined) in 2 pushes, and CircleCI built only the head of each push: #9's commit `7f55784` has only its queue workflow. | Yes: "grouping doesn't combine builds; it only cuts push-to-`dev` runs" (2 instead of 3). Also, build concurrency caps the group: with concurrency 2, the third PR couldn't join the first group. |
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
- `gh pr merge <N> --squash` does **not** add a PR to the queue here. It prints "The merge strategy for dev is set by the merge queue" and then fails with "Auto merge is not allowed for this repository". Use the GraphQL `enqueuePullRequest` mutation (or the "Merge when ready" button). igvfd would need "Allow auto-merge" for `gh pr merge` to work, which the igvfd plan doesn't mention.
- With strict OFF, a behind PR's `mergeStateStatus` is `CLEAN`; to see that it's behind, use `compare/dev...<branch>` (`behind_by`).
- Since a commit status is keyed by SHA + context, the `dev` push run on the queued SHA overwrites the queue run's statuses. The queue run is still listed under `/commits/<sha>/statuses`.
- Classic rule UI: the merge-queue settings (method, concurrency, limits, timeout) **don't appear when the rule is first created**. Save it once with "Require merge queue" ticked, then edit the rule to set them. That's worth mentioning in igvfd's rollout steps.
- `/branches/<b>/protection` doesn't show the merge-queue settings; read them with GraphQL `repository.mergeQueue(branch:"dev"){configuration{…}}`.
