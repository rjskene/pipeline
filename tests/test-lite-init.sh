#!/bin/bash
# Tests for plugins/lite/scripts/lite-init.sh — the backing script for
# /pipeline-lite:init (#1629): sets a repo up to the consumer-repo contract
# (docs/consumer-contract.md) without the pipeline automation.
#
# Harness: temp git repo + PATH-sandbox stateful `gh` shim that logs every call
# (pattern: tests/test-init-script.sh make_gh_shim). Remote branches and labels
# live in $STATE files, so a POST/label create is visible to the next call.
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
LITE_DIR="$REPO_ROOT/plugins/lite"
HELPER="$LITE_DIR/scripts/lite-init.sh"
LABELS_PSV="$REPO_ROOT/shared/consumer-contract/labels.psv"
TEMPLATE="$LITE_DIR/templates/claude-md-conventions.md"
CONTRACT_DOC="$REPO_ROOT/docs/consumer-contract.md"

PASS=0
FAIL=0
pass_msg() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail_msg() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

if [ ! -f "$HELPER" ]; then
  echo "  FAIL: $HELPER does not exist"
  echo "RESULT: 0 passed, 1 failed"
  exit 1
fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/bin"

GITIGNORE_ENTRIES=(pipeline.config .claude/worktrees/ .claude/scratch/ .claude/logs/)

