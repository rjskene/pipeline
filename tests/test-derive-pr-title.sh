#!/bin/bash
# Tests for scripts/derive-pr-title.sh — the helper that converts an issue
# title + label set into a Conventional-Commits PR title. See issue #56 and
# its approved plan for the derivation rule table (source of truth lives in
# the helper itself).
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
HELPER="$REPO_ROOT/scripts/derive-pr-title.sh"
# shellcheck source=scripts/check-conventional-title.sh
source "$REPO_ROOT/scripts/check-conventional-title.sh"

PASS=0
FAIL=0

pass_msg() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail_msg() { echo "  FAIL: $1 — $2"; FAIL=$((FAIL + 1)); }

# assert_stdout <desc> <expected-stdout> <args...>
# Runs the helper with --title-override / --labels-override args and asserts
# exit 0 + exact stdout match. The expected title must itself pass the title
# gate (CONVENTIONAL_TITLE_REGEX), so no case can pin an unmergeable title.
assert_stdout() {
  local desc="$1"; shift
  local expected="$1"; shift
  local actual rc
  if ! [[ "$expected" =~ $CONVENTIONAL_TITLE_REGEX ]]; then
    fail_msg "$desc" "expected title '$expected' does not match CONVENTIONAL_TITLE_REGEX"
    return
  fi
  set +e
  actual=$(bash "$HELPER" "$@" 2>/dev/null)
  rc=$?
  set -e
  if [ "$rc" -ne 0 ]; then
    fail_msg "$desc" "expected exit 0, got $rc; stdout='$actual'"
    return
  fi
  if [ "$actual" = "$expected" ]; then
    pass_msg "$desc"
  else
    fail_msg "$desc" "expected '$expected', got '$actual'"
  fi
}

# assert_refusal <desc> <args...>
# Asserts exit 2, empty stdout, and stderr matches both refusal phrases.
assert_refusal() {
  local desc="$1"; shift
  local stdout stderr rc
  local tmp_err
  tmp_err=$(mktemp)
  set +e
  stdout=$(bash "$HELPER" "$@" 2>"$tmp_err")
  rc=$?
  set -e
  stderr=$(cat "$tmp_err"); rm -f "$tmp_err"
  if [ "$rc" -ne 2 ]; then
    fail_msg "$desc" "expected exit 2, got $rc"
    return
  fi
  if [ -n "$stdout" ]; then
    fail_msg "$desc" "expected empty stdout, got '$stdout'"
    return
  fi
  if ! grep -q "is a tracker" <<<"$stderr"; then
    fail_msg "$desc" "stderr missing 'is a tracker': '$stderr'"
    return
  fi
  if ! grep -q "Close the issue or rename it" <<<"$stderr"; then
    fail_msg "$desc" "stderr missing 'Close the issue or rename it': '$stderr'"
    return
  fi
  pass_msg "$desc"
}

# Task 1: passthrough — title already conforms to Conventional Commits.
assert_stdout \
  "passthrough: feat(scope): ... is returned verbatim" \
  "feat(execute-issue-plan): derive PR title" \
  999 --title-override 'feat(execute-issue-plan): derive PR title' --labels-override ''

# Task 2: epic-prefix issues are trackers and must be refused.
assert_refusal \
  "refusal: epic(scope) title exits 2 with tracker stderr" \
  999 --title-override 'epic(redline): tracker for #1, #2' --labels-override ''

# Task 3: the `tracker` label is a secondary signal — refuse even when the
# title has no epic() prefix.
assert_refusal \
  "refusal: tracker label exits 2 even without epic title" \
  999 --title-override 'Something descriptive' --labels-override 'tracker'

# Task 4: bug(<scope>): ... → fix(<scope>): ... with scope normalization.
assert_stdout \
  "rewrite: bug(install) -> fix(install)" \
  "fix(install): X breaks Y" \
  999 --title-override 'bug(install): X breaks Y' --labels-override ''

assert_stdout \
  "rewrite: bug(Install_Path) lowercases scope, preserves underscores" \
  "fix(install_path): X" \
  999 --title-override 'bug(Install_Path): X' --labels-override ''

# Task 5: `bug` label fallback — no bug() prefix, take scope from title
# parenthetical (if any) else `general`; strip `prefix:` from summary.
assert_stdout \
  "bug label: no parenthetical → general scope, full title as summary" \
  "fix(general): Postsearch audit: distinguish BLOCKED from peeks" \
  999 --title-override 'Postsearch audit: distinguish BLOCKED from peeks' --labels-override 'bug'

assert_stdout \
  "bug label: parenthetical in title wins for scope" \
  "fix(audit): Crash in (audit): something" \
  999 --title-override 'Crash in (audit): something' --labels-override 'bug'

