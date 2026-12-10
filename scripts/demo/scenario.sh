#!/usr/bin/env bash
# Create the branches + PRs for one merge-queue demo scenario.
#
#   scripts/demo/scenario.sh <id> [--no-pr]
#   scripts/demo/scenario.sh list
#
# Every branch is (re)created from the current origin/dev and force-pushed, so
# a scenario can be re-run. PRs are opened against dev with `gh` (skipped with
# --no-pr, or if gh is not authenticated: a compare URL is printed instead).
# See docs/scenarios.md for what each scenario demonstrates.
set -euo pipefail

REPO=IGVF-DACC/merge-queue-test
ROOT=$(git rev-parse --show-toplevel)
cd "$ROOT"

OPEN_PR=1
[[ "${2:-}" == "--no-pr" ]] && OPEN_PR=0

ORIG_BRANCH=$(git rev-parse --abbrev-ref HEAD)
restore() { git checkout -q "$ORIG_BRANCH"; }
trap restore EXIT

if [[ -n "$(git status --porcelain)" ]]; then
  echo "Working tree not clean; commit or stash first." >&2
  exit 1
fi
git fetch -q origin dev

# ---------------------------------------------------------------- helpers
start() {  # start <branch>
  git checkout -q -B "$1" origin/dev
}

finish() {  # finish <branch> <title> <expected-outcome>
  local branch=$1 title=$2 expected=$3
  git add -A
  git commit -q -m "$title" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
  git push -q -f -u origin "$branch"
  local body
  body=$(printf '**Scenario branch:** `%s`\n\n**Expected:** %s\n\nSee docs/scenarios.md.\n\n🤖 Generated with [Claude Code](https://claude.com/claude-code)' "$branch" "$expected")
  if (( OPEN_PR )) && gh auth status >/dev/null 2>&1; then
    # Only an OPEN PR counts: merged/closed PRs for a re-used branch name must
    # not stop a re-run from opening a fresh PR.
    local open_url
    open_url=$(gh pr list --repo "$REPO" --head "$branch" --state open --json url -q '.[0].url')
    if [[ -n "$open_url" ]]; then
      echo "PR for $branch already exists: $open_url"
    else
      gh pr create --repo "$REPO" --base dev --head "$branch" --title "$title" --body "$body"
    fi
  else
    echo "Open PR: https://github.com/$REPO/compare/dev...$branch?expand=1"
  fi
}

trivial() {  # trivial <branch> : independent change, never conflicts
  # Fixed text, appended: deterministic, yet a re-run of a scenario whose
  # file already landed on dev still produces a non-empty diff.
  mkdir -p docs/scratch
  echo "Change from $1" >> "docs/scratch/$1.md"
}

mark_fail()  { echo "$1" > "ci/fail/$1"; }
mark_fail_in_queue() { echo "$1" > "ci/fail-in-queue/$1"; }
mark_flaky() { echo "$1" > "ci/flaky/$1"; }

json_edit() {  # json_edit <file> <python expression on d>
  python3 - "$1" "$2" <<'EOF'
import json, sys
path, expr = sys.argv[1], sys.argv[2]
d = json.load(open(path))
exec(expr)
open(path, 'w').write(json.dumps(d, indent=4) + '\n')
EOF
}

regen() { python3 scripts/generate_mappings.py >/dev/null; }

simple() {  # simple <branch> <title> <expected>
  start "$1"; trivial "$1"; finish "$1" "$2" "$3"
}

