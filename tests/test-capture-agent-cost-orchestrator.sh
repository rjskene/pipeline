#!/usr/bin/env bash
# test-capture-agent-cost-orchestrator.sh — #662 orchestrator inline-cost capture.
#
# The forward cost-capture hook (hooks/capture_agent_cost.py) records subagent
# cost on PostToolUse(Agent). It did NOT capture the MAIN orchestrator session's
# own inline turns, because those produce no Agent dispatch. This test covers a
# new Stop branch: when the hook receives a payload carrying `transcript_path`
# and NO `tool_name`, it parses the transcript JSONL, sums per-assistant-message
# `message.usage`, and emits a synthetic `stage=orchestrator` / `agent_kind=main`
# record. Repeated Stop fires emit only the per-session DELTA (transcript usage
# is cumulative) so the downstream SUM never double-counts.
#
# Hermetic: self-contained fixture project dir with its own pipeline.config
# (PIPELINE_LOGS_ENABLED=true); never touches the live (gitignored) config.
set -uo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
HOOK="$REPO_ROOT/hooks/capture_agent_cost.py"

fail() { echo "FAIL: $*" >&2; exit 1; }

[ -f "$HOOK" ] || fail "hook not found: $HOOK"

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

make_project() {
  local proj="$WORK/proj-$RANDOM"
  mkdir -p "$proj/.claude/logs"
  cat > "$proj/pipeline.config" <<CFG
# host-specific pipeline config (fixture)
PIPELINE_BASE_BRANCH=staging
PIPELINE_LOGS_ENABLED=true
CFG
  printf '%s' "$proj"
}

# ---------------------------------------------------------------------------
# Case 1: Stop payload with transcript_path -> one orchestrator record whose
# tokens sum BOTH assistant lines (the non-JSON line is skipped).
# ---------------------------------------------------------------------------
PROJ="$(make_project)"
OUT="$PROJ/.claude/logs/agent-costs.jsonl"
TRANSCRIPT="$PROJ/transcript-1.jsonl"

cat > "$TRANSCRIPT" <<'JSONL'
{"type":"system","timestamp":"2026-05-30T10:00:00.000Z","subtype":"init"}
{"type":"assistant","timestamp":"2026-05-30T10:00:01.000Z","message":{"model":"claude-opus-4-8","usage":{"input_tokens":100,"output_tokens":20,"cache_read_input_tokens":5,"cache_creation_input_tokens":2}}}
not json at all
{"type":"assistant","timestamp":"2026-05-30T10:00:05.000Z","message":{"model":"claude-opus-4-8","usage":{"input_tokens":200,"output_tokens":40,"cache_read_input_tokens":10,"cache_creation_input_tokens":3}}}
JSONL

PAYLOAD="$(printf '{"session_id":"stop-1","transcript_path":"%s"}' "$TRANSCRIPT")"

env -u PIPELINE_LOGS_ENABLED CLAUDE_PROJECT_DIR="$PROJ" \
  python3 "$HOOK" <<<"$PAYLOAD" \
  || fail "stop: hook exited non-zero"

[ -f "$OUT" ] || fail "stop: agent-costs.jsonl NOT written for Stop payload"

COUNT="$(wc -l < "$OUT" | tr -d ' ')"
[ "$COUNT" = "1" ] || fail "stop: expected exactly 1 record, got $COUNT"

python3 - "$OUT" <<'PY' || fail "stop: record failed schema assertions"
import json, sys
with open(sys.argv[1]) as fh:
    rec = json.loads(fh.readline())

def expect(cond, msg):
    if not cond:
        raise SystemExit("assert failed: %s (rec=%r)" % (msg, rec))