assert_stdout \
  "bug label: strips 'prefix:' from summary" \
  "fix(general): fix the thing" \
  999 --title-override 'skill: fix the thing' --labels-override 'bug'

# Task 6: `enhancement` label fallback — same shape as bug label, emits feat.
assert_stdout \
  "enhancement label: no prefix → feat(general) with full title" \
  "feat(general): Add modal for X" \
  999 --title-override 'Add modal for X' --labels-override 'enhancement'

assert_stdout \
  "enhancement label: strips 'web modal:' prefix; multi-label list" \
  "feat(general): add support for X" \
  999 --title-override 'web modal: add support for X' --labels-override 'enhancement,priority/P1'

# Task 7: no signal → default chore(general).
assert_stdout \
  "default fallback: chore(general) when no prefix/bug/enhancement signal" \
  "chore(general): random title with no prefix" \
  999 --title-override 'random title with no prefix' --labels-override 'priority/P2'

# Task 8 (#507): non-canonical conventional-commit types normalize the type
# while preserving the author's scope, instead of double-prefixing to
# chore(general): <verbatim>.
assert_stdout \
  "non-canonical type with scope, no label -> chore(<scope>)" \
  "chore(mock-web): exercise mock-web end-to-end" \
  999 --title-override 'dogfood(mock-web): exercise mock-web end-to-end' --labels-override ''

assert_stdout \
  "non-canonical type with scope + enhancement label -> feat(<scope>)" \
  "feat(mock-web): X" \
  999 --title-override 'dogfood(mock-web): X' --labels-override 'enhancement'

assert_stdout \
  "non-canonical type with scope + bug label -> fix(<scope>)" \
  "fix(mock-web): X" \
  999 --title-override 'dogfood(mock-web): X' --labels-override 'bug'

assert_stdout \
  "idempotent double-prefix strip: chore(general): dogfood(mock-web): X -> chore(mock-web): X" \
  "chore(mock-web): X" \
  999 --title-override 'chore(general): dogfood(mock-web): X' --labels-override ''

assert_stdout \
  "non-canonical type with no scope (no parentheses) -> existing default fallback chore(general)" \
  "chore(general): X" \
  999 --title-override 'dogfood: X' --labels-override ''

# Task 9 (#1498): bang-before-scope `type!(scope):` normalises to the
# canonical `type(scope)!:`; canonical breaking shapes pass through.
assert_stdout \
  "bang-before-scope: feat!(skills): x -> feat(skills)!: x" \
  "feat(skills)!: x" \
  999 --title-override 'feat!(skills): x' --labels-override ''

assert_stdout \
  "canonical breaking passthrough: feat(skills)!: x unchanged" \
  "feat(skills)!: x" \
  999 --title-override 'feat(skills)!: x' --labels-override ''

assert_stdout \
  "canonical breaking passthrough: feat!: x unchanged" \
  "feat!: x" \
  999 --title-override 'feat!: x' --labels-override ''

assert_stdout \
  "double-prefix unwrap with bang-before-scope inner: chore(general): feat!(a): x -> feat(a)!: x" \
  "feat(a)!: x" \
  999 --title-override 'chore(general): feat!(a): x' --labels-override ''

# #1707: canonical type whose scope fails the strict [a-z0-9_-]+ class keeps
# its type and gets a normalized scope (no chore(general) double prefix).
assert_stdout \
  "canonical type, comma scope: docs(plan-issue,evaluate-issue-plan): surface X -> normalized scope" \
  "docs(plan-issue-evaluate-issue-plan): surface X" \
  999 --title-override 'docs(plan-issue,evaluate-issue-plan): surface X' --labels-override ''

assert_stdout \
  "canonical type, comma+space+dot scope: docs(README, CLAUDE.md): x -> docs(readme-claude-md): x" \
  "docs(readme-claude-md): x" \
  999 --title-override 'docs(README, CLAUDE.md): x' --labels-override ''

assert_stdout \
  "canonical type, uppercase scope + trailing bang: fix(Derive-PR)!: x -> fix(derive-pr)!: x" \
  "fix(derive-pr)!: x" \
  999 --title-override 'fix(Derive-PR)!: x' --labels-override ''

assert_stdout \
  "canonical type, space scope + trailing bang: feat(a b)!: x -> feat(a-b)!: x" \
  "feat(a-b)!: x" \
  999 --title-override 'feat(a b)!: x' --labels-override ''

assert_stdout \
  "prefixed passthrough with bug label: fix(derive-pr-title): x unchanged" \
  "fix(derive-pr-title): x" \
  999 --title-override 'fix(derive-pr-title): x' --labels-override 'bug'

