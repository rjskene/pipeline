#!/bin/bash
# docs/dev-structure.md and dev/roles.json are one table, every rule has one row,
# and what the document and the review prompt name exists.
set -uo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DOC="$REPO_ROOT/docs/dev-structure.md"
ROLES="$REPO_ROOT/dev/roles.json"
BRIEF="$REPO_ROOT/dev/briefs/review.md"

PASS=0; FAIL=0
check() { if eval "$2"; then echo "  PASS: $1"; PASS=$((PASS+1)); else echo "  FAIL: $1"; FAIL=$((FAIL+1)); fi; }

section() { awk -v h="## $1" '$0 == h {on=1; next} /^## /{on=0} on' "$2"; }
doc_table() { # FILE -> "role model effort", sorted
  section "Model and effort" "$1" | awk -F'|' '/^\| `/ {gsub(/[` ]/, "", $2); gsub(/^ +| +$|`/, "", $3); gsub(/^ +| +$|`/, "", $4); print $2, $3, $4}' | sort
}
json_table() { # FILE
  jq -r '.roles | to_entries[] | "\(.key) \(if .value.same_as then "its session'"'"'s its session'"'"'s" else "\(.value.model) \(.value.effort)" end)"' "$1" | sort
}

check "roles.json is not empty" '[ "$(json_table "$ROLES" | wc -l)" -ge 9 ]'
check "the document's model table equals dev/roles.json" 'diff <(doc_table "$DOC") <(json_table "$ROLES")'
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
jq '.roles.build.effort = "low"' "$ROLES" > "$T/roles.json"
check "a changed effort is noticed" '! diff <(doc_table "$DOC") <(json_table "$T/roles.json") >/dev/null'
jq 'del(.roles.lab)' "$ROLES" > "$T/roles.json"
check "a removed role is noticed" '! diff <(doc_table "$DOC") <(json_table "$T/roles.json") >/dev/null'

for role in $(jq -r '.roles | to_entries[] | select(.value.kind == "session") | .key' "$ROLES"); do
  check "role $role has one row under Roles" '[ "$(section Roles "$DOC" | grep -c "^| \`$role\` |")" = 1 ]'
done
for n in 1 2 3 4 5 6 7 8 9 10 11 12; do
  check "rule R$n has one row" '[ "$(grep -c "^| R$n |" "$DOC")" = 1 ]'
done

for f in $(grep -ohE '\bdev/(scripts|hooks|briefs)/[a-z-]+\.(sh|py|md)|\btests/test-dev-[a-z-]+\.sh' "$DOC" "$BRIEF" | sort -u); do
  check "$f exists" '[ -f "$REPO_ROOT/$f" ]'
done
check "the review prompt opens with the line the guard reads" '[ "$(head -1 "$BRIEF")" = "DEV-AGENT: review pr={{PR}} head={{HEAD}}" ]'
check "the review prompt shows the lines merge-pr.sh reads" 'grep -E "^ +\*\*Verdict:\*\* Approved$" "$BRIEF" >/dev/null && grep -E "^ +\*\*Head:\*\* \{\{HEAD\}\}$" "$BRIEF" >/dev/null'
check "the only placeholders are PR, HEAD and DONE" '[ "$(grep -oE "\{\{[A-Z]+\}\}" "$BRIEF" | sort -u | tr -d "\n")" = "{{DONE}}{{HEAD}}{{PR}}" ]'
check "CLAUDE.md points to the document" 'grep -F "docs/dev-structure.md" "$REPO_ROOT/CLAUDE.md" >/dev/null'

echo "RESULT: $PASS passed, $FAIL failed"
[ "$FAIL" = 0 ]