expect(rec["stage"] == "orchestrator", "stage==orchestrator")
expect(rec["agent_kind"] == "main", "agent_kind==main")
expect(rec["agent_type"] == "orchestrator", "agent_type==orchestrator")
expect(rec["issue"] == "", "issue==''")
expect(rec["source"] == "forward", "source==forward")
expect(rec["usage_complete"] is True, "usage_complete==true")
expect(rec["model"] == "claude-opus-4-8", "model from last assistant line")
expect(rec["tokens"]["input"] == 300, "tokens.input == 100+200")
expect(rec["tokens"]["output"] == 60, "tokens.output == 20+40")
expect(rec["tokens"]["cache_read"] == 15, "tokens.cache_read == 5+10")
expect(rec["tokens"]["cache_creation"] == 5, "tokens.cache_creation == 2+3")
expect(rec["tokens"]["total"] == 365, "tokens.total == work-total 365 (input+output+cache_creation; cache_read 15 EXCLUDED)")
expect(rec["duration_ms"] is None, "orchestrator duration_ms is null (calendar span is not compute)")
PY

# ---------------------------------------------------------------------------
# Case 2: repeated Stop fires for the same session with a GROWING transcript
# emit only the per-fire DELTA (transcript usage is cumulative), so the
# downstream SUM equals the cumulative total — never double-counts. A re-fire
# with NO growth writes nothing.
# ---------------------------------------------------------------------------
PROJ2="$(make_project)"
OUT2="$PROJ2/.claude/logs/agent-costs.jsonl"
T2="$PROJ2/transcript-2.jsonl"
PAYLOAD2="$(printf '{"session_id":"stop-2","transcript_path":"%s"}' "$T2")"

# Fire 1: one assistant line, cumulative total = 122.
cat > "$T2" <<'JSONL'
{"type":"assistant","timestamp":"2026-05-30T11:00:01.000Z","message":{"model":"claude-opus-4-8","usage":{"input_tokens":100,"output_tokens":20,"cache_read_input_tokens":0,"cache_creation_input_tokens":2}}}
JSONL
env -u PIPELINE_LOGS_ENABLED CLAUDE_PROJECT_DIR="$PROJ2" \
  python3 "$HOOK" <<<"$PAYLOAD2" || fail "case2: fire-1 hook exited non-zero"

# Fire 2: append a second assistant line. Its work-total contribution is
# input+output+cache_creation = 200+40+3 = 243 (cache_read 15 EXCLUDED), so the
# Fire-2 DELTA is 243 and the cumulative work-total reaches 122+243 = 365.
cat >> "$T2" <<'JSONL'
{"type":"assistant","timestamp":"2026-05-30T11:00:05.000Z","message":{"model":"claude-opus-4-8","usage":{"input_tokens":200,"output_tokens":40,"cache_read_input_tokens":15,"cache_creation_input_tokens":3}}}
JSONL
env -u PIPELINE_LOGS_ENABLED CLAUDE_PROJECT_DIR="$PROJ2" \
  python3 "$HOOK" <<<"$PAYLOAD2" || fail "case2: fire-2 hook exited non-zero"

COUNT2="$(wc -l < "$OUT2" | tr -d ' ')"
[ "$COUNT2" = "2" ] || fail "case2: expected 2 records after two fires, got $COUNT2"

python3 - "$OUT2" <<'PY' || fail "case2: delta sum assertion failed"
import json, sys
totals = []
with open(sys.argv[1]) as fh:
    for line in fh:
        line = line.strip()
        if line:
            totals.append(json.loads(line)["tokens"]["total"])
s = sum(totals)
if s != 365:
    raise SystemExit("assert failed: SUM(tokens.total) == work-total 365 (delta 122 + 243, cache_read excluded, no double-count); got %d (%r)" % (s, totals))
PY

# The two delta records for the same session MUST carry DISTINCT record_keys
# (the plan requires distinct keys per delta append; record_key is documented
# as an idempotency key, so colliding keys would let a future dedup pass
# collapse a session's deltas and undercount). ts_end advances as the
# transcript grows, so it differentiates successive deltas.
python3 - "$OUT2" <<'PY' || fail "case2: delta records must have distinct record_keys"
import json, sys
keys = []
with open(sys.argv[1]) as fh:
    for line in fh:
        line = line.strip()
        if line:
            keys.append(json.loads(line)["record_key"])
