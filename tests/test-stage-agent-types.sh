#!/bin/bash
set -uo pipefail
#
# tests/test-stage-agent-types.sh — lean per-stage agent types.
#
# Stage agents (plan, plan-eval, execute A/B/C-inline, pr-eval) dispatch as
# plugin agents with a narrow `tools:` list instead of `general-purpose`, whose
# boot loads the harness's full tool catalogue.
#
#   S1  both agent files exist; plugin.json agents[] registers them; agents[0]
#       is still tdd-implementer
#   S2  frontmatter name: + exact tools: lines
#   S3  no model: line (the dispatch model= pins it)
#   S4  bodies 20..80 words
#   S5  zero general-purpose stage dispatches left in fullsend + dispatch-routing
#   S6  every full stage-typed shape in dispatch-routing carries the absolute
#       SKILL.md path and a description matching its type (>= 7 shapes)
#   S7  execute-issue-plan names pipeline:stage-executor
#   S8  left-alone guard: pre-PR reviewer and analyze-issues keep general-purpose
#   S9  negative controls for the S5 matcher and the S6 path check
#   S10 stage agents load by Read, never the Skill tool (#1534)
#       (e) plan-eval terminal contract + negative control (#1541)
#   S11 stage agent bodies name the Bash test timeout `timeout: 600000` (#1734)

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
FULLSEND="$ROOT/skills/fullsend/SKILL.md"
ROUTING="$ROOT/skills/fullsend/references/dispatch-routing.md"
TMPD="$(mktemp -d)"; trap 'rm -rf "$TMPD"' EXIT
MANIFEST="$ROOT/.claude-plugin/plugin.json"
READER="$ROOT/agents/stage-reader.md"
EXECUTOR="$ROOT/agents/stage-executor.md"

PASS=0
FAIL=0
pass_msg() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail_msg() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }
scenario() { echo ""; echo "-- $1 --"; }

# frontmatter <file> -> the lines between the first two `---` markers
frontmatter() { awk 'NR==1 && /^---$/ { infm=1; next } infm && /^---$/ { exit } infm { print }' "$1"; }
# agent_body <file> -> everything after the closing frontmatter `---`
agent_body() { awk 'c >= 2 { print; next } /^---$/ { c++ }' "$1"; }

# ---------------------------------------------------------------------------
scenario "S1: agent files exist and are registered"

for f in "$READER" "$EXECUTOR"; do
  if [ -f "$f" ]; then pass_msg "${f#"$ROOT"/} exists"; else fail_msg "${f#"$ROOT"/} missing"; fi
done
AGENTS="$(jq -r '.agents[]' "$MANIFEST" 2>/dev/null || true)"
for p in ./agents/stage-reader.md ./agents/stage-executor.md; do
  if grep -qxF "$p" <<<"$AGENTS"; then pass_msg "plugin.json agents[] registers $p"; else fail_msg "plugin.json agents[] lacks $p"; fi
done
FIRST="$(jq -r '.agents[0]' "$MANIFEST" 2>/dev/null || true)"
if [ "$FIRST" = "./agents/tdd-implementer.md" ]; then pass_msg "agents[0] is still tdd-implementer"; else fail_msg "agents[0] is '$FIRST', want ./agents/tdd-implementer.md"; fi

# ---------------------------------------------------------------------------
scenario "S2: frontmatter name and exact tools lines"

check_fm() {
  local file="$1" name="$2" tools="$3" fm
  [ -f "$file" ] || { fail_msg "${file#"$ROOT"/} missing — cannot check frontmatter"; return; }
  fm="$(frontmatter "$file")"
  if grep -qxF "name: $name" <<<"$fm"; then pass_msg "$name: name line"; else fail_msg "$name: no 'name: $name' line"; fi
  if grep -qxF "tools: $tools" <<<"$fm"; then pass_msg "$name: tools line exact"; else
    fail_msg "$name: tools line is '$(printf '%s\n' "$fm" | grep '^tools:')', want 'tools: $tools'"; fi
  if grep -q '^description: .' <<<"$fm"; then pass_msg "$name: description line"; else fail_msg "$name: no description line"; fi
}
check_fm "$READER" stage-reader "Read, Write, Edit, Bash, Grep, Glob, ToolSearch, mcp__playwright__*, mcp__plugin_pipeline_playwright__*"
check_fm "$EXECUTOR" stage-executor "Read, Write, Edit, Bash, Grep, Glob, Agent, ToolSearch, mcp__playwright__*, mcp__plugin_pipeline_playwright__*"

# ---------------------------------------------------------------------------
scenario "S3: no model line"