cat > "$TMP/bin/gh" <<'GH'
#!/bin/bash
printf '%s\n' "$*" >> "$SHIM_LOG"
ALL="$*"
case "$ALL" in
  "repo view"*) echo "testowner/testrepo"; exit 0 ;;
  "api -X POST repos/testowner/testrepo/git/refs"*)
    ref=""
    for a in "$@"; do case "$a" in ref=refs/heads/*) ref="${a#ref=refs/heads/}" ;; esac; done
    echo "$ref" >> "$STATE/branches"
    echo "{\"ref\":\"refs/heads/$ref\"}"; exit 0 ;;
  "api repos/testowner/testrepo/git/ref/heads/"*)
    b="${2#repos/testowner/testrepo/git/ref/heads/}"
    if grep -qx "$b" "$STATE/branches" 2>/dev/null; then echo "sha-$b"; exit 0; fi
    echo "gh: Not Found (HTTP 404)" >&2; exit 1 ;;
  "label create"*)
    grep -qx "$3" "$STATE/labels" 2>/dev/null || echo "$3" >> "$STATE/labels"
    exit 0 ;;
  "label list"*) cat "$STATE/labels" 2>/dev/null; exit 0 ;;
  *) exit 0 ;;
esac
GH
chmod +x "$TMP/bin/gh"

# new_fx <name> [remote-branch...] — fresh git repo + shim state. Echoes path.
new_fx() {
  local fx="$TMP/$1"; shift
  rm -rf "$fx"; mkdir -p "$fx/repo" "$fx/state"
  git -C "$fx/repo" init -q
  : > "$fx/state/branches"; : > "$fx/state/labels"; : > "$fx/shim.log"
  local b; for b in "$@"; do echo "$b" >> "$fx/state/branches"; done
  echo "$fx"
}

# run_lite <fx> [args...] — runs from inside the fixture repo; out/rc captured.
run_lite() {
  local fx="$1"; shift
  ( cd "$fx/repo" && env -u PIPELINE_LABELS_EXCLUDED -u PIPELINE_LABELS_LATER \
      -u PIPELINE_LABELS_HUMAN -u PIPELINE_LABELS_BRAINSTORM -u PIPELINE_NEXT_LABEL \
      PATH="$TMP/bin:$PATH" SHIM_LOG="$fx/shim.log" STATE="$fx/state" \
      bash "$HELPER" "$@" ) > "$fx/out" 2>&1
  echo "$?" > "$fx/rc"
}

posts() { grep -c '^api -X POST' "$1/shim.log" 2>/dev/null || true; }
show() { sed 's/^/    /' "$1/out"; }

# ---------------------------------------------------------------------------
echo "Case 1: base branch missing on remote, main present => one ref POST from main's sha"
FX=$(new_fx c1 main)
run_lite "$FX"
[ "$(cat "$FX/rc")" = "0" ] && pass_msg "1: exit 0" || { fail_msg "1: exit $(cat "$FX/rc")"; show "$FX"; }
[ "$(posts "$FX")" = "1" ] && pass_msg "1: exactly one POST" || fail_msg "1: $(posts "$FX") POSTs"
_gq="$(grep -E '^api -X POST repos/testowner/testrepo/git/refs .*ref=refs/heads/staging' "$FX/shim.log")" && grep -q 'sha=sha-main' <<<"$_gq" \
  && pass_msg "1: POST creates refs/heads/staging at main's sha" \
  || { fail_msg "1: wrong POST"; sed 's/^/    /' "$FX/shim.log"; }
grep -q '^LITE: branches status=created' "$FX/out" && pass_msg "1: LITE: branches status=created" || { fail_msg "1: no created line"; show "$FX"; }

echo "Case 2: --base dev uses dev"
FX=$(new_fx c2 main)
run_lite "$FX" --base dev
_gq="$(grep -E '^api -X POST .*ref=refs/heads/dev' "$FX/shim.log")" && grep -q 'sha=sha-main' <<<"$_gq" \
  && pass_msg "2: POST creates refs/heads/dev" || { fail_msg "2: no dev POST"; sed 's/^/    /' "$FX/shim.log"; }
grep -q 'ref=refs/heads/staging' "$FX/shim.log" && fail_msg "2: staging POSTed despite --base dev" || pass_msg "2: no staging POST"
grep -qx 'PIPELINE_BASE_BRANCH="dev"' "$FX/repo/pipeline.config" && pass_msg "2: config records base dev" || fail_msg "2: config base not dev"

echo "Case 3: base already present => no POST"
FX=$(new_fx c3 main staging)
run_lite "$FX"
[ "$(posts "$FX")" = "0" ] && pass_msg "3: no POST" || fail_msg "3: $(posts "$FX") POSTs"
grep -q '^LITE: branches status=ok' "$FX/out" && pass_msg "3: LITE: branches status=ok" || { fail_msg "3: no ok line"; show "$FX"; }

echo "Case 4: main missing => fail, non-zero, no POST"
FX=$(new_fx c4)
run_lite "$FX"
[ "$(cat "$FX/rc")" != "0" ] && pass_msg "4: non-zero exit" || fail_msg "4: exit 0"
grep -q '^LITE: branches status=fail' "$FX/out" && pass_msg "4: LITE: branches status=fail" || { fail_msg "4: no fail line"; show "$FX"; }
[ "$(posts "$FX")" = "0" ] && pass_msg "4: no POST" || fail_msg "4: POSTed"

echo "Case 5: --base main => no creation"
FX=$(new_fx c5 main)
run_lite "$FX" --base main
[ "$(posts "$FX")" = "0" ] && pass_msg "5: no POST" || fail_msg "5: POSTed"
grep -q '^LITE: branches status=skip' "$FX/out" && pass_msg "5: LITE: branches status=skip" || { fail_msg "5: no skip line"; show "$FX"; }

# ---------------------------------------------------------------------------
echo "Case 6: labels, gitignore, config, CLAUDE.md on a fresh repo"
FX=$(new_fx c6 main)
printf 'node_modules/\n*.log' > "$FX/repo/.gitignore"
run_lite "$FX"
want=$(grep -vE '^(#|$)' "$LABELS_PSV" | wc -l | tr -d ' ')
got=$(grep -c '^label create .* --force' "$FX/shim.log" || true)
[ "$got" = "$want" ] && pass_msg "6: one label create --force per contract label ($want)" || fail_msg "6: $got label creates (want $want)"
while IFS='|' read -r key def _c _d; do
  case "$key" in ''|'#'*) continue ;; esac
  grep -q "^label create $def --repo testowner/testrepo " "$FX/shim.log" || { fail_msg "6: label $def not created"; continue; }
done < "$LABELS_PSV"
grep -q '^LITE: labels status=ok' "$FX/out" && pass_msg "6: LITE: labels status=ok" || { fail_msg "6: no labels ok"; show "$FX"; }

head -2 "$FX/repo/.gitignore" | cmp -s - <(printf 'node_modules/\n*.log\n') && pass_msg "6: existing .gitignore lines preserved" || fail_msg "6: .gitignore prefix changed"
for e in "${GITIGNORE_ENTRIES[@]}"; do
  [ "$(grep -cxF "$e" "$FX/repo/.gitignore")" = "1" ] && pass_msg "6: .gitignore has $e once" || fail_msg "6: .gitignore $e count != 1"
done
[ "$(wc -l < "$FX/repo/.gitignore" | tr -d ' ')" = "6" ] && pass_msg "6: .gitignore gained exactly 4 lines" || fail_msg "6: .gitignore: $(cat "$FX/repo/.gitignore")"

expected_cfg='# pipeline.config — generated by /pipeline-lite:init. Host-specific; gitignored.
# Upgrade to the full pipeline with /pipeline:init (it treats this file as a seed).

PIPELINE_REPO="testowner/testrepo"
PIPELINE_BASE_BRANCH="staging"
PIPELINE_WORKTREE_PREFIX="wt"'
[ "$(cat "$FX/repo/pipeline.config")" = "$expected_cfg" ] && pass_msg "6: pipeline.config holds exactly the three keys under the lite header" \
  || { fail_msg "6: pipeline.config content"; sed 's/^/    /' "$FX/repo/pipeline.config"; }
grep -q '^LITE: config status=created' "$FX/out" && pass_msg "6: LITE: config status=created" || fail_msg "6: no config created line"

grep -qx '<!-- pipeline-lite:conventions BEGIN -->' "$FX/repo/CLAUDE.md" && grep -qx '<!-- pipeline-lite:conventions END -->' "$FX/repo/CLAUDE.md" \
  && pass_msg "6: CLAUDE.md created with the fenced block" || fail_msg "6: CLAUDE.md block missing"
sed -n '/^<!-- pipeline-lite:conventions BEGIN -->$/,/^<!-- pipeline-lite:conventions END -->$/p' "$FX/repo/CLAUDE.md" | sed '1d;$d' \
  | cmp -s - "$TEMPLATE" && pass_msg "6: block body equals the shipped template" || fail_msg "6: block body != template"
for p in branches config gitignore labels claude_md; do
  grep -qE "^LITE: $p status=(ok|created|skip|fail) detail=" "$FX/out" && pass_msg "6: LITE: $p line shape" || fail_msg "6: no LITE: $p line"
done

echo "Case 7: existing pipeline.config never clobbered; missing keys appended"
FX=$(new_fx c7 main staging)
printf '# my config\nPIPELINE_REPO="keep/me"\nPIPELINE_TEST_CMD="make test"\n' > "$FX/repo/pipeline.config"
run_lite "$FX"
expected='# my config
PIPELINE_REPO="keep/me"
PIPELINE_TEST_CMD="make test"
PIPELINE_BASE_BRANCH="staging"
PIPELINE_WORKTREE_PREFIX="wt"'
[ "$(cat "$FX/repo/pipeline.config")" = "$expected" ] && pass_msg "7: prior content kept, only missing keys appended" \
  || { fail_msg "7: config"; sed 's/^/    /' "$FX/repo/pipeline.config"; }

echo "Case 8: existing CLAUDE.md preserved, block appended once"
FX=$(new_fx c8 main staging)
printf '# Project\n\nOwn rules.\n' > "$FX/repo/CLAUDE.md"
run_lite "$FX"
head -3 "$FX/repo/CLAUDE.md" | cmp -s - <(printf '# Project\n\nOwn rules.\n') && pass_msg "8: prior CLAUDE.md content preserved" || fail_msg "8: prior content changed"
[ "$(grep -cx '<!-- pipeline-lite:conventions BEGIN -->' "$FX/repo/CLAUDE.md")" = "1" ] && pass_msg "8: block appended once" || fail_msg "8: block count wrong"

echo "Case 9: second run is byte-identical"
FX=$(new_fx c9 main)
printf '# Project\n' > "$FX/repo/CLAUDE.md"
run_lite "$FX"
before=$(cd "$FX/repo" && sha256sum .gitignore pipeline.config CLAUDE.md)
: > "$FX/shim.log"
run_lite "$FX"
after=$(cd "$FX/repo" && sha256sum .gitignore pipeline.config CLAUDE.md)
[ "$before" = "$after" ] && pass_msg "9: .gitignore, pipeline.config, CLAUDE.md unchanged on re-run" || { fail_msg "9: files changed"; diff <(echo "$before") <(echo "$after") | sed 's/^/    /'; }
[ "$(posts "$FX")" = "0" ] && pass_msg "9: re-run makes no ref POST" || fail_msg "9: re-run POSTed"
[ "$(cat "$FX/rc")" = "0" ] && pass_msg "9: re-run exit 0" || { fail_msg "9: re-run exit $(cat "$FX/rc")"; show "$FX"; }

echo "Case 10: never destructive"
if grep -qE -- '-X DELETE|PATCH|force=true|git push' "$TMP"/c*/shim.log; then
  fail_msg "10: destructive call logged"; cat "$TMP"/c*/shim.log | grep -E -- '-X DELETE|PATCH|force=true|git push' | sed 's/^/    /'
