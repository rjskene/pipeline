#!/bin/bash
set -uo pipefail

# #1267: no dispatched agent and no subsession writes the live pipeline.config.
# The first part runs scripts/check-config-untouched.sh, which sees a write that
# git cannot see (the file is ignored). The second part holds the texts that
# tell each reader the rule. Every config read here is written here, in a temp
# folder.

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
HELPER="$REPO_ROOT/scripts/check-config-untouched.sh"

PASS=0
FAIL=0
pass_msg() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail_msg() { echo "  FAIL: $1"; echo "    got: $2"; FAIL=$((FAIL + 1)); }
# is <name> <got> <wanted>
is() { if [ "$2" = "$3" ]; then pass_msg "$1"; else fail_msg "$1" "$2 (wanted: $3)"; fi; }

unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

DIR="$TMP/main"
CFG="$DIR/pipeline.config"
SNAP="$TMP/snaps/7-single.config"
mkdir -p "$DIR"
fresh() { printf 'PIPELINE_REPO="owner/repo"\nPIPELINE_BASE_BRANCH="staging"\n' > "$CFG"; }
snapshot() { bash "$HELPER" snapshot "$DIR" "$SNAP" 2>&1; }
check() { bash "$HELPER" check "$DIR" "$SNAP" "$@" 2>&1; }

# --- the helper -----------------------------------------------------------
fresh
OUT="$(snapshot)"
GOT="$OUT|$(cmp "$CFG" "$SNAP" 2>&1)|$(ls -l "$SNAP" 2>/dev/null | cut -c1-10)"
is "a snapshot of a config that is there" "$GOT" \
  "CONFIG=captured DIR=$DIR STATE=present||-rw-------"

is "an untouched config is ok" "$(check)" "CONFIG=ok DIR=$DIR"

touch -t 203801010000 "$CFG"
is "the same bytes with another time stamp are ok" "$(check)" "CONFIG=ok DIR=$DIR"

sed -i 's/staging/trunk/' "$CFG"
OUT="$(check --issue 7)"
is "a changed value is found, with the issue" "$(head -n 1 <<<"$OUT")" \
  "CONFIG=changed DIR=$DIR ISSUE=7 KIND=edited"
is "the changed line is printed before and now" "$(sed 1d <<<"$OUT")" \
  '< PIPELINE_BASE_BRANCH="staging"
> PIPELINE_BASE_BRANCH="trunk"'
case "$OUT" in
  *PIPELINE_REPO*) fail_msg "a line that did not change is not printed" "$OUT" ;;
  *PIPELINE_BASE_BRANCH*) pass_msg "a line that did not change is not printed" ;;
  *) fail_msg "a line that did not change is not printed" "no line at all: $OUT" ;;
esac

fresh
snapshot >/dev/null
echo 'EXTRA_KEY="1"' >> "$CFG"
is "an added key is a change too" "$(check)" \
  "CONFIG=changed DIR=$DIR KIND=edited
> EXTRA_KEY=\"1\""

rm "$CFG"
is "a removed config is found" "$(check)" "CONFIG=changed DIR=$DIR KIND=removed"

OUT="$(snapshot)"
GOT="$OUT|$([ -e "$SNAP.absent" ] && echo marked)|$([ -e "$SNAP" ] && echo copy)"
is "a snapshot of a config that is not there" "$GOT" \
  "CONFIG=captured DIR=$DIR STATE=absent|marked|"

is "still not there is ok" "$(check)" "CONFIG=ok DIR=$DIR"

echo 'EXTRA_KEY="1"' > "$CFG"
is "a config made by an agent is found" "$(check --issue 7)" \
  "CONFIG=changed DIR=$DIR ISSUE=7 KIND=created
> EXTRA_KEY=\"1\""

snapshot >/dev/null
is "a second snapshot replaces the first" "$(check)" "CONFIG=ok DIR=$DIR"

OUT="$(bash "$HELPER" check "$DIR" "$TMP/snaps/none.config" 2>&1)"
is "a check without a snapshot is an error, not ok" "$OUT|$?" \
  "CONFIG=error DIR=$DIR REASON=missing-snapshot|0"

# usage_error <name> <args>... — exit code 2, a usage line, no verdict.
usage_error() {
  local name="$1" out rc
  shift
  out="$(bash "$HELPER" "$@" 2>&1)"
  rc=$?
  if [ "$rc" = 2 ] && [[ "$out" == *Usage:* ]] && [[ "$out" != *CONFIG=* ]]; then
    pass_msg "$name"
  else
    fail_msg "$name" "rc=$rc $out"
  fi
}
usage_error "an unknown option is a usage error" check "$DIR" "$SNAP" --since x
usage_error "there is no mode that writes the config" restore "$DIR" "$SNAP"