for f in "$READER" "$EXECUTOR"; do
  [ -f "$f" ] || { fail_msg "${f#"$ROOT"/} missing — cannot check model"; continue; }
  if _gq="$(frontmatter "$f")" && grep -q '^model:' <<<"$_gq"; then fail_msg "${f#"$ROOT"/} pins a model: line"; else pass_msg "${f#"$ROOT"/} carries no model: line"; fi
done

# ---------------------------------------------------------------------------
scenario "S4: bodies 20..80 words"

for f in "$READER" "$EXECUTOR"; do
  [ -f "$f" ] || { fail_msg "${f#"$ROOT"/} missing — cannot count body"; continue; }
  W="$(agent_body "$f" | wc -w | tr -d ' ')"
  if [ "$W" -le 80 ] && [ "$W" -ge 20 ]; then pass_msg "${f#"$ROOT"/} body $W words in 20..80"; else fail_msg "${f#"$ROOT"/} body $W words outside 20..80"; fi
done

# ---------------------------------------------------------------------------
scenario "S5: zero general-purpose stage dispatches"

GP_RE="subagent_type[[:space:]]*[:=][[:space:]]*['\"]?general-purpose|Agent\(general-purpose"
gp_hits() { grep -nE "$GP_RE" "$@" 2>/dev/null || true; }
for f in "$FULLSEND" "$ROUTING"; do
  H="$(gp_hits "$f")"
  if [ -z "$H" ]; then pass_msg "${f#"$ROOT"/}: zero general-purpose dispatch shapes"; else
    fail_msg "${f#"$ROOT"/}: general-purpose dispatch shape(s): $(printf '%s\n' "$H" | cut -c1-120 | tr '\n' ' ')"; fi
done

# ---------------------------------------------------------------------------
scenario "S6: stage-typed shapes carry the absolute SKILL.md path"

# stage_blocks <file> -> one shape per line: from `Agent(subagent_type='pipeline:stage-*'`
# to its closing `')`. Lines carrying the `, ...)` prose shorthand are skipped —
# they have no closing `')` and would swallow the next shape.
stage_blocks() {
  awk '
    function flush(t,  k) { k = index(t, "\x27)"); if (k) { print substr(t, 1, k + 1); return 1 } return 0 }
    inb { buf = buf " " $0; if (flush(buf)) inb = 0; next }
    {
      i = match($0, /Agent\(subagent_type=\x27pipeline:stage-(reader|executor)\x27/)
      if (!i || index($0, ", ...)")) next
      buf = substr($0, i)
      if (!flush(buf)) inb = 1
    }
  ' "$1"
}

# check_blocks <file> -> prints one problem line per bad shape; prints COUNT=<n> last
check_blocks() {
  local n=0 b d
  while IFS= read -r b; do
    n=$((n + 1))
    case "$b" in
      *'${CLAUDE_PLUGIN_ROOT}/skills/'*'/SKILL.md'*) ;;
      *) echo "no absolute SKILL.md path: $(printf '%s' "$b" | cut -c1-100)" ;;
    esac
    d="$(printf '%s' "$b" | sed -nE "s/.*description='([^']*)'.*/\1/p")"
    case "$b" in
      *pipeline:stage-reader*)
        case "$d" in "plan-issue #"*|"evaluate-issue-plan #"*|"evaluate-issue-pr #"*) ;; *) echo "stage-reader description '$d'" ;; esac ;;
      *pipeline:stage-executor*)
        case "$d" in "execute-issue-plan #"*) ;; *) echo "stage-executor description '$d'" ;; esac ;;
    esac
  done < <(stage_blocks "$1")
  echo "COUNT=$n"
}

OUT="$(check_blocks "$ROUTING")"
CNT="$(printf '%s\n' "$OUT" | sed -n 's/^COUNT=//p')"
BAD="$(printf '%s\n' "$OUT" | grep -v '^COUNT=' || true)"
if [ "${CNT:-0}" -ge 7 ]; then pass_msg "dispatch-routing: $CNT stage-typed shapes (>= 7)"; else fail_msg "dispatch-routing: ${CNT:-0} stage-typed shapes, want >= 7"; fi
if [ -z "$BAD" ]; then pass_msg "every stage-typed shape carries the SKILL.md path and a matching description"; else
  fail_msg "bad stage shape(s): $(printf '%s\n' "$BAD" | tr '\n' ';')"; fi

# ---------------------------------------------------------------------------
scenario "S7: execute-issue-plan names the stage-executor type"

EIP="$ROOT/skills/execute-issue-plan/SKILL.md"
if grep -qF 'pipeline:stage-executor' "$EIP"; then pass_msg "execute-issue-plan names pipeline:stage-executor"; else fail_msg "execute-issue-plan lacks pipeline:stage-executor"; fi
if grep -qF 'One `general-purpose` agent' "$EIP"; then fail_msg "execute-issue-plan still says One \`general-purpose\` agent"; else pass_msg "execute-issue-plan dropped One \`general-purpose\` agent"; fi

