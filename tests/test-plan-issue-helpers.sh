#!/bin/bash
set -uo pipefail
#
# tests/test-plan-issue-helpers.sh — the scripts/plan-issue-*.sh helpers.
#
# skills/plan-issue/SKILL.md and references/classification.md call each former
# multi-command fence as ONE helper call. This test pins the behaviour the
# fences carried: the opener trust gate (exit 0 trusted / 3 refused), the
# needs-debug / --debug-first gate and diagnosis freshness, the decide matrix
# (marker > cached > label > table > hint > default), the label-apply
# remove-then-add order + REFUSED guard, and hint-parse parity with the
# reference's BEGIN-PATH-HINT-PARSE fence.
#
# Substrate: a stub `gh` on PATH logs every call and answers from env knobs.

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
S="$ROOT/scripts"
REF="$ROOT/skills/plan-issue/references/classification.md"

PASS=0
FAIL=0
pass_msg() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail_msg() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }
scenario() { echo ""; echo "-- $1 --"; }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# Stub gh. Knobs: GH_ASSOC, GH_API_FAILS (how many calls of `api` fail first),
# GH_LABELS (space-separated), GH_UPDATED,
# GH_COMMENTS_JSON (a JSON array of comment objects), GH_BODY,
# GH_VIEW_RC / GH_EDIT_RC (exit code of `issue view` / `issue edit`, default 0).
mkdir -p "$TMP/bin"
cat > "$TMP/bin/gh" <<'STUB'
#!/bin/bash
echo "gh $*" >> "$GH_LOG"
args=" $* "
case "$1 $2" in
  "api "*)
    if [ "$(grep -c '^gh api' "$GH_LOG")" -le "${GH_API_FAILS:-0}" ]; then
      echo '{"message":"Server Error"}'; echo "gh: Server Error (HTTP 502)" >&2; exit 1
    fi
    echo "${GH_ASSOC:-}" ;;
  "issue view")
    [ "${GH_VIEW_RC:-0}" -eq 0 ] || exit "$GH_VIEW_RC"
    case "$args" in
      *"--json labels "*) printf '%s\n' ${GH_LABELS:-} ;;
      *"--json updatedAt"*) echo "${GH_UPDATED:-}" ;;
      *"--json body "*) printf '%s\n' "${GH_BODY:-}" ;;
      *"--json body,comments"*) printf '{"body":"b","comments":%s}\n' "${GH_COMMENTS_JSON:-[]}" ;;
      *"--json comments,labels"*) printf '{"comments":[],"labels":[]}\n' ;;
      *) echo "" ;;
    esac ;;
  "issue edit") exit "${GH_EDIT_RC:-0}" ;;
esac
exit 0
STUB
printf '#!/bin/bash\necho "sleep $*" >> "$GH_LOG"\n' > "$TMP/bin/sleep"
chmod +x "$TMP/bin/gh" "$TMP/bin/sleep"

export GH_LOG="$TMP/gh.log"
export PATH="$TMP/bin:$PATH"
export PIPELINE_REPO="o/r" PIPELINE_BASE_BRANCH="evolve" PIPELINE_PROJECT_ROOT="$TMP"
unset CLAUDE_PLUGIN_ROOT TRUSTED ISSUE_BODY CURRENT_LABELS CLASS_FRESH CACHED_PATH TABLE_PATH 2>/dev/null || true

run() { : > "$GH_LOG"; OUT="$(cd "$TMP" && "$@" 2>"$TMP/err")"; RC=$?; }
has() { grep -qxF -- "$1" <<<"$OUT"; }

# ---------------------------------------------------------------------------
scenario "every helper exists, is strict-mode, and answers --help"

for h in plan-issue-classify.sh plan-issue-trust-gate.sh plan-issue-context.sh; do
  if [ ! -f "$S/$h" ]; then fail_msg "$h missing"; continue; fi
  if grep -q 'set -uo pipefail' "$S/$h"; then pass_msg "$h runs under set -uo pipefail"; else fail_msg "$h lacks set -uo pipefail"; fi
  if bash "$S/$h" --help >/dev/null 2>&1; then pass_msg "$h --help exits 0"; else fail_msg "$h --help non-zero"; fi
done

# ---------------------------------------------------------------------------
scenario "plan-issue-trust-gate.sh: trusted passes, untrusted is refused"

