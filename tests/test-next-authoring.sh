#!/bin/bash
# test-next-authoring — how pipeline-next writes issues (WP3): the body validator and the
# template, and the skills create-issues, repro and consolidate with the repro agent.
# A skill's commands are tested by running the fences of the skill file itself, their
# placeholders filled in, against a stubbed `gh`. The cases are in
# tests/fixtures/next-wp3/cases-*.sh; each builds what it needs under $T.
set -uo pipefail
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
NEXT="$REPO_ROOT/plugins/next"
FIX="$REPO_ROOT/tests/fixtures/next-wp3"
source "$REPO_ROOT/tests/_lib/next-assert.sh"
source "$REPO_ROOT/tests/_lib/next-repo.sh"
source "$REPO_ROOT/tests/_lib/next-gh.sh"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
unset CLAUDE_PLUGIN_ROOT CLAUDE_PROJECT_DIR

# fence <skill> <text>: the skill's one bash fence that holds <text>, without the
# indentation of a list. Fails when there is none, or more than one.
fence() {
  awk -v want="$2" '
    /^ *```bash$/ { on = 1; indent = index($0, "`") - 1; block = ""; next }
    on && /^ *```$/ { on = 0; if (index(block, want)) { n++; found = block }; next }
    on { block = block substr($0, indent + 1) "\n" }
    END { printf "%s", found; exit n != 1 }' "$NEXT/skills/$1/SKILL.md"
}
# fill <text> [<placeholder> <value>]...: the text with each placeholder replaced.
fill() {
  local text="$1"; shift
  while [ $# -gt 0 ]; do text="${text//"$1"/"$2"}"; shift 2; done
  printf '%s' "$text"
}
# skill_case <name>: a fresh project in $D and $P whose config names acme/demo, with a
# `gh` stub, and the plugin copied to $PLUG so that a stub can stand beside its scripts.
skill_case() {
  D="$T/$1"; P="$D/project"; PLUG="$D/plugin with space"
  next_repo "$D"; next_gh_stub "$D"; mkdir -p "$D/tmp"
  cp -a "$NEXT" "$PLUG"
  printf 'PIPELINE_REPO="acme/demo"\nPIPELINE_BASE_BRANCH="staging"\n' > "$P/pipeline.config"
}
# skill_run <commands>: run them in $P as the Bash tool does: the harness has put the
# plugin's path in place of ${CLAUDE_PLUGIN_ROOT}, which the environment does not have.
# The output is in $OUT, the exit code in $RC. Temp files stay in $D/tmp.
skill_run() {
  OUT="$(cd "${RUN_IN:-$P}" && env $(compgen -e | sed -n 's/^\(PIPELINE_.*\)$/-u \1/p') TMPDIR="$D/tmp" \
    PATH="$D/bin:$PATH" bash -c "$(fill "$1" '${CLAUDE_PLUGIN_ROOT}' "$PLUG")" 2>&1 </dev/null)"; RC=$?
}
# writes: the logged gh calls that change something on GitHub.
writes() { grep -E '^(issue (create|edit|close|comment)|label|api .*(-X|--method))' "$D/gh.log"; }
# sent_body <gh.log line>: the body file that call named.
sent_body() { cat "$(sed -E 's/.*--body-file ([^ ]+).*/\1/' <<<"$1")"; }
# front <file> <key>: the value of a frontmatter key, a list on the lines below included.
front() {
  awk -v key="$2:" 'NR > 1 && $0 == "---" { exit }
    index($0, key) == 1 { on = 1; print substr($0, length(key) + 2); next }
    /^[^[:space:]#-]/ { on = 0 } on' "$1"
}

for part in body create-issues repro consolidate; do
  next_has "$FIX/cases-$part.sh" && source "$FIX/cases-$part.sh"
done
next_done