# ---------------------------------------------------------------------------
scenario "S8: left-alone general-purpose sites"

for f in "$ROOT/skills/execute-issue-plan/references/pre-pr-review-loop.md" "$ROOT/skills/analyze-issues/SKILL.md"; do
  if grep -qF 'general-purpose' "$f"; then pass_msg "${f#"$ROOT"/} still names general-purpose"; else fail_msg "${f#"$ROOT"/} lost general-purpose"; fi
done

# ---------------------------------------------------------------------------
scenario "S9: negative controls"

FX="$TMPD/fixture.md"
printf '%s\n' "     Agent(subagent_type='general-purpose', model='opus', description='plan-issue #<N>', prompt: 'x')" > "$FX"
if [ -n "$(gp_hits "$FX")" ]; then pass_msg "S5 matcher fires on a general-purpose fixture"; else fail_msg "S5 matcher missed a general-purpose fixture"; fi
printf '%s\n' "     Agent(subagent_type='pipeline:stage-reader'," "           description='plan-issue #<N>'," "           prompt: 'then follow skills/plan-issue/SKILL.md')" > "$FX"
OUT="$(check_blocks "$FX")"
if grep -q 'no absolute SKILL.md path' <<<"$OUT"; then pass_msg "S6 path check fires on a shape lacking \${CLAUDE_PLUGIN_ROOT}"; else fail_msg "S6 path check missed a relative-path fixture: $OUT"; fi
printf '%s\n' "     Agent(subagent_type='pipeline:stage-executor', description='evaluate-issue-pr #<N>', prompt: 'follow \${CLAUDE_PLUGIN_ROOT}/skills/evaluate-issue-pr/SKILL.md')" > "$FX"
OUT="$(check_blocks "$FX")"
if grep -q 'stage-executor description' <<<"$OUT"; then pass_msg "S6 description check fires on a mistyped shape"; else fail_msg "S6 description check missed a mistyped fixture: $OUT"; fi

# ---------------------------------------------------------------------------
scenario "S10: stage agents load by Read, never the Skill tool"

# (a) agent bodies: no `Skill` word (case-sensitive, so `SKILL.md` does not trip
#     it); the body names Read and SKILL.md.
for f in "$READER" "$EXECUTOR"; do
  [ -f "$f" ] || { fail_msg "${f#"$ROOT"/} missing — cannot check body"; continue; }
  if _gq="$(agent_body "$f")" && grep -qw 'Skill' <<<"$_gq"; then fail_msg "${f#"$ROOT"/} body still names the Skill tool"; else pass_msg "${f#"$ROOT"/} body names no Skill tool"; fi
  if _gq="$(agent_body "$f")" && grep -qF 'Read' <<<"$_gq" && _gq="$(agent_body "$f")" && grep -qF 'SKILL.md' <<<"$_gq"; then pass_msg "${f#"$ROOT"/} body loads by Reading SKILL.md"; else
    fail_msg "${f#"$ROOT"/} body lacks Read + SKILL.md"; fi
done

# (b) every stage-typed dispatch-routing shape loads the skill by Read.
# check_read_shapes <file> -> one problem line per shape; COUNT=<n> last
check_read_shapes() {
  local n=0 b
  while IFS= read -r b; do
    n=$((n + 1))
    case "$b" in
      *'Read ${CLAUDE_PLUGIN_ROOT}/skills/'*'/SKILL.md and follow it'*) ;;
      *) echo "no Read-and-follow load: $(printf '%s' "$b" | cut -c1-100)" ;;
    esac
    case "$b" in
      *'Skill tool'*) echo "names the Skill tool: $(printf '%s' "$b" | cut -c1-100)" ;;
    esac
  done < <(stage_blocks "$1")
  echo "COUNT=$n"
}
OUT="$(check_read_shapes "$ROUTING")"
BAD="$(printf '%s\n' "$OUT" | grep -v '^COUNT=' || true)"
if [ -z "$BAD" ]; then pass_msg "every stage-typed shape Reads its SKILL.md ($(printf '%s\n' "$OUT" | sed -n 's/^COUNT=//p') shapes)"; else
  fail_msg "shape(s) not Read-loaded: $(printf '%s\n' "$BAD" | tr '\n' ';')"; fi

# (c) fullsend names the Read prompt shape for plan, plan-eval and pr-eval;
#     no `load it with the Skill tool` survives in fullsend or dispatch-routing.
for st in plan-issue evaluate-issue-plan evaluate-issue-pr; do
  if grep -qF "Read \${CLAUDE_PLUGIN_ROOT}/skills/$st/SKILL.md" "$FULLSEND"; then pass_msg "fullsend names the Read shape for $st"; else
    fail_msg "fullsend lacks 'Read \${CLAUDE_PLUGIN_ROOT}/skills/$st/SKILL.md'"; fi