GH_ASSOC=OWNER run bash "$S/plan-issue-trust-gate.sh" 7
if [ "$RC" -eq 0 ] && has "OPENER=trusted assoc=OWNER"; then pass_msg "OWNER => OPENER=trusted, exit 0"; else fail_msg "OWNER: rc=$RC out=$OUT"; fi
if grep -q 'gh issue comment' "$GH_LOG"; then fail_msg "trusted opener posted a comment"; else pass_msg "trusted opener posts nothing"; fi

GH_ASSOC=NONE run bash "$S/plan-issue-trust-gate.sh" 7
if [ "$RC" -eq 3 ] && has "OPENER=refused assoc=NONE"; then pass_msg "NONE => OPENER=refused, exit 3"; else fail_msg "NONE: rc=$RC out=$OUT"; fi
if grep -q 'gh issue comment 7' "$GH_LOG" && grep -q 'add-label human' "$GH_LOG"; then
  pass_msg "refusal routed through refuse-untrusted-opener.sh (triage comment + human label)"
else fail_msg "refusal did not post triage + human label: $(tr '\n' ';' < "$GH_LOG")"; fi
if [ "$(grep -c '^gh api' "$GH_LOG")" -eq 1 ]; then pass_msg "NONE is an answer: one read"; else fail_msg "NONE was read again: $(tr '\n' ';' < "$GH_LOG")"; fi

READ="gh api repos/o/r/issues/7 --jq .author_association"
GH_ASSOC=OWNER GH_API_FAILS=2 run bash "$S/plan-issue-trust-gate.sh" 7
if [ "$RC" -eq 0 ] && [ "$OUT" = "OPENER=trusted assoc=OWNER" ]; then pass_msg "two failed reads, then OWNER => OPENER=trusted, exit 0"; else fail_msg "two failed reads, then OWNER: rc=$RC out=$OUT"; fi
for form in "fails:9:OWNER" "prints nothing:0:"; do
  IFS=: read -r what fails assoc <<<"$form"
  GH_ASSOC="$assoc" GH_API_FAILS="$fails" run bash "$S/plan-issue-trust-gate.sh" 7
  if [ "$RC" -eq 3 ] && [ "$OUT" = "OPENER=refused assoc=unread" ]; then pass_msg "a read that $what => OPENER=refused assoc=unread, exit 3"; else fail_msg "a read that $what: rc=$RC out=$OUT"; fi
  if [ "$(cat "$GH_LOG")" = "$READ"$'\nsleep 2\n'"$READ"$'\nsleep 2\n'"$READ" ]; then
    pass_msg "a read that $what: three reads two seconds apart, no comment and no label"
  else fail_msg "a read that $what: $(tr '\n' ';' < "$GH_LOG")"; fi
  if grep -q '^plan-issue-trust-gate.sh: #7: could not read' "$TMP/err"; then pass_msg "a read that $what is named on stderr"; else fail_msg "a read that $what: stderr $(cat "$TMP/err")"; fi
done

# ---------------------------------------------------------------------------
scenario "plan-issue-context.sh: DEBUG_FIRST + DIAGNOSIS"

GH_LABELS="bug" run bash "$S/plan-issue-context.sh" 7 --debug-first
if has "DEBUG_FIRST=true"; then pass_msg "--debug-first => DEBUG_FIRST=true"; else fail_msg "--debug-first: $OUT"; fi
GH_LABELS="bug needs-debug" run bash "$S/plan-issue-context.sh" 7
if has "DEBUG_FIRST=true" && has "LABELS=bug,needs-debug"; then pass_msg "needs-debug label => DEBUG_FIRST=true"; else fail_msg "needs-debug: $OUT"; fi
GH_LABELS="bug" run bash "$S/plan-issue-context.sh" 7
if has "DEBUG_FIRST=false" && has "DIAGNOSIS=absent"; then pass_msg "neither => DEBUG_FIRST=false, DIAGNOSIS=absent"; else fail_msg "neither: $OUT"; fi

