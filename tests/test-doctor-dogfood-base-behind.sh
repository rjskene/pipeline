#!/bin/bash
set -uo pipefail

# #1248: on a dogfood host the live plugin is the main checkout, and a campaign
# never moves that checkout. Doctor's `dogfood_base_behind` check must WARN when
# the checkout is behind origin/<base> as last fetched, PASS when it is not (or
# when the base was never fetched), and emit NO line on a consumer host or when
# another copy of the plugin is in use. It reads refs only: no fetch, no change.

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
DOCTOR="$REPO_ROOT/scripts/doctor.sh"

PASS=0
FAIL=0
pass_msg() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail_msg() { echo "  FAIL: $1"; echo "    got: $2"; FAIL=$((FAIL + 1)); }

unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE
unset PIPELINE_BASE_BRANCH PIPELINE_USE_LOCAL_PLUGIN PIPELINE_PROJECT_ROOT

TMP="$(cd "$(mktemp -d)" && pwd -P)"
trap 'rm -rf "$TMP"' EXIT

# Hermetic HOME, and stubs so that the doctor asks neither GitHub nor claude.
export HOME="$TMP/home"
export GIT_CONFIG_NOSYSTEM=1
CACHE="$HOME/.claude/plugins/cache"
mkdir -p "$CACHE/claude-pipeline-local/pipeline" "$TMP/bin"
cat > "$TMP/bin/gh" <<'SH'
#!/bin/bash
[ "${1:-}" = version ] && { echo "gh version 2.80.0 (2025-01-01)"; exit 0; }
exit 1
SH
printf '#!/bin/bash\nexit 1\n' > "$TMP/bin/claude"
chmod +x "$TMP/bin/gh" "$TMP/bin/claude"
export PATH="$TMP/bin:$PATH"

# One small repository is both the project and the plugin: three commits on one
# line. Its remote holds all three, so a fetch would move a ref set back below.
PROJ="$TMP/project"
git init -q "$PROJ"
g() { git -C "$PROJ" -c user.name=t -c user.email=t@example.invalid "$@"; }
g checkout -q -b staging
for n in 1 2 3; do
  g commit -q --allow-empty -m "commit $n"
done
C1="$(g rev-parse HEAD~2)"
C2="$(g rev-parse HEAD~1)"
C3="$(g rev-parse HEAD)"
git init -q --bare "$TMP/origin.git"
g remote add origin "$TMP/origin.git"
g push -q origin "$C3:refs/heads/staging" "$C3:refs/heads/develop"

LOCAL="$CACHE/claude-pipeline-local/pipeline/1.2.3"
PUB="$CACHE/claude-pipeline/pipeline/1.2.3"
SNAPSHOT="$CACHE/claude-pipeline-local/pipeline/1.2.4"
mkdir -p "$PUB" "$SNAPSHOT"
ln -s "$PROJ" "$LOCAL"

# write_installed <install path> — the list of installed plugins.
IPFILE="$TMP/installed_plugins.json"
write_installed() {
  cat > "$IPFILE" <<JSON
{"version": 2, "plugins": {"pipeline@claude-pipeline-local": [
  {"scope": "local", "projectPath": "$PROJ", "installPath": "$1", "version": "1.2.3"}
]}}
JSON
}
write_installed "$LOCAL"
echo '{"enabledPlugins":{"pipeline@claude-pipeline-local":true}}' > "$TMP/on.json"
echo '{"enabledPlugins":{"pipeline@claude-pipeline-local":false}}' > "$TMP/off.json"

# place <head> <origin/staging, or none> [base branch] — set the state of a case.
place() {
  g reset -q --hard "$1"
  if [ "$2" = none ]; then
    g update-ref -d refs/remotes/origin/staging
  else
    g update-ref refs/remotes/origin/staging "$2"
  fi
  {
    echo 'PIPELINE_REPO="owner/repo"'
    [ -n "${3:-}" ] && echo "PIPELINE_BASE_BRANCH=\"$3\""
  } > "$PROJ/pipeline.config"
}

# line [settings] [plugin root] — the check's line(s) from one doctor run.
line() {
  local out
  out="$(cd "$PROJ" && CLAUDE_PLUGIN_ROOT="${2:-$LOCAL}" \
    PIPELINE_INSTALLED_PLUGINS_FILE="$IPFILE" \
    PIPELINE_PROJECT_SETTINGS_FILE="$TMP/${1:-on}.json" \
    bash "$DOCTOR" 2>&1)"
  # A doctor that stopped early prints no line either: say so instead.
  case "$out" in
    *"=== Summary ==="*) grep -E '^CHECK: dogfood_base_behind ' <<<"$out" ;;
    *) echo "doctor did not finish: $out" ;;
  esac
}

# expect <name> <line> <part>... — one line that holds every part.
expect() {
  local name="$1" got="$2" part
  shift 2
  for part in "$@"; do
    if [ "$(grep -c . <<<"$got")" != 1 ] || [[ "$got" != *"$part"* ]]; then
      fail_msg "$name" "${got:-<no line>} (wanted: $part)"
      return
    fi
  done
  pass_msg "$name"
}

place "$C1" "$C3"
GOT="$(line)"
expect "two commits behind warns" "$GOT" \
  "status=warn" "pull when no campaign runs"
expect "the warning counts the commits and names the base" "$GOT" \
  "status=warn" " 2 commit(s) behind origin/staging as last fetched"
expect "the warning names the checkout and its commit" "$GOT" \
  "status=warn" "$PROJ" "$(g rev-parse --short "$C1")"

place "$C3" "$C3"
expect "level with the base passes" "$(line)" \
  "status=pass" "not behind origin/staging as last fetched"

place "$C3" "$C1"
expect "ahead of the base passes" "$(line)" \
  "status=pass" "not behind origin/staging as last fetched"

place "$C1" none
expect "a base that was never fetched is skipped as a pass" "$(line)" \
  "status=pass" "skipped" "origin/staging is not fetched"

# Level with origin/staging, one commit behind origin/develop.
place "$C1" "$C1" develop
g update-ref refs/remotes/origin/develop "$C2"
expect "another base branch is read and named" "$(line)" \
  "status=warn" " 1 commit(s) behind origin/develop as last fetched"

# The remote is one commit ahead of origin/staging: a fetch would show here.
place "$C1" "$C2"
state() { g for-each-ref; g rev-parse HEAD; g symbolic-ref HEAD; g status --porcelain; ls "$PROJ/.git"; }
BEFORE="$(state)"
line >/dev/null
AFTER="$(state)"
if [ "$BEFORE" = "$AFTER" ]; then
  pass_msg "the check changes no ref"
else
  fail_msg "the check changes no ref" "$(diff <(echo "$BEFORE") <(echo "$AFTER") | tr '\n' ' ')"
fi

place "$C1" "$C3"
GOT="$(line off)"
if [ -z "$GOT" ]; then
  pass_msg "a consumer host gets no line"
else
  fail_msg "a consumer host gets no line" "$GOT"
fi

# The published copy, then a local install that is a copied folder and no
# checkout: neither is the live plugin.
GOT="$(line on "$PUB")"
write_installed "$SNAPSHOT"
GOT="$GOT$(line on "$SNAPSHOT")"
if [ -z "$GOT" ]; then
  pass_msg "no line when the live plugin is not the one in use"
else
  fail_msg "no line when the live plugin is not the one in use" "$GOT"
fi

echo "RESULT: $PASS passed, $FAIL failed"
[ "$FAIL" = "0" ]