if len(keys) != len(set(keys)):
    raise SystemExit("assert failed: delta records share a record_key (idempotency contract); keys=%r" % keys)
PY

# Fire 3: no transcript growth -> delta <= 0 -> NO new record.
env -u PIPELINE_LOGS_ENABLED CLAUDE_PROJECT_DIR="$PROJ2" \
  python3 "$HOOK" <<<"$PAYLOAD2" || fail "case2: fire-3 hook exited non-zero"

COUNT3="$(wc -l < "$OUT2" | tr -d ' ')"
[ "$COUNT3" = "2" ] || fail "case2: no-growth re-fire must write NO record (count stayed at 2), got $COUNT3"

# ---------------------------------------------------------------------------
# Case 3: the published plugin manifest registers a Stop hook pointing at
# capture_agent_cost.py (#1616; gated by PIPELINE_LOGS_ENABLED, default off).
# ---------------------------------------------------------------------------
MANIFEST="$REPO_ROOT/.claude-plugin/plugin.json"
[ -f "$MANIFEST" ] || fail "case3: plugin manifest not found at $MANIFEST"

python3 - "$MANIFEST" <<'PY' || fail "case3: no Stop hook references capture_agent_cost.py"
import json, sys
d = json.load(open(sys.argv[1]))
stop = d.get("hooks", {}).get("Stop", [])
cmds = [h.get("command", "") for blk in stop for h in blk.get("hooks", [])]
if not any("capture_agent_cost.py" in c for c in cmds):
    raise SystemExit("assert failed: Stop hook for capture_agent_cost.py not registered (cmds=%r)" % cmds)
PY

# ---------------------------------------------------------------------------
# Case 4: a Stop transcript spanning a large calendar gap (~38h, mirroring the
# live #667 evidence of duration_ms=137345028) must NOT yield a multi-hour
# duration_ms. The main-session transcript's ts_start/ts_end span the whole
# calendar session (idle gaps + compactions), which is not compute, so the
# orchestrator record's duration_ms is null by design.
# ---------------------------------------------------------------------------
PROJ4="$(make_project)"
OUT4="$PROJ4/.claude/logs/agent-costs.jsonl"
T4="$PROJ4/transcript-4.jsonl"

# Two assistant lines ~38h apart; each carries usage so the delta is positive
# and a record is emitted (not skipped via the delta<=0 path).
cat > "$T4" <<'JSONL'
{"type":"assistant","timestamp":"2026-05-28T00:00:00.000Z","message":{"model":"claude-opus-4-8","usage":{"input_tokens":100,"output_tokens":20,"cache_read_input_tokens":5,"cache_creation_input_tokens":2}}}
{"type":"assistant","timestamp":"2026-05-29T14:09:05.000Z","message":{"model":"claude-opus-4-8","usage":{"input_tokens":200,"output_tokens":40,"cache_read_input_tokens":10,"cache_creation_input_tokens":3}}}
JSONL

PAYLOAD4="$(printf '{"session_id":"stop-4","transcript_path":"%s"}' "$T4")"

env -u PIPELINE_LOGS_ENABLED CLAUDE_PROJECT_DIR="$PROJ4" \
  python3 "$HOOK" <<<"$PAYLOAD4" \
  || fail "case4: hook exited non-zero"

[ -f "$OUT4" ] || fail "case4: agent-costs.jsonl NOT written for large-gap Stop payload"

COUNT4="$(wc -l < "$OUT4" | tr -d ' ')"
[ "$COUNT4" = "1" ] || fail "case4: expected exactly 1 record, got $COUNT4"

python3 - "$OUT4" <<'PY' || fail "case4: large-gap record failed duration guard"
import json, sys
with open(sys.argv[1]) as fh:
    rec = json.loads(fh.readline())

def expect(cond, msg):
    if not cond:
        raise SystemExit("assert failed: %s (rec=%r)" % (msg, rec))

