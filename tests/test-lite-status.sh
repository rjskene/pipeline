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

# ----- (a) assembled render-status-table.sh from a lite-only config -----
echo "(a) plugins/lite render-status-table.sh"
FX="$SB/a"; mkdir -p "$FX"
cat > "$FX/pipeline.config" <<'CFG'
PIPELINE_REPO=o/r
PIPELINE_BASE_BRANCH=main
PIPELINE_WORKTREE_PREFIX=wt
CFG
cat > "$FX/issues.json" <<'JSON'
[
  {"number":1,"title":"epic(x): rollout","labels":[{"name":"tracker"}],"body":"## Rollout sequence\n- [ ] **#2 — a**\n","updatedAt":"2026-01-01T00:00:00Z"},
  {"number":2,"title":"feat(x): a","labels":[],"body":"blocked by #3","updatedAt":"2026-01-01T00:00:00Z"},
  {"number":3,"title":"fix(y): parked","labels":[{"name":"later"}],"body":"","updatedAt":"2026-01-01T00:00:00Z"},
  {"number":4,"title":"feat(z): next thing","labels":[{"name":"next"}],"body":"","updatedAt":"2026-01-01T00:00:00Z"},
  {"number":5,"title":"chore(w): hidden","labels":[{"name":"excluded"}],"body":"","updatedAt":"2026-01-01T00:00:00Z"},
  {"number":6,"title":"epic(v): done","labels":[{"name":"tracker"}],"body":"## Rollout sequence\n- [x] **#99 — gone**\n","updatedAt":"2026-01-01T00:00:00Z"}
]
JSON
cat > "$FX/trackers.json" <<'JSON'
{"1":"## Rollout sequence\n- [ ] **#2 — a**\n","6":"## Rollout sequence\n- [x] **#99 — gone**\n"}
JSON
RENDER="$LITE/scripts/render-status-table.sh"
assert "plugins/lite/scripts/render-status-table.sh is assembled" "[ -f '$RENDER' ]"
OUT=$(cd "$FX" && env -i PATH="$PATH" HOME="$HOME" CLAUDE_PLUGIN_ROOT="$LITE" PIPELINE_PROJECT_ROOT="$FX" \
  bash "$RENDER" --issues "$FX/issues.json" --trackers "$FX/trackers.json" --today 2026-01-01 2>&1); RC=$?
printf '%s\n' "$OUT" > "$SB/a.out"
assert "renderer exits 0 (rc=$RC)" "[ $RC = 0 ]"
assert "#2 renders as a ready child of tracker #1" \
  "_gq=\"\$(awk '/#1 — epic\\(x\\)/{t=1;next} t&&/^    [^ ]/{t=0} t' '$SB/a.out')\" && grep -qF '#2 — feat(x): a  (ready)' <<<\"\$_gq\""
assert "#3 renders with the default later stage" "grep -qF '#3 — fix(y): parked  (later)' '$SB/a.out'"
assert "NOTES row routes #4 to next (NEXT_* default)" "grep -qF ' #4 | next |' '$SB/a.out'"
assert "NOTES row uses the lite config base for #2" "grep -qF ' #2 | main | B | #3 |' '$SB/a.out'"
assert "excluded #5 is dropped" "! grep -qE '#5([^0-9]|\$)' '$SB/a.out'"
assert "tracker #6 shows the all-children-closed placeholder" \
  "_gq=\"\$(awk '/#6 — epic\\(v\\)/{getline; print; exit}' '$SB/a.out')\" && grep -qF 'all children closed' <<<\"\$_gq\""

# ----- (b) assembled filter-issues-by-label.sh: repeated --label is a union -----
echo "(b) plugins/lite filter-issues-by-label.sh"
FILTER="$LITE/scripts/filter-issues-by-label.sh"
assert "plugins/lite/scripts/filter-issues-by-label.sh is assembled" "[ -f '$FILTER' ]"
NUMS=$(env -i PATH="$PATH" HOME="$HOME" CLAUDE_PLUGIN_ROOT="$LITE" \
  bash "$FILTER" --issues "$FX/issues.json" --label later --label next 2>/dev/null | jq -r '[.[].number] | sort | map(tostring) | join(",")')
assert "--label later --label next returns #3 and #4 (got '$NUMS')" "[ '$NUMS' = '3,4' ]"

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
  "[ -f '$SB/c/gh.argv' ] && _gq=\"\$(grep -A1 -x -- '--label' '$SB/c/gh.argv')\" && grep -qx 'autorelease: pending' <<<\"\$_gq\""

# ----- (d) the lite status skill: read-only + lite-namespaced -----
echo "(d) plugins/lite/skills/status/SKILL.md"
SKILL="$LITE/skills/status/SKILL.md"
assert "lite status skill exists" "[ -f '$SKILL' ]"
if [ -f "$SKILL" ]; then
  FM=$(awk 'NR==1&&/^---$/{f=1;next} f&&/^---$/{exit} f' "$SKILL")
  assert "frontmatter name: status" "grep -qx 'name: status' <<<\"\$FM\""
  assert "allowed-tools carries neither Write nor Edit" \
    "grep -q '^allowed-tools:' <<<\"\$FM\" && ! { _gq=\"\$(printf '%s\n' \"\$FM\" | grep '^allowed-tools:')\" && grep -qE 'Write|Edit' <<<\"\$_gq\"; }"
  for needle in '/pipeline-lite:status' '--table' '--label' 'filter-issues-by-label.sh' \
                'render-status-table.sh' 'auto-close-trackers.sh' 'ready to close'; do
    assert "skill names '$needle'" "grep -qF -- '$needle' '$SKILL'"
  done
  for banned in '/pipeline:' '--apply' 'git pull' 'sync-worktrees' 'prune-logs' 'usage-surface' \
                'usage-gate' '--keep-trees' '--analyze' '_resolve-plugin-root' '.claude/settings.json'; do
    assert "skill never names '$banned'" "! grep -qF -- '$banned' '$SKILL'"
  done
  assert "skill names no consumer .claude/{skills,hooks,scripts,agents}" \
    "! grep -qE '\\.claude/(skills|hooks|scripts|agents)' '$SKILL'"
fi
assert "ASSEMBLY include map carries skills/status/SKILL.md=lite-src/status/SKILL.md.tmpl" \
  "_gq=\"\$(sed -nE 's/^  \"([^|]+)\\|([^|]+)\\|include\"\$/\\2=\\1/p' '$REPO_ROOT/scripts/build-lite-plugin.sh')\" && grep -qx 'skills/status/SKILL.md=lite-src/status/SKILL.md.tmpl' <<<\"\$_gq\""

echo "RESULT: $PASS passed, $FAIL failed"
[ "$FAIL" = "0" ]