else
  pass_msg "10: no DELETE / PATCH / force=true / git push in any shim log"
fi
grep -qE 'git +push|-X +(DELETE|PATCH)' "$HELPER" && fail_msg "10: script source contains a push/DELETE/PATCH" || pass_msg "10: script source has no push/DELETE/PATCH"

echo "Case 11: a drifted block is refreshed from the template, surroundings kept"
FX=$(new_fx c11 main staging)
printf '# Top\n\n<!-- pipeline-lite:conventions BEGIN -->\nstale\n<!-- pipeline-lite:conventions END -->\n\n# Bottom\n' > "$FX/repo/CLAUDE.md"
run_lite "$FX"
sed -n '/^<!-- pipeline-lite:conventions BEGIN -->$/,/^<!-- pipeline-lite:conventions END -->$/p' "$FX/repo/CLAUDE.md" | sed '1d;$d' \
  | cmp -s - "$TEMPLATE" && pass_msg "11: block body replaced with the template" || fail_msg "11: block not refreshed"
head -2 "$FX/repo/CLAUDE.md" | cmp -s - <(printf '# Top\n\n') && [ "$(tail -1 "$FX/repo/CLAUDE.md")" = "# Bottom" ] \
  && pass_msg "11: content around the block preserved" || fail_msg "11: surroundings changed"