assert_stdout \
  "unprefixed title with bug label -> fix(general): <title>" \
  "fix(general): random unprefixed title" \
  999 --title-override 'random unprefixed title' --labels-override 'bug'

# #1707 Task 2: double-prefix unwrap and non-canonical type with a
# free-form inner scope.
assert_stdout \
  "double-prefix unwrap, free-form inner scope: chore(general): docs(README, x): y -> docs(readme-x): y" \
  "docs(readme-x): y" \
  999 --title-override 'chore(general): docs(README, x): y' --labels-override ''

assert_stdout \
  "non-canonical type, free-form scope: dogfood(Mock Web): X -> chore(mock-web): X" \
  "chore(mock-web): X" \
  999 --title-override 'dogfood(Mock Web): X' --labels-override ''

# #1754: the double-prefix unwrap fires on a free-form inner scope only when
# the inner type is a real Conventional-Commits type; a non-CC inner word with
# a free-form scope is summary text and passes through.
assert_stdout \
  "non-CC inner word, free-form scope passes through: docs(readme): see(Section 2): x unchanged" \
  "docs(readme): see(Section 2): x" \
  999 --title-override 'docs(readme): see(Section 2): x' --labels-override ''

assert_stdout \
  "non-CC inner word, free-form scope passes through: fix(a): note(Free Form): y unchanged" \
  "fix(a): note(Free Form): y" \
  999 --title-override 'fix(a): note(Free Form): y' --labels-override ''

assert_stdout \
  "non-CC inner word, free-form scope passes through: chore(general): dogfood(Mock Web): X unchanged" \
  "chore(general): dogfood(Mock Web): X" \
  999 --title-override 'chore(general): dogfood(Mock Web): X' --labels-override ''

# #1766 Task 1: one regex. The passthrough uses the title gate's own
# CONVENTIONAL_TITLE_REGEX, which rejects extra whitespace after the colon, so
# an unscoped canonical title has it collapsed first and keeps its type.
assert_stdout \
  "unscoped canonical type, two spaces after the colon: fix:  x -> fix: x" \
  "fix: x" \
  999 --title-override 'fix:  x' --labels-override ''

# Single-source pin: a copy beside a stub regex must follow the stub.
PIN_DIR="$(mktemp -d)"
trap 'rm -rf "$PIN_DIR"' EXIT
cp "$HELPER" "$PIN_DIR/derive-pr-title.sh"
echo "CONVENTIONAL_TITLE_REGEX='^never\$'" > "$PIN_DIR/check-conventional-title.sh"
pin_out=$(bash "$PIN_DIR/derive-pr-title.sh" 999 --title-override 'feat: x' --labels-override '' 2>/dev/null || true)
if [ "$pin_out" = "chore(general): x" ]; then
  pass_msg "single source: the passthrough regex comes from check-conventional-title.sh"
else
  fail_msg "single source: the passthrough regex comes from check-conventional-title.sh" "got '$pin_out'"
fi

# #1766 Task 2: --summary replaces only the text after `: `. The issue title and
# labels still decide type, scope and the breaking marker.
assert_stdout \
  "--summary: scoped title keeps type and scope" \
  "fix(a): count skipped tests" \
  999 --title-override 'fix(a): suite reports 2000/2000' --labels-override '' --summary 'count skipped tests'

assert_stdout \
  "--summary: bug label still decides the type" \
  "fix(general): count skips" \
  999 --title-override 'Something is broken' --labels-override 'bug' --summary 'count skips'

assert_stdout \
  "--summary: breaking marker survives" \
  "feat(a)!: y" \
  999 --title-override 'feat!(a): x' --labels-override '' --summary 'y'

assert_stdout \
  "--summary: a type prefix in the summary is dropped" \
  "fix(a): y: z" \
  999 --title-override 'fix(a): x' --labels-override '' --summary 'docs(b): y: z'

assert_stdout \
  "--summary: newlines collapse to one line" \
  "fix(a): l1 l2" \
  999 --title-override 'fix(a): x' --labels-override '' --summary $'l1\nl2'

assert_stdout \
  "--summary: ../ is rewritten to U+2044" \
  $'fix(a): see ..\xe2\x81\x84b' \
  999 --title-override 'fix(a): x' --labels-override '' --summary 'see ../b'

assert_stdout \
  "--summary: a blank summary falls back to the issue title" \
  "fix(a): x" \
  999 --title-override 'fix(a): x' --labels-override '' --summary ' '

assert_refusal \
  "--summary: an epic title is still refused" \
  999 --title-override 'epic(a): x' --labels-override '' --summary 'y'

echo "RESULT: $PASS passed, $FAIL failed"
[ "$FAIL" = "0" ]