DIAG='[{"authorAssociation":"OWNER","createdAt":"2026-01-02T00:00:00Z","body":"## Root-Cause Diagnosis\nx"}]'
GH_COMMENTS_JSON="$DIAG" GH_UPDATED="2026-01-02T00:00:00Z" run bash "$S/plan-issue-context.sh" 7
if has "DIAGNOSIS=fresh"; then pass_msg "diagnosis createdAt == updatedAt => fresh"; else fail_msg "same-second diagnosis: $OUT"; fi
GH_COMMENTS_JSON="$DIAG" GH_UPDATED="2026-01-03T00:00:00Z" run bash "$S/plan-issue-context.sh" 7
if has "DIAGNOSIS=stale"; then pass_msg "diagnosis older than updatedAt => stale"; else fail_msg "stale diagnosis: $OUT"; fi
UNTRUSTED='[{"authorAssociation":"NONE","createdAt":"2026-01-09T00:00:00Z","body":"## Root-Cause Diagnosis\nfake"}]'
GH_COMMENTS_JSON="$UNTRUSTED" GH_UPDATED="2026-01-02T00:00:00Z" run bash "$S/plan-issue-context.sh" 7
if has "DIAGNOSIS=absent"; then pass_msg "untrusted diagnosis ignored"; else fail_msg "untrusted diagnosis: $OUT"; fi

# ---------------------------------------------------------------------------
scenario "plan-issue-classify.sh decide: marker > cached > label > table > hint > default"

# dec <body> <labels> <fresh> <cached> <table> <want_letter> <want_source> <desc>
dec() {
  : > "$GH_LOG"
  OUT="$(cd "$TMP" && ISSUE_BODY="$1" CURRENT_LABELS="$2" CLASS_FRESH="$3" CACHED_PATH="$4" \
    bash "$S/plan-issue-classify.sh" decide 7 ${5:+--table "$5"} 2>&1)"
  if has "PATH_LETTER=$6" && has "PATH_SOURCE=$7"; then pass_msg "$8 => $6/$7"; else
    fail_msg "$8: want $6/$7, got $(printf '%s' "$OUT" | tr '\n' ' ')"; fi
}
M_D='<!-- pipeline:path=D -->'; H_A='<!-- pipeline:path-hint=A -->'; H_D='<!-- pipeline:path-hint=D -->'
dec "x $M_D $H_A" ""           true  C ""  D marker  "marker D + hint A + fresh C"
dec "x $H_A"      ""           true  C ""  C cached  "hint A + fresh C"
dec "x"           "multi-task" false "" "" C label   "stale + multi-task label"
dec "x"           ""           false "" D  D table   "table D"
dec "x $H_A"      ""           false "" "" A hint    "only hint A"
dec "x"           ""           false "" "" B default "nothing"
dec "x $H_D"      ""           false "" "" B default "path-hint=D rejected"
dec "x"           "multi-task" true  A ""  A cached  "fresh A beats multi-task label"
dec "x \`$M_D\` y" ""          false "" "" B default "marker only in inline span"

CLS='[{"authorAssociation":"OWNER","createdAt":"2026-01-02T00:00:00Z","body":"## Classification\n- **recommended_path:** C"}]'
: > "$GH_LOG"
OUT="$(cd "$TMP" && ISSUE_BODY="x" CURRENT_LABELS="" GH_COMMENTS_JSON="$CLS" GH_UPDATED="2026-01-02T00:00:00Z" \
  bash "$S/plan-issue-classify.sh" decide 7 2>&1)"
if has "CLASS_FRESH=true" && has "PATH_LETTER=C" && has "PATH_SOURCE=cached"; then
  pass_msg "decide fetches TRUSTED when unset; same-second Classification is fresh => C/cached"
else fail_msg "decide fetch path: $(printf '%s' "$OUT" | tr '\n' ' ')"; fi
OUT="$(cd "$TMP" && TRUSTED="" ISSUE_BODY="x" CURRENT_LABELS="" GH_COMMENTS_JSON="$CLS" GH_UPDATED="2026-01-02T00:00:00Z" \
  bash "$S/plan-issue-classify.sh" freshness 7 2>&1)"
if has "CLASS_FRESH=false"; then pass_msg "env TRUSTED wins over the fetch (empty set => not fresh)"; else fail_msg "env TRUSTED ignored: $OUT"; fi

# ---------------------------------------------------------------------------
scenario "plan-issue-classify.sh label-apply: remove first, add second, allow-set only"

: > "$GH_LOG"
(cd "$TMP" && CURRENT_LABELS="docs-only" bash "$S/plan-issue-classify.sh" label-apply 7 D >/dev/null 2>&1)
if [ "$(grep -n 'remove-label docs-only' "$GH_LOG" | cut -d: -f1)" = 1 ] && [ "$(grep -n 'add-label quick-fix' "$GH_LOG" | cut -d: -f1)" = 2 ]; then
  pass_msg "A -> D removes docs-only before adding quick-fix"
