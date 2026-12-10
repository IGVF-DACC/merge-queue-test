# merge-queue-test (s8-base)
Repo for testing merge queue (edited by s7-a and s7-b)

A sandbox that copies igvfd's `dev` workflow so we can try a GitHub merge queue before
enabling it on igvfd. See [docs/scenarios.md](docs/scenarios.md).

- `src/mqdemo/`: a tiny package. `schemas/` are hand-written. `mappings/` are **generated**
  (`python scripts/generate_mappings.py`). They copy igvfd's opensearch mappings, including
  the `hash` and `index_name` header lines.
- CircleCI workflow `mq-tests`: `lint`, then `test` and `check-mappings`
  (`generate_mappings.py --raise-on-diff`).
- `ci/fail/`, `ci/fail-in-queue/` and `ci/flaky/`: drop a file named after your branch to
  make `test` fail.
- `scripts/demo/scenario.sh <id>`: creates the branches and PRs for a scenario.

Local run:
```
pip install pytest pyflakes
python -m pyflakes src tests scripts
python -m pytest
python scripts/generate_mappings.py --raise-on-diff
```