grep -qx stale "$FX/repo/CLAUDE.md" && fail_msg "11: stale body survived" || pass_msg "11: stale body gone"

# ---------------------------------------------------------------------------
# --check drift mode (Task 5).
# ---------------------------------------------------------------------------
CHECKS=(base_branch release_branch labels_exist gitignore_entries config_keys conventions_snippet)
writes() { grep -cE '^label create|-X POST' "$1/shim.log" || true; }
snap() { (cd "$1/repo" && sha256sum .gitignore pipeline.config CLAUDE.md 2>/dev/null); }

echo "Case 12: --check after setup => every CHECK passes, exit 0, zero writes"
FX=$(new_fx c12 main)
run_lite "$FX"
: > "$FX/shim.log"
before=$(snap "$FX")
run_lite "$FX" --check
[ "$(cat "$FX/rc")" = "0" ] && pass_msg "12: --check exit 0" || { fail_msg "12: --check exit $(cat "$FX/rc")"; show "$FX"; }
for c in "${CHECKS[@]}"; do
  grep -qE "^CHECK: $c status=pass detail=" "$FX/out" && pass_msg "12: CHECK: $c status=pass" || { fail_msg "12: $c not pass"; show "$FX"; }
done
grep -q '^LITE:' "$FX/out" && fail_msg "12: --check ran setup phases" || pass_msg "12: --check runs no setup phase"
[ "$(writes "$FX")" = "0" ] && pass_msg "12: --check makes zero write calls" || fail_msg "12: --check wrote"
[ "$before" = "$(snap "$FX")" ] && pass_msg "12: --check leaves files byte-identical" || fail_msg "12: --check changed files"

