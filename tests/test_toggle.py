"""Pass/fail switches for merge-queue scenarios.

* `ci/fail/<branch-name>`          -> `test` job always fails.
* `ci/fail-in-queue/<branch-name>` -> fails only on merge-queue builds
  (CIRCLE_BRANCH starts with gh-readonly-queue/), so the PR itself is green
  and can be queued, but its queue entry fails.
* `ci/flaky/<branch-name>`         -> fails ~50% of runs.

Each PR uses its own file name, so toggles never conflict between PRs.
"""
import os
import random
from pathlib import Path

CI = Path(__file__).resolve().parent.parent / 'ci'


def _markers(kind):
    return sorted(
        p.name for p in (CI / kind).glob('*') if p.name != '.gitkeep'
    )


def _in_merge_queue():
    return os.environ.get('CIRCLE_BRANCH', '').startswith('gh-readonly-queue/')


def test_no_fail_markers():
    markers = _markers('fail')
    assert not markers, f'forced failure via ci/fail/: {markers}'


def test_no_fail_in_queue_markers():
    markers = _markers('fail-in-queue')
    if _in_merge_queue():
        assert not markers, f'forced queue failure via ci/fail-in-queue/: {markers}'


def test_flaky_markers():
    markers = _markers('flaky')
    if markers:
        assert random.random() < 0.5, f'flaky failure via ci/flaky/: {markers}'