REPO="$TMP/repo"
git init -q "$REPO"
echo '/pipeline.config' > "$REPO/.gitignore"
git -C "$REPO" add .gitignore
git -C "$REPO" -c user.name=t -c user.email=t@example.invalid commit -q -m init
echo 'EXTRA_KEY="1"' > "$REPO/pipeline.config"
bash "$HELPER" snapshot "$REPO" "$SNAP" >/dev/null 2>&1
echo 'EXTRA_KEY="2"' > "$REPO/pipeline.config"
OUT="$(bash "$HELPER" check "$REPO" "$SNAP" 2>&1)"
is "a write that git status does not show is found" \
  "$(git -C "$REPO" status --porcelain)|$(head -n 1 <<<"$OUT")" \
  "|CONFIG=changed DIR=$REPO KIND=edited"
is "the helper leaves the config as the agent left it" \
  "$(cat "$REPO/pipeline.config")" 'EXTRA_KEY="2"'

# --- the texts ------------------------------------------------------------
# flat <file> — the file on one line, so that a line break splits no phrase.
flat() { tr -s '[:space:]' ' ' < "$REPO_ROOT/$1"; }
# has <name> <text> <phrase>... — every phrase is in the text.
has() {
  local name="$1" text="$2" p
  shift 2
  for p in "$@"; do
    if [[ "$text" != *"$p"* ]]; then
      fail_msg "$name" "not there: $p"
      return
    fi
  done
  pass_msg "$name"
}
NEED='`CONFIG-NEED: <KEY>=<value> | <why>`'
EDIT='`CONFIG-EDIT: <KEY> | <why>`'
HEAD='## Live config (Step 6)'
REF=skills/fullsend/references/post-dispatch-verification.md

for f in agents/tdd-implementer.md skills/execute-issue-plan/SKILL.md; do
  has "$f forbids the write and names the report line" "$(flat "$f")" \
    "Never write the main checkout's \`pipeline.config\`" "report $NEED"
done
has "agents/stage-reader.md keeps its writes in the scratch folder" \
  "$(flat agents/stage-reader.md)" \
  'Write only drafts and fixtures under `.claude/scratch/`'

SEC="$(awk -v h="$HEAD" '$0 == h { p = 1; next } /^## / { p = 0 } p' "$REPO_ROOT/$REF" | tr -s '[:space:]' ' ')"
CALL='bash "${CLAUDE_PLUGIN_ROOT}/scripts/check-config-untouched.sh"'
FILE='"${TMPDIR:-/tmp}/pipeline-clean-main/<N>-<role>.config"'
has "the orchestrator takes the snapshot and checks it" "$SEC" \
  "$CALL snapshot \"\$MAIN_REPO\" $FILE" "$CALL check \"\$MAIN_REPO\" $FILE --issue <N>"
has "the orchestrator never restores and never edits headless" "$SEC" \
  "Never restore the file yourself" '`PIPELINE_HEADLESS=true`: never edit'
has "the orchestrator names its own edit" "$SEC" "$NEED" "$EDIT"

SENT="$(grep -F '**Per-dispatch clean-main attribution**' "$REPO_ROOT/skills/fullsend/SKILL.md")"
if [ -n "$SEC" ]; then
  has "the skill sends the orchestrator to the new section" "$SENT" \
    '`references/post-dispatch-verification.md`' ' and **Live config**'
else
  fail_msg "the skill sends the orchestrator to the new section" "no section '$HEAD' in $REF"
fi

# Item 2 of "Configuration conventions".
RULE="$(awk '/^## Configuration conventions/ { s = 1; next } /^## / { s = 0 } s && /^2\. / { p = 1 } s && p && /^$/ { p = 0 } p' "$REPO_ROOT/CLAUDE.md" | tr -s '[:space:]' ' ')"
ONE="to that key only"
if [[ "$SEC$RULE" == *"fix config"* ]]; then
  fail_msg "the edit is of the one key that was asked for" "'fix config' is named beside the edit"
elif [[ "$SEC" != *"$ONE"*"$EDIT"* ]]; then
  fail_msg "the edit is of the one key that was asked for" "$REF: ${SEC:-<no section>}"
else
  has "the edit is of the one key that was asked for" "$RULE" "$ONE" "$EDIT"
fi
has "CLAUDE.md says who changes the live config" "$RULE" \
  "by the operator or by the session that leads the work (the orchestrator, the lead), never by a dispatched agent or a subsession" "$NEED"
if [ -n "$RULE" ] && [[ "$RULE" != *"patched by hand"* ]]; then
  pass_msg "CLAUDE.md no longer says only that it is patched by hand"
else
  fail_msg "CLAUDE.md no longer says only that it is patched by hand" "${RULE:-<no item 2>}"
fi

DEV="$(flat docs/dev-structure.md)"
has "the session lane says the same" "$DEV" \
  "**The live \`pipeline.config\`** of the main checkout is changed by the owner or by the lead, never by a subsession or a slice." \
  "reports $NEED to the lead" "$ONE"
has "the session lane names the exception to the lead's row" "$DEV" \
  "This is the one exception to the lead's row in the table of roles, to the line on answering a session's question in the table of what the lead does not decide, and to the rule on a question"

echo "RESULT: $PASS passed, $FAIL failed"
[ "$FAIL" = "0" ]