echo "Case 13: drift => matching status=fail lines, exit 1, still zero writes"
sed -i '/^manual-merge$/d' "$FX/state/labels"
sed -i '/^\.claude\/scratch\/$/d' "$FX/repo/.gitignore"
sed -i '/^<!-- pipeline-lite:conventions BEGIN -->$/,/^<!-- pipeline-lite:conventions END -->$/d' "$FX/repo/CLAUDE.md"
sed -i '/^staging$/d' "$FX/state/branches"
: > "$FX/shim.log"
before=$(snap "$FX")
run_lite "$FX" --check
[ "$(cat "$FX/rc")" = "1" ] && pass_msg "13: --check exit 1 on drift" || { fail_msg "13: exit $(cat "$FX/rc")"; show "$FX"; }
grep -qE '^CHECK: base_branch status=fail detail=.*staging' "$FX/out" && pass_msg "13: base_branch fail" || fail_msg "13: base_branch not fail"
grep -qE '^CHECK: labels_exist status=fail detail=.*manual-merge' "$FX/out" && pass_msg "13: labels_exist fail names manual-merge" || fail_msg "13: labels_exist not fail"
grep -qE '^CHECK: gitignore_entries status=fail detail=.*\.claude/scratch/' "$FX/out" && pass_msg "13: gitignore_entries fail names .claude/scratch/" || fail_msg "13: gitignore_entries not fail"
grep -qE '^CHECK: conventions_snippet status=fail' "$FX/out" && pass_msg "13: conventions_snippet fail" || fail_msg "13: conventions_snippet not fail"
grep -qE '^CHECK: release_branch status=pass' "$FX/out" && pass_msg "13: release_branch still pass" || fail_msg "13: release_branch not pass"
grep -qE '^CHECK: config_keys status=pass' "$FX/out" && pass_msg "13: config_keys still pass" || fail_msg "13: config_keys not pass"
[ "$(writes "$FX")" = "0" ] && pass_msg "13: --check makes zero write calls" || fail_msg "13: --check wrote"
[ "$before" = "$(snap "$FX")" ] && pass_msg "13: --check leaves files byte-identical" || fail_msg "13: --check changed files"

echo "Case 14: --check flags an edited block and missing config keys"
FX=$(new_fx c14 main staging)
run_lite "$FX"
sed -i 's/^- \*\*Work goes through issues\.\*\*/- **Edited.**/' "$FX/repo/CLAUDE.md"
sed -i '/^PIPELINE_WORKTREE_PREFIX=/d' "$FX/repo/pipeline.config"
run_lite "$FX" --check
grep -qE '^CHECK: conventions_snippet status=fail detail=.*template' "$FX/out" && pass_msg "14: edited block != template => fail" || fail_msg "14: edited block not flagged"
grep -qE '^CHECK: config_keys status=fail detail=.*PIPELINE_WORKTREE_PREFIX' "$FX/out" && pass_msg "14: missing config key => fail" || fail_msg "14: config_keys not flagged"

# ---------------------------------------------------------------------------
# Skill, snippet template, contract sync (Task 7).
# ---------------------------------------------------------------------------
SKILL="$LITE_DIR/skills/init/SKILL.md"
echo "Case 15: /pipeline-lite:init SKILL.md"
if [ -f "$SKILL" ]; then
  pass_msg "15: SKILL.md exists"
  fm="$(awk 'NR==1&&/^---$/{f=1;next} f&&/^---$/{exit} f' "$SKILL")"
  grep -qx 'name: init' <<<"$fm" && pass_msg "15: frontmatter name: init" || fail_msg "15: frontmatter name != init"
  grep -q '^description: ' <<<"$fm" && pass_msg "15: frontmatter has a description" || fail_msg "15: no description"
  grep -qF '${CLAUDE_PLUGIN_ROOT}/scripts/lite-init.sh' "$SKILL" && pass_msg "15: invokes \${CLAUDE_PLUGIN_ROOT}/scripts/lite-init.sh" || fail_msg "15: does not invoke lite-init.sh"
  grep -qF -- '--check' "$SKILL" && pass_msg "15: documents --check" || fail_msg "15: --check undocumented"
  grep -qE 'source .*pipeline\.config|\. \./pipeline\.config' "$SKILL" && fail_msg "15: Boot sources pipeline.config" || pass_msg "15: no pipeline.config sourcing"
  grep -qE 'hooks/|agents/|_resolve-plugin-root' "$SKILL" && fail_msg "15: references hooks/agents/resolver" || pass_msg "15: no hook/agent/resolver refs"