# ---------------------------------------------------------------- scenarios
s0() {
  simple s0-a "S0: independent change A" "Merges normally under strict mode."
  simple s0-b "S0: independent change B" "After s0-a merges, shows 'out of date' under strict; needs 'Update branch' + a second full CI run."
}
s1() {
  simple s1-a "S1: queue with 'Only build pull requests' ON" "No gh-readonly-queue pipeline in CircleCI; statuses stay pending; entry ejected at timeout."
}
s2() {
  simple s2-a "S2: merge-queue happy path" "Queue build on gh-readonly-queue/dev/*, one squash commit on dev (= tested SHA), queue branch deleted."
}
s2b() {
  simple s2b-a "S2b: strict ON + queue, A" "Queue and merge first."
  simple s2b-b "S2b: strict ON + queue, B" "Once s2b-a lands: can this behind-dev PR still be queued while strict is ON? Record result."
}
s3() {
  simple s3-a "S3: behind dev but clean" "Can be queued without 'Update branch' (strict OFF); queue builds it on current dev."
}
s4() {
  simple s4-a "S4: grouping A" "Queue A, B, C together: one queue build per entry; pushes to dev = one per merged group."
  simple s4-b "S4: grouping B" "See s4-a."
  simple s4-c "S4: grouping C" "See s4-a."
}
s5() {
  simple s5-a "S5: queue A (passes)" "Lands."
  start s5-b; trivial s5-b; mark_fail_in_queue s5-b
  finish s5-b "S5: queue B (fails only in queue)" "Green on the PR; its queue build fails (ci/fail-in-queue) and it is ejected; s5-c gets rebuilt without it."
  simple s5-c "S5: queue C (passes)" "Rebuilt after s5-b is ejected, then lands."
}
s6() {
  start s6-a
  sed -i 's/\bgreet(/hello(/g; s/def greet_all/def hello_all/; s/greet_all/hello_all/g' src/mqdemo/greeting.py tests/test_greeting.py
  sed -i 's/import greet, /import hello, /' tests/test_greeting.py
  finish s6-a "S6: rename greet -> hello" "Green alone; lands first."
  start s6-b
  cat > tests/test_greet_extra.py <<'EOF'
from mqdemo.greeting import greet


def test_greet_empty():
    assert greet('') == 'Hello, !'
EOF
  finish s6-b "S6: add test using greet()" "Green alone; queued behind s6-a the combined build fails (ImportError) and it is ejected."
}
s7() {
  start s7-a; sed -i '2s/.*/Repo for testing merge queue (edited by s7-a)/' README.md
  finish s7-a "S7: edit README line 2 (A)" "Lands."
  start s7-b; sed -i '2s/.*/Repo for testing merge queue (edited by s7-b)/' README.md
  finish s7-b "S7: edit README line 2 (B)" "Queueable (no conflict with dev) but removed from queue: conflicts with PR ahead. Rebase after s7-a lands, re-queue."
}
s8() {
  start s8-base; sed -i '1s/.*/# merge-queue-test (s8-base)/' README.md
  finish s8-base "S8: base change to README title" "Merge this first."
  start s8-a; sed -i '1s/.*/# merge-queue-test (s8-a)/' README.md
  finish s8-a "S8: conflicting README title" "After s8-base lands: 'Merge when ready' blocked by conflict with dev until rebased."
}
m1() {
  start m1-a; json_edit src/mqdemo/schemas/lab.json "d['properties']['phone'] = 'keyword'"; regen
  finish m1-a "M1: add lab.phone" "Lands."
  start m1-b; json_edit src/mqdemo/schemas/lab.json "d['properties']['email'] = 'keyword'"; regen
  finish m1-b "M1: add lab.email" "lab.json hash/index_name lines conflict with m1-a -> removed from queue before CI. Rebase, regenerate mappings, re-queue."
}
m2() {
  start m2-a; json_edit src/mqdemo/schemas/lab.json "d['properties']['institute'] = 'text'"; regen
  finish m2-a "M2: change lab.institute type" "Lands."
  start m2-b; json_edit src/mqdemo/schemas/sample.json "d['embedded'] = sorted(d['embedded'] + ['lab.institute'])"; regen
  finish m2-b "M2: embed lab.institute in sample" "Textually clean with m2-a but sample.json is stale in the combination -> check-mappings fails in queue -> ejected."
}
m2neg() {  # M2 again on other fields, for phase P2-nomap (check-mappings NOT required)
  start m2neg-a; json_edit src/mqdemo/schemas/award.json "d['properties']['pi'] = 'text'"; regen
  finish m2neg-a "M2-neg: change award.pi type" "Lands."
  start m2neg-b; json_edit src/mqdemo/schemas/sample.json "d['embedded'] = sorted(d['embedded'] + ['award.pi'])"; regen
  finish m2neg-b "M2-neg: embed award.pi in sample" "With check-mappings not required, the stale sample.json lands on dev; the dev push then fails check-mappings."
}
m3() {
  start m3-a; json_edit src/mqdemo/schemas/award.json "d['properties']['pi'] = 'keyword'"; regen
  finish m3-a "M3: add award.pi" "Lands."
  start m3-b; json_edit src/mqdemo/schemas/sample.json "d['properties']['organism'] = 'keyword'"; regen
  finish m3-b "M3: add sample.organism" "Independent of m3-a: lands without rebase or regeneration."
}
s9() {
  start s9-a; trivial s9-a; mark_flaky s9-a
  finish s9-a "S9: flaky test" "Re-run PR checks until green, then queue; a flaky failure in the queue ejects it instead of merging."
}
s10() {
  start s10-a; sed -i "s/__version__ = .*/__version__ = '0.0.2'/" src/mqdemo/__init__.py
  finish s10-a "S10: bump version to 0.0.2" "Lands."
  start s10-b; sed -i "s/__version__ = .*/__version__ = '0.1.0'/" src/mqdemo/__init__.py
  finish s10-b "S10: bump version to 0.1.0" "Conflicts with s10-a ahead in the queue -> removed."
}

ALL="s0 s1 s2 s2b s3 s4 s5 s6 s7 s8 m1 m2 m2neg m3 s9 s10"
case "${1:-}" in
  list|"") echo "Scenarios: $ALL"; exit 0 ;;
  *) if [[ " $ALL " == *" $1 "* ]]; then "$1"; else echo "Unknown scenario: $1" >&2; exit 1; fi ;;
esac