# The guard: a transcript spanning a large calendar gap must NOT produce a
# multi-hour duration_ms — it must be JSON null.
expect(rec["duration_ms"] is None, "large calendar gap -> duration_ms is null, not a multi-hour int")
# And the record must genuinely be emitted (positive token delta), not skipped.
expect(rec["tokens"]["total"] > 0, "tokens.total > 0 (record actually emitted)")
PY

# ---------------------------------------------------------------------------
# Case 5 (#1637): the Stop record carries `skill` — the most recent skill
# invocation in the MAIN transcript at the fire's end. Sources: a `Skill`
# tool_use `input.skill`, or a user-typed namespaced
# `<command-name>/<ns>:<name></command-name>` (un-namespaced commands such as
# /compact are ignored). The later line wins; none => "".
# ---------------------------------------------------------------------------
USAGE_LINE='{"type":"assistant","timestamp":"2026-05-30T12:00:09.000Z","message":{"id":"m-usage","model":"claude-opus-4-8","usage":{"input_tokens":100,"output_tokens":20,"cache_read_input_tokens":0,"cache_creation_input_tokens":2}}}'
SKILL_TOOL_LINE='{"type":"assistant","timestamp":"2026-05-30T12:00:01.000Z","message":{"id":"m-skill","model":"claude-opus-4-8","content":[{"type":"tool_use","id":"tu1","name":"Skill","input":{"skill":"pipeline:fullsend"}}]}}'
CMD_LINE='{"type":"user","timestamp":"2026-05-30T12:00:02.000Z","message":{"role":"user","content":"<command-message>pipeline:campaign</command-message>\n<command-name>/pipeline:campaign</command-name>"}}'
COMPACT_LINE='{"type":"user","timestamp":"2026-05-30T12:00:03.000Z","message":{"role":"user","content":[{"type":"text","text":"<command-name>/compact</command-name>"}]}}'

# skill_case <label> <expected-skill> <transcript-line>...
skill_case() {
  local label="$1" want="$2"; shift 2
  local proj out t payload
  proj="$(make_project)"
  out="$proj/.claude/logs/agent-costs.jsonl"
  t="$proj/transcript-skill.jsonl"
  printf '%s\n' "$@" > "$t"
  payload="$(printf '{"session_id":"skill-%s","transcript_path":"%s"}' "$label" "$t")"
  env -u PIPELINE_LOGS_ENABLED CLAUDE_PROJECT_DIR="$proj" \
    python3 "$HOOK" <<<"$payload" || fail "case5$label: hook exited non-zero"
  [ -f "$out" ] || fail "case5$label: agent-costs.jsonl NOT written"
  python3 - "$out" "$want" "$label" <<'PY' || fail "case5$label: skill assertion failed"
import json, sys
with open(sys.argv[1]) as fh:
    rec = json.loads(fh.readline())
want, label = sys.argv[2], sys.argv[3]
if "skill" not in rec:
    raise SystemExit("assert failed (%s): Stop record has no `skill` key (rec=%r)" % (label, rec))
if rec["skill"] != want:
    raise SystemExit("assert failed (%s): skill == %r, got %r" % (label, want, rec["skill"]))
PY
}

# (a) Skill tool_use
skill_case a "pipeline:fullsend" "$SKILL_TOOL_LINE" "$USAGE_LINE"
# (b) user-typed namespaced slash command
skill_case b "pipeline:campaign" "$CMD_LINE" "$USAGE_LINE"
# (c) both present -> the LATER line wins (both orders)
skill_case c1 "pipeline:campaign" "$SKILL_TOOL_LINE" "$CMD_LINE" "$USAGE_LINE"
skill_case c2 "pipeline:fullsend" "$CMD_LINE" "$SKILL_TOOL_LINE" "$USAGE_LINE"
# (d) neither -> ""
skill_case d "" "$USAGE_LINE"
# (e) un-namespaced /compact is ignored (does not reset a prior skill either)
skill_case e1 "" "$COMPACT_LINE" "$USAGE_LINE"
skill_case e2 "pipeline:fullsend" "$SKILL_TOOL_LINE" "$COMPACT_LINE" "$USAGE_LINE"

echo "PASS: test-capture-agent-cost-orchestrator.sh"