else fail_msg "A -> D order: $(tr '\n' ';' < "$GH_LOG")"; fi
: > "$GH_LOG"
(cd "$TMP" && CURRENT_LABELS="quick-fix" bash "$S/plan-issue-classify.sh" label-apply 7 B >/dev/null 2>&1)
if grep -q 'remove-label quick-fix' "$GH_LOG" && ! grep -q 'add-label' "$GH_LOG"; then pass_msg "D -> B removes quick-fix, adds nothing"; else fail_msg "D -> B: $(tr '\n' ';' < "$GH_LOG")"; fi
if grep -qF "REFUSED: label '\${*}' not in allow-set {docs-only|multi-task|quick-fix}" "$S/plan-issue-classify.sh"; then
  pass_msg "REFUSED: allow-set guard present"; else fail_msg "REFUSED: allow-set guard missing"; fi
if (cd "$TMP" && bash "$S/plan-issue-classify.sh" label-apply 7 X >/dev/null 2>&1); then fail_msg "label-apply accepted path X"; else pass_msg "label-apply rejects a non-A..D path"; fi

# #1699: one LABEL-APPLY result line in every case; a gh failure is non-zero + result=error.
CURRENT_LABELS="" run bash "$S/plan-issue-classify.sh" label-apply 7 B
if [ "$RC" -eq 0 ] && [ "$OUT" = "LABEL-APPLY issue=#7 path=B added=- removed=- result=noop" ]; then
  pass_msg "B no-op => rc 0, result=noop line"; else fail_msg "B no-op: rc=$RC out=$OUT"; fi
GH_EDIT_RC=1 CURRENT_LABELS="" run bash "$S/plan-issue-classify.sh" label-apply 7 A
if [ "$RC" -ne 0 ] && [ "$OUT" = "LABEL-APPLY issue=#7 path=A added=- removed=- result=error" ]; then
  pass_msg "gh issue edit failure => rc non-zero, result=error line"; else fail_msg "gh edit failure: rc=$RC out=$OUT"; fi
GH_VIEW_RC=1 run bash "$S/plan-issue-classify.sh" label-apply 7 B
if [ "$RC" -ne 0 ] && has "LABEL-APPLY issue=#7 path=B added=- removed=- result=error" && ! grep -q 'issue edit' "$GH_LOG"; then
  pass_msg "label fetch failure => rc non-zero, result=error, no edit attempted"
else fail_msg "label fetch failure: rc=$RC out=$OUT log=$(tr '\n' ';' < "$GH_LOG")"; fi
if grep -qF 'result=ok|noop|error' "$REF"; then pass_msg "reference step 5a names the LABEL-APPLY result line"; else fail_msg "reference step 5a lacks result=ok|noop|error"; fi
if grep -qF 'result=ok|noop|error' "$S/plan-issue-classify.sh"; then pass_msg "label-apply usage names the LABEL-APPLY result line"; else fail_msg "label-apply usage lacks result=ok|noop|error"; fi

# ---------------------------------------------------------------------------
scenario "plan-issue-classify.sh hint == reference BEGIN-PATH-HINT-PARSE fence"

HINT_FENCE="$TMP/hint.sh"
awk 'index($0,"# BEGIN-PATH-HINT-PARSE"){i=1} i{print} index($0,"# END-PATH-HINT-PARSE"){i=0}' "$REF" > "$HINT_FENCE"
printf '%s\n' 'echo "HINT_PATH=$HINT_PATH"' >> "$HINT_FENCE"
for body in "x <!-- pipeline:path-hint=A -->" "x <!--pipeline:path-hint=c-->" "x <!-- pipeline:path-hint=D -->" \
            "x <!-- pipeline:path-hint=B --> <!-- pipeline:path-hint=C -->" "x \`<!-- pipeline:path-hint=A -->\` y" "none"; do
  WANT="$(ISSUE_BODY="$body" CLAUDE_PLUGIN_ROOT="$ROOT" bash "$HINT_FENCE" 2>/dev/null)"
  GOT="$(cd "$TMP" && ISSUE_BODY="$body" bash "$S/plan-issue-classify.sh" hint 2>/dev/null)"
  if [ -n "$WANT" ] && [ "$WANT" = "$GOT" ]; then pass_msg "parity: '$body' => $GOT"; else fail_msg "parity '$body': fence=$WANT helper=$GOT"; fi