else
  fail_msg "15: $SKILL missing"
fi

echo "Case 16: conventions snippet template"
for want in 'Work goes through issues' 'Branch model' '`staging`' '`main`' '.claude/worktrees/<prefix>-<N>-<slug>' 'Conventional Commits'; do
  grep -qiF -- "$want" "$TEMPLATE" && pass_msg "16: template names: $want" || fail_msg "16: template missing: $want"
done

echo "Case 17: contract sync — lite-init's entries and branches are in docs/consumer-contract.md"
for e in "${GITIGNORE_ENTRIES[@]}"; do
  grep -qF "\`$e\`" "$CONTRACT_DOC" && pass_msg "17: contract doc lists \`$e\`" || fail_msg "17: contract doc missing $e"
  grep -qF -- "$e" "$HELPER" && pass_msg "17: lite-init writes $e" || fail_msg "17: lite-init lacks $e"
done
grep -qE '^GITIGNORE_ENTRIES=\(pipeline\.config \.claude/worktrees/ \.claude/scratch/ \.claude/logs/\)$' "$HELPER" \
  && pass_msg "17: lite-init entry list == test's contract list" || fail_msg "17: lite-init GITIGNORE_ENTRIES drifted"
grep -qE '\*\*Base branch\*\*.*`staging`' "$CONTRACT_DOC" && grep -qE '^BASE="\$\{BASE:-staging\}"|BASE:-staging' "$HELPER" \
  && pass_msg "17: base branch staging agrees" || fail_msg "17: base branch drift"
grep -qE '\*\*Release branch\*\*.*`main`' "$CONTRACT_DOC" && grep -qx 'RELEASE_BRANCH="main"' "$HELPER" \
  && pass_msg "17: release branch main agrees" || fail_msg "17: release branch drift"
for k in PIPELINE_REPO PIPELINE_BASE_BRANCH PIPELINE_WORKTREE_PREFIX; do
  grep -qF "\`$k\`" "$CONTRACT_DOC" && pass_msg "17: minimal key $k in contract doc" || fail_msg "17: $k missing from contract doc"
done

echo "Case 18: lite-init reads the plugin-local assembled lib + label table"
grep -qF 'source "$LITE_SCRIPTS/lib/repo-contract-setup.sh"' "$HELPER" && pass_msg "18: sources plugins/lite/scripts/lib/repo-contract-setup.sh" || fail_msg "18: lib source path"
grep -qF '$LITE_SCRIPTS/../shared/consumer-contract/labels.psv' "$HELPER" && pass_msg "18: reads plugins/lite/shared/consumer-contract/labels.psv" || fail_msg "18: label table path"
grep -qx 'scripts/lib/repo-contract-setup.sh' "$LITE_DIR/.assembled" && pass_msg "18: lib is a ledger (assembled) file" || fail_msg "18: lib not assembled"
cmp -s "$REPO_ROOT/scripts/lib/repo-contract-setup.sh" "$LITE_DIR/scripts/lib/repo-contract-setup.sh" && pass_msg "18: assembled lib byte-equal to canonical" || fail_msg "18: assembled lib stale"
for f in scripts/lite-init.sh skills/init/SKILL.md templates/claude-md-conventions.md; do
  grep -qx "$f" "$LITE_DIR/.assembled" && fail_msg "18: hand-authored $f in the ledger" || pass_msg "18: hand-authored $f not in the ledger"
done

echo
echo "RESULT: $PASS passed, $FAIL failed"
[ "$FAIL" = "0" ]