done
for f in "$FULLSEND" "$ROUTING"; do
  if grep -qF 'load it with the Skill tool' "$f"; then fail_msg "${f#"$ROOT"/} still says 'load it with the Skill tool'"; else pass_msg "${f#"$ROOT"/} has no 'load it with the Skill tool'"; fi
done

# (d) negative control: a Skill-tool-first shape trips the (b) check.
printf '%s\n' "     Agent(subagent_type='pipeline:stage-reader', description='plan-issue #<N>', prompt: 'Run /pipeline:plan-issue <N> — load it with the Skill tool; if unavailable Read \${CLAUDE_PLUGIN_ROOT}/skills/plan-issue/SKILL.md and follow it.')" > "$FX"
OUT="$(check_read_shapes "$FX")"
if grep -q 'names the Skill tool' <<<"$OUT"; then pass_msg "S10(b) check fires on a Skill-tool-first fixture"; else fail_msg "S10(b) check missed a Skill-tool-first fixture: $OUT"; fi

# (e) plan-eval terminal contract (#1541): dispatch-routing carries it once,
#     fullsend Step 2 points at it, evaluate-issue-plan says Revise is by design.
# check_planeval_contract <file> -> one problem line per missing needle
check_planeval_contract() {
  local line needle
  line="$(grep -m1 '^\*\*Plan-eval terminal contract' "$1" || true)"
  [ -n "$line" ] || { echo "missing plan-eval contract"; return; }
  for needle in 'valid terminal states are' '## Plan Evaluation' '**Verdict:** Approve|Revise' \
    '--to plan-reviewed --from plan-pending' 'Revise leaves `plan-pending` untouched' 'FAILED' 'HARNESS-FRICTION:'; do
    # `--` is required: the `--to plan-reviewed ...` needle starts with `--`.
    grep -qF -- "$needle" <<<"$line" || echo "missing '$needle'"
  done
}
OUT="$(check_planeval_contract "$ROUTING")"
if [ -z "$OUT" ]; then pass_msg "S10(e) dispatch-routing carries the plan-eval terminal contract"; else
  fail_msg "S10(e) dispatch-routing plan-eval contract: $(printf '%s\n' "$OUT" | tr '\n' ';')"; fi
printf '%s\n' '**Plan-eval terminal contract (mandatory).** the only valid terminal states are: label `plan-reviewed` or FAILED.' > "$FX"
OUT="$(check_planeval_contract "$FX")"
if grep -qF 'Revise leaves' <<<"$OUT"; then pass_msg "S10(e) contract check fires on the improvised run-38/39 wording"; else
  fail_msg "S10(e) contract check missed the improvised wording: $OUT"; fi
if grep -qF 'prompt as 1b' "$FULLSEND"; then fail_msg "S10(e) fullsend Step 2 still says 'prompt as 1b'"; else pass_msg "S10(e) fullsend Step 2 dropped 'prompt as 1b'"; fi
if grep -qF 'plan-eval terminal contract' "$FULLSEND"; then pass_msg "S10(e) fullsend points at the plan-eval terminal contract"; else
  fail_msg "S10(e) fullsend lacks 'plan-eval terminal contract'"; fi
if grep -qF 'stays by design; the fullsend gate arm approves or re-plans' "$ROOT/skills/evaluate-issue-plan/SKILL.md"; then
  pass_msg "S10(e) evaluate-issue-plan says Revise leaves plan-pending by design"; else
  fail_msg "S10(e) evaluate-issue-plan lacks 'stays by design; the fullsend gate arm approves or re-plans'"; fi

# ---------------------------------------------------------------------------
scenario "S11: stage agent bodies name the Bash test timeout"

for f in "$READER" "$EXECUTOR" "$ROOT/agents/tdd-implementer.md"; do
  [ -f "$f" ] || { fail_msg "${f#"$ROOT"/} missing — cannot check timeout rule"; continue; }
  if _gq="$(agent_body "$f")" && grep -qF 'timeout: 600000' <<<"$_gq"; then pass_msg "${f#"$ROOT"/} body names timeout: 600000"; else
    fail_msg "${f#"$ROOT"/} body lacks 'timeout: 600000'"; fi
done
for needle in 'tests/' 'exact-match-guard-sweep.sh'; do
  if _gq="$(agent_body "$READER")" && grep -qF "$needle" <<<"$_gq"; then pass_msg "agents/stage-reader.md body names $needle"; else
    fail_msg "agents/stage-reader.md body lacks '$needle'"; fi
done

echo ""
echo "=============================="
echo "  PASS: $PASS   FAIL: $FAIL"
echo "=============================="
[ "$FAIL" -eq 0 ]
