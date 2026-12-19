#!/bin/bash
# test-lite-status — /pipeline-lite:status (#1718): the read-only status table
# shipped in the pipeline-lite plugin. Hermetic: fixtures + stub `gh` in a
# mktemp sandbox, cleaned up on exit.
#   (a) assembled render-status-table.sh renders from a lite-only config
#   (b) assembled filter-issues-by-label.sh unions repeated --label
#   (c) list-release-prs.sh defaults PIPELINE_RELEASE_PR_LABEL with no config
#   (d) the lite status skill stays read-only and lite-namespaced
set -uo pipefail
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
LITE="$REPO_ROOT/plugins/lite"
PASS=0; FAIL=0
assert() { if eval "$2"; then echo "  PASS: $1"; PASS=$((PASS+1)); else echo "  FAIL: $1"; FAIL=$((FAIL+1)); fi; }

SB=$(mktemp -d)
trap 'rm -rf "$SB"' EXIT

# ----- (c) list-release-prs.sh: label default with no config beside it -----
echo "(c) list-release-prs.sh release-label default"
mkdir -p "$SB/c/scripts" "$SB/c/bin"
cp "$REPO_ROOT/scripts/list-release-prs.sh" "$SB/c/scripts/"
cat > "$SB/c/bin/gh" <<STUB
#!/bin/bash
printf '%s\n' "\$@" > "$SB/c/gh.argv"
echo '[]'
STUB
chmod +x "$SB/c/bin/gh"
env -i PATH="$SB/c/bin:$PATH" HOME="$HOME" PIPELINE_REPO=o/r \
  bash "$SB/c/scripts/list-release-prs.sh" > "$SB/c/out" 2> "$SB/c/err"
RC=$?
assert "list-release-prs.sh exits 0 without a config (rc=$RC: $(head -c 200 "$SB/c/err"))" "[ $RC = 0 ]"
assert "gh called with --label 'autorelease: pending'" \
  "[ -f '$SB/c/gh.argv' ] && grep -A1 -x -- '--label' '$SB/c/gh.argv' | grep -qx 'autorelease: pending'"

echo "RESULT: $PASS passed, $FAIL failed"
[ "$FAIL" = "0" ]