done

# ---------------------------------------------------------------------------
scenario "plan-issue-classify.sh hint-lint"

# lint <body> <want_rc> <want_line> <desc>
lint() {
  printf '%s\n' "$1" > "$TMP/lint-body.md"
  run bash "$S/plan-issue-classify.sh" hint-lint "$TMP/lint-body.md"
  if [ "$RC" -eq "$2" ] && has "$3"; then pass_msg "$4 => rc $2, $3"; else fail_msg "$4: want rc $2 '$3', got rc=$RC out=$OUT"; fi
}
lint "x <!-- pipeline:path-hint=D -->"      1 "HINT-LINT result=refused letter=D" "path-hint=D refused"
lint "x <!-- pipeline:path-hint=z -->"      1 "HINT-LINT result=refused letter=Z" "path-hint=z refused"
lint "x <!-- pipeline:path-hint=B -->"      0 "HINT-LINT result=ok letter=B"      "path-hint=B ok"
lint "x no hint"                            0 "HINT-LINT result=ok letter=-"      "no hint ok"
lint "x \`<!-- pipeline:path-hint=D -->\` y" 0 "HINT-LINT result=ok letter=-"     "path-hint=D only in inline span ok"
lint "x <!-- pipeline:path=D -->"           0 "HINT-LINT result=ok letter=-"      "authoritative path=D ok"
printf '%s\n' "x <!-- pipeline:path-hint=D -->" > "$TMP/lint-body.md"
run bash "$S/plan-issue-classify.sh" hint-lint "$TMP/lint-body.md"
if grep -qF 'use <!-- pipeline:path=D --> for D' "$TMP/err"; then pass_msg "refusal names the authoritative D marker on stderr"; else fail_msg "refusal stderr: $(cat "$TMP/err")"; fi
run bash "$S/plan-issue-classify.sh" hint-lint
if [ "$RC" -eq 2 ]; then pass_msg "hint-lint without a file => exit 2"; else fail_msg "hint-lint no arg: rc=$RC"; fi
if [ -z "$(cat "$GH_LOG")" ]; then pass_msg "hint-lint calls no gh"; else fail_msg "hint-lint called gh: $(tr '\n' ';' < "$GH_LOG")"; fi

# ---------------------------------------------------------------------------
scenario "plan-issue-classify.sh hint: a rejected letter is reported, not dropped silently"

ISSUE_BODY='x <!-- pipeline:path-hint=D -->' run bash "$S/plan-issue-classify.sh" hint
if has "HINT_PATH=" && grep -qxF 'HINT_REJECTED=D' "$TMP/err" && ! grep -q 'HINT_REJECTED' <<<"$OUT"; then
  pass_msg "path-hint=D => stdout HINT_PATH= + stderr HINT_REJECTED=D"
else fail_msg "path-hint=D: out=$OUT err=$(cat "$TMP/err")"; fi
ISSUE_BODY='x <!-- pipeline:path-hint=A -->' run bash "$S/plan-issue-classify.sh" hint
if has "HINT_PATH=A" && ! grep -q 'HINT_REJECTED' "$TMP/err"; then pass_msg "path-hint=A => no HINT_REJECTED"
else fail_msg "path-hint=A: out=$OUT err=$(cat "$TMP/err")"; fi

# ---------------------------------------------------------------------------
scenario "plan-issue-classify.sh verify-post"

GH_COMMENTS_JSON="$CLS" run bash "$S/plan-issue-classify.sh" verify-post 7
if [ "$RC" -eq 0 ] && has "CLASS_COUNT=1"; then pass_msg "one Classification => CLASS_COUNT=1 exit 0"; else fail_msg "verify-post: rc=$RC $OUT"; fi
GH_COMMENTS_JSON='[]' run bash "$S/plan-issue-classify.sh" verify-post 7
if [ "$RC" -ne 0 ] && has "CLASS_COUNT=0"; then pass_msg "none => CLASS_COUNT=0 exit non-zero"; else fail_msg "verify-post empty: rc=$RC $OUT"; fi

echo ""
echo "=============================="
echo "  PASS: $PASS   FAIL: $FAIL"
echo "=============================="
[ "$FAIL" -eq 0 ]
