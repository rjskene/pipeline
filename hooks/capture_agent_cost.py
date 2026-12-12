#!/usr/bin/env python3
"""capture_agent_cost.py -- forward agent token-cost capture hook (dogfood-only).

Registered on PostToolUse with an Agent matcher (#660). The SubagentStop/Stop
payloads carry NEITHER `description` NOR `usage`, so the hook never emitted a
record there; PostToolUse(Agent) carries both (description/subagent_type under
tool_input, usage/total_duration_ms under tool_response). (The subagent dispatch
tool in this environment is named "Agent", not "Task".) This is the DURABLE
forward cost source, in contrast to the retroactive log-scanning parser in
scripts/capture-agent-costs.sh.

Completeness (#765): in this harness PostToolUse(Agent).tool_response.usage is
the subagent's FINAL TURN only, not a cumulative multi-turn total. So an inline
forward record carries usage_complete=false (lower-bound, final-turn snapshot) —
matching the retroactive-inline record from scripts/capture-agent-costs.sh; the
two now agree. Only CUMULATIVE-source forward records (when a future harness
populates total_usage/cumulative_usage) and the transcript-summed
orchestrator-Stop / headless paths carry usage_complete=true. _extract_usage
returns the cumulative flag and build_record stamps usage_complete from it, so
the value tracks provenance automatically rather than being hard-coded.

The flat top-level shape (description/usage at the top level) is still accepted
for back-compat; see _normalize_payload.

Gated behind PIPELINE_LOGS_ENABLED=="true" (strict lowercase, mirroring
scripts/_logging.sh). When disabled, the hook writes NOTHING and exits 0.

Output is one JSON Lines record appended to .claude/logs/agent-costs.jsonl,
field-set-compatible with the schema_version=2 contract frozen in
scripts/capture-agent-costs.sh (v2 is #1443's ADDITIVE turns / ctx_first /
ctx_last plus the message.id dedupe of transcript usage). A forward inline record and a retroactive inline
record for the same agent now differ ONLY in source (forward vs retroactive):
both carry usage_complete=false (lower-bound final-turn snapshot), reconciled
per #765.

record_key is a LOGICAL idempotency key -- the same key denotes the same logical
agent finish (last-write-wins). This producer dedups on append, but a key may
legitimately RECUR across appends with revised token totals, so any consumer
that SUMS token/duration fields MUST first dedup on record_key
(group_by(.record_key) | last) -- see #698 and scripts/cost-latency-report.sh --
or recurring keys are double-counted.

Fail-open: the entire body is wrapped in try/except; exceptions are logged to
.claude/logs/agent-cost-hook-errors.log and the hook ALWAYS exits 0 so it can
never block agent completion.
"""
from __future__ import annotations

import datetime
import glob
import hashlib
import json
import os
import re
import sys
import traceback
from pathlib import Path

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from subagent_log_utils import append_locked, read_event_stdin  # noqa: E402


# Stage/issue normaliser -- mirrors tu_stage_from_description /
# tu_issue_from_description in scripts/_token-usage-lib.sh so both producers
# normalise free-text descriptions identically.

STAGE_PATTERNS = [
    (r"\b(eval(uate)?[ -]?(issue[ -]?)?pr|pr[ -]?eval|finish[ -]?eval[ -]?pr)\b", "pr-eval"),
    (r"\b(eval(uate)?[ -]?(issue[ -]?)?plan|eval[ -]?plan|re[ -]?eval(uate)?[ -]?plan|plan[ -]?eval(uation)?)\b", "plan-eval"),
    (r"\bexecut(e|e[ -]?issue[ -]?plan)\b", "execute"),
    (r"\b(re[ -]?)?plan([ -]?issue)?\b", "plan"),
    (r"\b(re[ -]?)?classif(y|y[ -]?issue)\b", "classify"),
]

# STRICTLY-FALLBACK table (#1299): consulted ONLY when STAGE_PATTERNS above
# yields no match. Resolved by table RANK (first entry wins), not string
# position -- both patterns can match zero-width, so a position rule would be
# meaningless. This makes the widening MONOTONE ("" -> stage, never stage ->
# another stage): a description STAGE_PATTERNS already answers is untouched,
# so no record_key is re-minted. Mirrors scripts/_token-usage-lib.sh
# tu_stage_from_description and scripts/capture-agent-costs.sh.
STAGE_FALLBACK_PATTERNS = [
    (r"\breview\b(?:\s+#\d+)?\s+code[ -]?changes\b|\bcode[ -]?review\b", "pr-eval"),
    (r"^(?=.*#\d+)(?=.*target=\S)", "execute"),
]


def stage_from_description(d):
    # FIRST stage token by string position wins; STAGE_PATTERNS index breaks
    # ties so an overlapping single token ("evaluate plan" -> plan-eval) keeps
    # precedence.
    best = None  # ((start_pos, rank), stage)
    for rank, (pat, stage) in enumerate(STAGE_PATTERNS):
        m = re.search(pat, d, re.IGNORECASE)
        if m is None:
            continue
        key = (m.start(), rank)
        if best is None or key < best[0]:
            best = (key, stage)
    if best is not None:
        return best[1]
    for pat, stage in STAGE_FALLBACK_PATTERNS:
        if re.search(pat, d, re.IGNORECASE):
            return stage
    return ""


def issue_from_description(d):
    for pat in (r"for[ -]?#(\d+)", r"\(issue[ -]?#(\d+)\)", r"\(#(\d+)\)"):
        m = re.search(pat, d, re.IGNORECASE)
        if m:
            return m.group(1)
    m = re.search(r"#(\d+)", d)
    if m:
        return m.group(1)
    # No-'#' fallback (#1499): consulted ONLY when no '#N' matched, so the
    # widening is monotone ("" -> N). 2+ digits keeps `plan 3 waves` unattributed.
    m = re.search(r"\b(?:issue|plan|eval(?:uate)?)\s+(\d{2,})\b", d, re.IGNORECASE)
    return m.group(1) if m else ""


def role_from_description(d):
    """Map dispatch description to role in {red, green, review, single}.
    (#1098, #1299)

    Mirrors tu_role_from_description in scripts/_token-usage-lib.sh and
    role_from_description in scripts/capture-agent-costs.sh (same regex).
    "split-role RED"                 -> "red"
    "split-role GREEN"               -> "green"
    "review [#N] code changes" | "code review" -> "review"
    anything else                    -> "single"
    """
    if re.search(r"split[- ]role\s+red", d, re.IGNORECASE):
        return "red"
    if re.search(r"split[- ]role\s+green", d, re.IGNORECASE):
        return "green"
    if re.search(r"\breview\b(?:\s+#\d+)?\s+code[ -]?changes\b|\bcode[ -]?review\b", d, re.IGNORECASE):
        return "review"
    return "single"


def duration_from_timestamps(ts_start, ts_end):
    def parse(t):
        if not t:
            return None
        try:
            return datetime.datetime.fromisoformat(t.replace("Z", "+00:00"))
        except (ValueError, AttributeError):
            return None
    a, b = parse(ts_start), parse(ts_end)
    if a is None or b is None:
        return 0
    delta = (b - a).total_seconds() * 1000.0
    return int(delta) if delta > 0 else 0


def record_key(source, agent_kind, session_id, issue, stage, ts_start):
    raw = "%s|%s|%s|%s|%s|%s" % (source, agent_kind, session_id, issue, stage, ts_start)
    return hashlib.sha1(raw.encode()).hexdigest()


_COMMAND_NAME_RE = re.compile(r"<command-name>/([^<\s]+)</command-name>")


def _line_skill(msg):
    """Return the skill a transcript message invokes, or "" (#1637).

    Two sources: an assistant `Skill` tool_use block (`input.skill`), or a
    user-typed slash command rendered as `<command-name>/<ns>:<name>
    </command-name>`. Only NAMESPACED commands count (a `:` in the name), so
    built-ins like /compact or /model never reset the attribution. When one
    message carries several invocations the last one wins."""
    found = ""
    content = msg.get("content")
    if isinstance(content, str):
        texts = [content]
        blocks = []
    elif isinstance(content, list):
        texts = []
        blocks = content
    else:
        return ""
    for blk in blocks:
        if isinstance(blk, str):
            texts.append(blk)
            continue
        if not isinstance(blk, dict):
            continue
        if blk.get("type") == "tool_use" and blk.get("name") == "Skill":
            inp = blk.get("input")
            name = inp.get("skill") if isinstance(inp, dict) else None
            if isinstance(name, str) and name:
                found = name
        elif blk.get("type") == "text" and isinstance(blk.get("text"), str):
            texts.append(blk["text"])
    for text in texts:
        if "<command-name>" not in text:
            continue
        for name in _COMMAND_NAME_RE.findall(text):
            if ":" in name:
                found = name
    return found


def transcript_sum(path):
    """Aggregate per-API-RESPONSE token usage over a transcript JSONL.

    Mirrors scripts/_token-usage-lib.sh:tu_transcript_sum and
    scripts/capture-agent-costs.sh:transcript_sum so all three producers parse
    identically: skip blank/non-JSON/non-dict lines, track min/max `timestamp`,
    capture the last non-empty `message.model`. Returns zeros on OSError.

    DEDUPED BY `message.id` (#1443). Claude Code writes ONE API response as 2-3
    `assistant` lines (thinking / text / tool_use blocks) that share
    `message.id`; `input_tokens`, `cache_read_input_tokens` and
    `cache_creation_input_tokens` repeat verbatim on each line while
    `output_tokens` is progressive (the last line carries the final count). The
    pre-#1443 per-LINE accumulation therefore counted the input side ~2x. Each
    bucket is reduced with max() per id (the final count for `output`; a robust
    "count once" for the verbatim-repeated buckets) and then summed across ids.
    A usage line carrying no `message.id` keys on "__noid__<line_no>", so legacy
    transcripts sum byte-identically to the old behaviour and each such line
    counts as its own turn.

    Also returns `turns` (distinct ids), plus `ctx_first` / `ctx_last` — the
    `cache_read + cache_creation` of the FIRST / LAST id, i.e. absolute context
    SIZES, never sums.

    Also returns `skill` (#1637): the most recent skill invocation seen in the
    SAME pass (see _line_skill), "" when none. Only the orchestrator Stop record
    emits it; the other two producers carry no equivalent by design."""
    ts_start = ts_end = None
    model = ""
    # Per-message.id aggregation (#1443). `ids` preserves first-sight order so
    # ctx_first/ctx_last are the FIRST/LAST response's context size; `per_id`
    # maps key -> [input, output, cache_read, cache_creation] reduced with max().
    ids = []
    per_id = {}
    skill = ""
    try:
        fh = open(path)
    except OSError:
        return {"input": 0, "output": 0, "cache_read": 0, "cache_creation": 0,
                "ts_start": "", "ts_end": "", "model": "",
                "turns": 0, "ctx_first": 0, "ctx_last": 0, "skill": ""}
    with fh:
        for line_no, line in enumerate(fh):
            line = line.strip()
            if not line:
                continue
            try:
                obj = json.loads(line)
            except (ValueError, TypeError):
                continue
            if not isinstance(obj, dict):
                continue
            ts = obj.get("timestamp")
            if ts:
                if ts_start is None or ts < ts_start:
                    ts_start = ts
                if ts_end is None or ts > ts_end:
                    ts_end = ts
            msg = obj.get("message")
            if not isinstance(msg, dict):
                continue
            line_skill = _line_skill(msg)
            if line_skill:
                skill = line_skill
            usage = msg.get("usage")
            if not isinstance(usage, dict):
                continue
            mid = msg.get("id")
            key = mid or ("__noid__%d" % line_no)
            vals = [
                usage.get("input_tokens") or 0,
                usage.get("output_tokens") or 0,
                usage.get("cache_read_input_tokens") or 0,
                usage.get("cache_creation_input_tokens") or 0,
            ]
            if key in per_id:
                prev = per_id[key]
                per_id[key] = [max(prev[i], vals[i]) for i in range(4)]
            else:
                ids.append(key)
                per_id[key] = vals
            m = msg.get("model")
            if m:
                model = m
    inp = sum(per_id[k][0] for k in ids)
    out = sum(per_id[k][1] for k in ids)
    cr = sum(per_id[k][2] for k in ids)
    cc = sum(per_id[k][3] for k in ids)
    turns = len(ids)
    ctx_first = (per_id[ids[0]][2] + per_id[ids[0]][3]) if ids else 0
    ctx_last = (per_id[ids[-1]][2] + per_id[ids[-1]][3]) if ids else 0
    return {"input": inp, "output": out, "cache_read": cr, "cache_creation": cc,
            "ts_start": ts_start or "", "ts_end": ts_end or "", "model": model,
            "turns": turns, "ctx_first": ctx_first, "ctx_last": ctx_last,
            "skill": skill}


def _subagent_transcript_sum(session_id, agent_id):
    """Sum the durable subagent transcript for (session_id, agent_id), or None.

    Resolves the same path the backfill INLINE pass uses
    (scripts/capture-agent-costs.sh, the INLINE-pass glob):
        $HOME/.claude/projects/*/<session_id>/subagents/agent-<agent_id>.jsonl
    where <session_id> is the orchestrator session that dispatched the subagent
    (the id the payload carries and the backfill keys on). This transcript is the
    CUMULATIVE multi-turn total, present at agent-finish (before pruning) — unlike
    the final-turn `usage` snapshot the PostToolUse(Agent) payload carries (#765).

    Returns transcript_sum(match) for the first glob match, or None when agent_id
    or session_id is empty, HOME is unset, or no transcript file exists (the
    pruned-race fallback: the caller then keeps the final-turn lower-bound). HOME
    is read from os.environ so tests can override it."""
    if not agent_id or not session_id:
        return None
    home = os.environ.get("HOME")
    if not home:
        return None
    pattern = os.path.join(home, ".claude", "projects", "*", session_id,
                           "subagents", "agent-" + agent_id + ".jsonl")
    matches = glob.glob(pattern)
    if not matches:
        return None
    return transcript_sum(matches[0])


_STATE_FILENAME = "agent-cost-orchestrator-state.json"


def _load_state(logs_dir):
    """Map session_id -> last-emitted cumulative tokens. Fail-open to {}."""
    try:
        with open(os.path.join(logs_dir, _STATE_FILENAME)) as fh:
            data = json.load(fh)
    except (OSError, ValueError):
        return {}
    return data if isinstance(data, dict) else {}


def _session_model(logs_dir, session_id):
    """Return the resolved session model persisted by build_stop_record, or "".

    Cross-source channel for inline forward records (#699): the orchestrator
    Stop record stores the session model under state[session_id]["model"]; an
    inline record carrying the same session_id reads it back here. Fail-open ""
    on any miss (no sidecar, no entry, no model key, or a Stop hasn't fired for
    this session yet)."""
    state = _load_state(logs_dir)
    entry = state.get(session_id)
    if not isinstance(entry, dict):
        return ""
    return entry.get("model") or ""


def _save_state(logs_dir, state):
    """Atomically persist the per-session cumulative state (tmp + os.replace).

    Stop is single-writer per session, so a tmp+replace is sufficient; it
    avoids torn reads without needing the flock held on agent-costs.jsonl."""
    os.makedirs(logs_dir, exist_ok=True)
    path = os.path.join(logs_dir, _STATE_FILENAME)
    tmp = path + ".tmp"
    with open(tmp, "w") as fh:
        json.dump(state, fh)
    os.replace(tmp, path)


def _stop_state_entry(summ, last, fields):
    """Build the per-session baseline to persist for the next Stop delta.

    Carries the fresh CUMULATIVE token fields, the cumulative turn count
    (#1443), and the resolved session model. Prefer the freshly-resolved model,
    else carry forward the one a prior Stop recorded (`last`) — the entry is a
    wholesale rebuild, so a model-less transcript (summ["model"]=="", reachable
    after compaction/truncation) must RESTORE it here rather than clobber a
    previously-known model. Never store an empty model. _load_state passes the
    extra `turns` / `model` keys through untouched and the delta math in
    build_stop_record reads only the four named token fields, so neither key
    can perturb token deltas (#699, #1443)."""
    entry = {f: summ[f] for f in fields}
    entry["turns"] = summ["turns"]
    model = summ["model"] or last.get("model")
    if model:
        entry["model"] = model
    return entry


def build_stop_record(payload, logs_dir):
    """Build a schema_version=2 orchestrator record from a Stop payload, or None.

    The Stop payload carries {session_id, transcript_path} but no usage; the
    transcript JSONL carries per-assistant-message `message.usage`. We sum the
    MAIN session transcript (subagent dispatches run in separate transcripts,
    captured independently via PostToolUse(Agent), so the two streams are
    disjoint and never double-count). Attribution is synthetic:
    stage=orchestrator, agent_kind=main, issue='' (unknowable for free-form
    turns).

    The orchestrator record intentionally carries NO duration: duration_ms is
    emitted as JSON null. The main-session transcript's ts_start/ts_end span
    the entire calendar session (idle time between turns + compaction gaps),
    so any wall-clock duration derived from it is not compute and is not a
    meaningful orchestrator metric (#667). null is the honest sentinel for
    "no compute-duration signal"; both downstream consumers already render it
    as "--"."""
    session_id = payload.get("session_id") or ""
    transcript_path = payload.get("transcript_path")
    if not transcript_path:
        return None

    summ = transcript_sum(transcript_path)

    # Transcript usage is CUMULATIVE and Stop fires at every main-agent turn
    # end. Emit only the per-session DELTA vs the last-emitted cumulative so
    # the downstream SUM over a session's deltas equals the cumulative total
    # and never double-counts. State lives in a sidecar keyed by session_id.
    state = _load_state(logs_dir)
    last = state.get(session_id) or {}
    fields = ("input", "output", "cache_read", "cache_creation")
    # BASELINE RESYNC (#1443). The persisted baseline is a PREFIX of this
    # session's cumulative, so no persisted field can EXCEED the fresh sum. When
    # one does, the baseline is not comparable to this transcript. The case that
    # matters in practice is a pre-#1443 baseline written by the old per-LINE
    # summing (~2x high on the input side); a compacted/truncated transcript is
    # the other. Either way the deltas below go negative, the work-total <= 0
    # guard returns BEFORE _save_state, and the stale baseline is never
    # rewritten — so EVERY later fire recomputes the same negative delta and the
    # session stops emitting orchestrator records for good. Resync the baseline
    # to the fresh cumulative, emit nothing for this fire (the already-emitted
    # rows cover that span — re-emitting it would double-count), and let the
    # NEXT fire measure a correct delta against the corrected baseline.
    if any((last.get(f) or 0) > summ[f] for f in fields):
        state[session_id] = _stop_state_entry(summ, last, fields)
        _save_state(logs_dir, state)
        return None
    tokens = {f: summ[f] - (last.get(f) or 0) for f in fields}
    # tokens.total for the ORCHESTRATOR record is the WORK-TOTAL: input +
    # output + cache_creation, EXCLUDING cache_read. cache_read is the full
    # cached prefix re-read on EVERY turn, so summing it over a session
    # multiplies the same cached context by the turn count (issue #668) and
    # swamps comparison with inline agent_kind rows. It stays carried in the
    # distinct tokens.cache_read field (no information lost). NOTE: inline /
    # headless producers (build_record here, make_record in
    # scripts/capture-agent-costs.sh) keep the all-four-field total — this
    # carve-out is orchestrator-record-only. Field SET is unchanged BY THIS
    # CARVE-OUT, so the schema_version=2 field-set contract holds (v2's own
    # additive turns / ctx_first / ctx_last are what bumped it from 1, #1443).
    work_fields = ("input", "output", "cache_creation")
    tokens["total"] = sum(tokens[f] for f in work_fields)
    if tokens["total"] <= 0:
        # No new billable work since the last fire (a turn that adds ONLY
        # cache_read leaves the work-total delta at 0): emit nothing.
        return None

    # `turns` is a per-fire DELTA, mirroring the token delta above: the
    # transcript's distinct-message.id count is CUMULATIVE over the session, so
    # emitting it raw would make a downstream SUM over a session's deltas
    # multiply the turn count (the #668 mistake). The cumulative is persisted
    # below. Clamped at 0: the resync guard above catches a baseline whose TOKEN
    # fields exceed the fresh sum, but a transcript can in principle lose ids
    # while still growing a token bucket, and a negative FLOW is never honest.
    turns = max(0, summ["turns"] - (last.get("turns") or 0))
    state[session_id] = _stop_state_entry(summ, last, fields)
    _save_state(logs_dir, state)

    ts_start = summ["ts_start"]
    ts_end = summ["ts_end"]
    stage = "orchestrator"
    agent_kind = "main"
    source = "forward"
    issue = ""

    # record_key MUST differ per delta append (it is the idempotency key). The
    # transcript's MIN timestamp (ts_start) is invariant as the transcript
    # grows, so ts_end (the MAX, which advances with each new assistant
    # message) is what differentiates successive session deltas.
    return {
        "schema_version": 2,
        "record_key": record_key(source, agent_kind, session_id, issue, stage, ts_end),
        "issue": issue,
        "stage": stage,
        "agent_kind": agent_kind,
        "agent_type": "orchestrator",
        "session_id": session_id,
        # Orchestrator records have no subagent id; agent_id="" routes them to the
        # consumer's (session, issue, stage) fallback dedup, not the agent_id pair
        # collapse (#880).
        "agent_id": "",
        "model": summ["model"],
        # Orchestrator records are never a split-role TDD lane (#1098).
        "role": "single",
        "tokens": tokens,
        # duration_ms is null by design: the main-session transcript's
        # ts_start/ts_end span the whole calendar session (idle gaps between
        # turns + compaction gaps), so a wall-clock duration is not compute and
        # not a meaningful orchestrator metric (#667). Both downstream consumers
        # (cost-latency-report.sh, metrics-snapshot.sh) already drop/skip null,
        # rendering it as "--". The inline-agent path (build_record) keeps a
        # real per-dispatch duration.
        "duration_ms": None,
        "ts_start": ts_start,
        "ts_end": ts_end,
        "source": source,
        "usage_complete": True,
        # ASYMMETRY (#1443, by design): `turns` is a per-fire DELTA (computed
        # above against the persisted cumulative) because a turn count is a FLOW
        # that a consumer legitimately sums over a session. ctx_first/ctx_last
        # are ABSOLUTE transcript bounds, NOT deltas — a context SIZE is a level,
        # not a flow; delta-ing it is meaningless and summing it over a session
        # is exactly the #668 mistake. They are emitted verbatim from the
        # transcript sum on every fire.
        "turns": turns,
        "ctx_first": summ["ctx_first"],
        "ctx_last": summ["ctx_last"],
        # ORCHESTRATOR-ONLY extra (#1637): the most recent skill invoked in the
        # main transcript at this fire's end (sticky across turns), "" when
        # none. The report buckets it (fullsend / campaign / other); the hook
        # records the raw name. Inline records (build_record) never carry it,
        # so schema_version stays 2.
        "skill": summ.get("skill", ""),
    }


def _first(payload, *keys):
    for k in keys:
        v = payload.get(k)
        if v is not None and v != "":
            return v
    return None


def _extract_usage(payload):
    """Return (usage_dict_or_None, is_cumulative_bool).

    The boolean reports whether the source was a CUMULATIVE field
    (`total_usage`/`cumulative_usage`) — which is a trustworthy multi-turn total
    — or a FINAL-TURN snapshot (top-level `usage` / `message.usage`), which in
    this harness reflects only the subagent's last turn (#765). build_record
    stamps `usage_complete` from this flag so inline final-turn records are
    honestly marked lower-bound rather than masquerading as complete totals.

    Token VALUES preserve the prior key precedence (`usage` first, for the common
    inline case); only the cumulative classification is new. We collect the first
    matching dict over `("usage", "total_usage", "cumulative_usage")` for tokens
    AND separately note whether ANY of `total_usage`/`cumulative_usage` was a
    dict for the flag — so a cumulative field wins the flag even when a top-level
    `usage` is also present. Falls back to `message.usage` (non-cumulative) when
    none of the three matched. None means fail-open: emit no record."""
    first = None
    is_cumulative = False
    for key in ("usage", "total_usage", "cumulative_usage"):
        u = payload.get(key)
        if isinstance(u, dict):
            if first is None:
                first = u
            if key in ("total_usage", "cumulative_usage"):
                is_cumulative = True
    if first is not None:
        return first, is_cumulative
    msg = payload.get("message")
    if isinstance(msg, dict) and isinstance(msg.get("usage"), dict):
        return msg["usage"], False
    return None, False


def _normalize_payload(payload):
    """Map a PostToolUse(Agent) payload into the flat shape build_record expects.

    PostToolUse fires for EVERY tool; only Agent carries subagent cost, so a
    non-Agent PostToolUse payload normalises to None (skip). A payload that is
    already in the flat top-level shape (carrying description/usage at the top
    level, as SubagentStop fixtures and the existing tests do) is returned
    unchanged for back-compat.

    Returns a flat dict for build_record, or None to skip.
    """
    if "tool_name" in payload or "tool_input" in payload or "tool_response" in payload:
        if payload.get("tool_name") != "Agent":
            return None  # PostToolUse for a non-Agent tool: no subagent cost
        tool_input = payload.get("tool_input") or {}
        tool_response = payload.get("tool_response") or {}
        # Wall-clock duration lives at the payload TOP LEVEL as `duration_ms` in
        # the real PostToolUse(Agent) shape; tool_response.total_duration_ms is
        # None/absent there. Source top-level first, fall back to tool_response
        # for back-compat with the synthetic fixture (#660).
        duration = payload.get("duration_ms")
        if duration is None:
            duration = tool_response.get("total_duration_ms")
        return {
            "session_id": payload.get("session_id"),
            "description": tool_input.get("description"),
            "subagent_type": tool_input.get("subagent_type"),
            # #1634: the dispatch's Agent `effort` lever (None when not passed).
            "effort": tool_input.get("effort"),
            "usage": tool_response.get("usage"),
            "total_duration_ms": duration,
            # agentId keys the durable subagent transcript
            # (projects/*/<session>/subagents/agent-<id>.jsonl) that build_record
            # sums at agent-finish to true-up the final-turn lower-bound (#815).
            # log_subagent.py:76 reads the same field.
            "agent_id": tool_response.get("agentId"),
        }
    return payload  # already flat top-level shape (SubagentStop / back-compat)


def build_record(payload, logs_dir=None):
    """Return a schema_version=2 forward record dict, or None to skip.

    `logs_dir` (when given) is the .claude/logs dir; it lets the inline `model`
    fall back to the session model persisted in the orchestrator state sidecar
    (#699). Defaults to None so direct-import callers (tests) keep the prior
    no-sidecar behavior."""
    session_id = _first(payload, "session_id", "sessionId") or ""
    description = _first(payload, "description", "label", "agent_description") or ""

    stage = stage_from_description(description)
    if not stage:
        return None  # non-pipeline agent: emit nothing
    issue = issue_from_description(description)
    role = role_from_description(description)

    usage, usage_is_cumulative = _extract_usage(payload)
    if usage is None:
        return None  # no usage field at all: fail-open to no record

    tokens = {
        "input": usage.get("input_tokens") or 0,
        "output": usage.get("output_tokens") or 0,
        "cache_read": usage.get("cache_read_input_tokens") or 0,
        "cache_creation": usage.get("cache_creation_input_tokens") or 0,
    }
    tokens["total"] = (
        tokens["input"] + tokens["output"]
        + tokens["cache_read"] + tokens["cache_creation"]
    )

    ts_start = _first(payload, "ts_start", "start_time", "started_at") or ""
    ts_end = _first(payload, "ts_end", "end_time", "ended_at", "timestamp") or ""

    # The real PostToolUse(Agent) payload carries NO top-level ts_* key, so
    # ts_end is empty here. PostToolUse(Agent) fires exactly when the subagent
    # returns, so the hook wall-clock IS an accurate end timestamp. A payload
    # that genuinely supplies ts_end (above) still wins -- this is a fallback.
    if not ts_end:
        ts_end = datetime.datetime.now(datetime.timezone.utc).isoformat()

    total_duration_ms = payload.get("total_duration_ms")
    if isinstance(total_duration_ms, (int, float)) and not isinstance(total_duration_ms, bool):
        duration_ms = int(total_duration_ms)
    else:
        duration_ms = duration_from_timestamps(ts_start, ts_end)

    # Backfill ts_start from ts_end - duration_ms AFTER duration_ms is resolved
    # (so the derivation never feeds back into the duration calc). This yields a
    # non-empty, internally-consistent start timestamp and -- critically -- gives
    # record_key() per-record entropy instead of keying off "". Fail-open: leave
    # ts_start as-is if ts_end is unparseable.
    if not ts_start and duration_ms:
        try:
            end_dt = datetime.datetime.fromisoformat(ts_end.replace("Z", "+00:00"))
            ts_start = (end_dt - datetime.timedelta(milliseconds=duration_ms)).isoformat()
        except (ValueError, AttributeError):
            pass

    # model resolution order: transcript model → sidecar session model (#699) →
    # "". The PostToolUse(Agent) payload carries no `model` (top-level or under
    # tool_response). #691 ruled out reconstructing the fragile
    # /tmp/<agentId>.output transcript (the /tmp layout has drifted between CC
    # versions, is non-hermetic, and is I/O-heavy on this fail-open hot path) —
    # but that WON'T-FIX referred ONLY to the /tmp transcript, NOT to the durable
    # projects/.../subagents/agent-<id>.jsonl transcript, which IS now summed at
    # agent-finish (#815): when that transcript is present and adopted below, its
    # model wins (set after this block). Absent a transcript model, the inline
    # subagent inherits the SESSION model, which build_stop_record resolves from
    # the main-session transcript and persists into the orchestrator state
    # sidecar keyed by this SAME session_id (#699) — a hermetic, in-process
    # cross-source channel with no /tmp I/O. Fail-open "" when no sidecar entry
    # exists yet (an inline record that fires before the session's first Stop);
    # both downstream consumers render "" as "--", and the record self-heals once
    # a Stop populates the sidecar.
    model = _first(payload, "model") or (
        _session_model(logs_dir, session_id) if logs_dir else ""
    )
    # agent_type: prefer the top-level subagent_type (set by _normalize_payload
    # for the Agent path), then fall through to the nested tool_input.subagent_type
    # for flat/back-compat payloads where build_record sees the raw shape. When
    # NO subagent_type is present anywhere (the un-typed inline dispatch), default
    # to "general-purpose" — the dispatch tool's real default for un-typed
    # dispatches, mirroring log_subagent.py:61. #691 left this at the literal
    # "unknown", which produced the bogus "unknown" provenance bucket (#699).
    agent_type = _first(payload, "subagent_type")
    if not agent_type:
        ti = payload.get("tool_input")
        if isinstance(ti, dict):
            agent_type = ti.get("subagent_type")
    agent_type = agent_type or "general-purpose"
    source = "forward"
    agent_kind = "inline"

    # True-up the final-turn lower-bound from the durable subagent transcript
    # (#815). The PostToolUse(Agent) `usage` is the subagent's FINAL TURN only
    # (#765) — an honest lower-bound. But the cumulative multi-turn transcript at
    # projects/*/<session>/subagents/agent-<id>.jsonl is present at agent-finish
    # (before pruning), so sum it and ADOPT-ONLY-WHEN-EXCEEDS the lower-bound
    # (never downgrade — a partial/empty transcript can never understate a
    # record). Mirrors the backfill (scripts/capture-agent-costs.sh, the
    # INLINE-pass adopt-only-when-exceeds branch):
    # transcript model wins on adopt; usage_complete flips to True only on a real
    # adopted cumulative. Fail-open: a missing transcript (pruned race / empty
    # agent_id) leaves the honest lower-bound and usage_complete=False.
    agent_id = _first(payload, "agent_id")
    usage_complete = usage_is_cumulative
    summ = _subagent_transcript_sum(session_id, agent_id) if agent_id else None
    # schema_version=2 structural fields (#1443): stamped whenever the subagent
    # transcript RESOLVES, independent of the adopt-only-when-exceeds token gate
    # below — a resolved-but-not-adopted transcript still tells the truth about
    # turn count and context size. 0 means "no transcript resolved".
    turns = summ["turns"] if summ is not None else 0
    ctx_first = summ["ctx_first"] if summ is not None else 0
    ctx_last = summ["ctx_last"] if summ is not None else 0
    if summ is not None:
        summ_total = summ["input"] + summ["output"] + summ["cache_read"] + summ["cache_creation"]
        if summ_total > tokens["total"]:
            tokens = {
                "input": summ["input"], "output": summ["output"],
                "cache_read": summ["cache_read"], "cache_creation": summ["cache_creation"],
                "total": summ_total,
            }
            usage_complete = True
            if summ["model"]:
                model = summ["model"]

    # Opus-red model fallback (#1098): when role=red and model is still ""
    # (transcript + sidecar session model both unresolved), stamp claude-opus-4-8.
    # The RED test-author is ALWAYS Opus per resolve-execute-dispatch.sh `red:opus`.
    # FALLBACK only — a transcript-resolved model always wins.
    if role == "red" and not model:
        model = "claude-opus-4-8"

    return {
        "schema_version": 2,
        # Seed the idempotency key off ts_start (now non-empty after the backfill
        # above, so it carries per-record entropy) or ts_end if a degenerate path
        # (no duration_ms) left ts_start empty -- ts_end is always populated. Was
        # seeded from ts_start=="" for every inline record, so all records for a
        # given (source, inline, session_id, issue, stage) collided (#690).
        "record_key": record_key(source, agent_kind, session_id, issue, stage, ts_start or ts_end),
        "issue": issue,
        "stage": stage,
        "agent_kind": agent_kind,
        "agent_type": agent_type,
        "session_id": session_id,
        # agent_id is the stable per-logical-agent dedup key the consumer
        # (cost-latency-report.sh, #880) collapses forward+retroactive PAIRS on —
        # the SAME id the retroactive sidecar resolves, so the two records of one
        # inline agent share it. Resolved above (tool_response.agentId →
        # payload.agent_id); "" when absent (un-id'd dispatch → consumer falls
        # back to (session, issue, stage)).
        "agent_id": agent_id or "",
        "model": model,
        # role: split-role TDD lane attribution (#1098). "red" / "green" / "single".
        # Derived from description by role_from_description; "single" covers
        # non-split-role executes. Absent field → treated as "single" by consumers.
        "role": role,
        # effort: the Agent `effort` the dispatch passed (#1634) — "" when the
        # dispatch passed none. Additive; no schema_version bump (#1470 precedent).
        "effort": _first(payload, "effort") or "",
        "tokens": tokens,
        "duration_ms": duration_ms,
        "ts_start": ts_start,
        "ts_end": ts_end,
        "source": source,
        # usage_complete reflects PROVENANCE, not a fabricated total: True only
        # when the source was a cumulative total — either _extract_usage sourced
        # a cumulative field (total_usage/cumulative_usage), or the durable
        # subagent transcript was summed and ADOPTED above (#815). The common
        # inline path carries only a final-turn `usage` snapshot (#765); when no
        # transcript trues it up, usage_is_cumulative is False and the record is
        # honestly marked lower-bound — reconciling with the
        # scripts/capture-agent-costs.sh inline lower-bound contract (#765).
        "usage_complete": usage_complete,
        # turns / ctx_first / ctx_last: resolved-transcript structural facts
        # (#1443), 0 when no subagent transcript resolved. ctx_* are absolute
        # context SIZES (cache_read + cache_creation of the first / last
        # message.id), never sums.
        "turns": turns,
        "ctx_first": ctx_first,
        "ctx_last": ctx_last,
    }


def _flag_from_config(project_dir):
    """Read PIPELINE_LOGS_ENABLED from pipeline.config at project_dir.

    pipeline.config is a bash-sourced KEY=value file; we DO NOT shell out to
    `source` it. Extract the flag with a regex, strip surrounding quotes and
    whitespace, ignore comments. Returns the resolved string value, or None if
    the file is absent / unreadable / has no such assignment. Fail-open: any
    error is swallowed (returns None)."""
    try:
        path = os.path.join(project_dir, "pipeline.config")
        with open(path) as fh:
            text = fh.read()
    except (OSError, ValueError):
        return None
    value = None
    for line in text.splitlines():
        m = re.match(r"\s*(?:export\s+)?PIPELINE_LOGS_ENABLED\s*=\s*(.*)$", line)
        if not m:
            continue
        raw = m.group(1)
        # drop a trailing inline comment only when the value is not quoted
        if raw[:1] not in ("'", '"'):
            raw = raw.split("#", 1)[0]
        raw = raw.strip()
        if len(raw) >= 2 and raw[0] == raw[-1] and raw[0] in ("'", '"'):
            raw = raw[1:-1]
        value = raw.strip()
    return value


def _logging_enabled(project_dir):
    """True only when PIPELINE_LOGS_ENABLED resolves to exactly "true".

    Process env wins; pipeline.config at project_dir is the fallback (the var
    is never exported into the Claude Code process env, so without this the
    hook would early-return every time -- #657)."""
    env_val = os.environ.get("PIPELINE_LOGS_ENABLED")
    if env_val is not None:
        return env_val == "true"
    return _flag_from_config(project_dir) == "true"


def main():
    project_dir = os.environ.get("CLAUDE_PROJECT_DIR") or os.getcwd()
    if not _logging_enabled(project_dir):
        return  # gate off: write nothing

    logs_dir = os.path.join(project_dir, ".claude", "logs")

    try:
        payload = read_event_stdin()
        if not isinstance(payload, dict):
            return
        # Stop branch (#662): a payload carrying `transcript_path` and NO
        # `tool_name` is a Stop event for the main orchestrator session. Route
        # it to the transcript-summing orchestrator record builder and bypass
        # the PostToolUse(Agent) normalisation/stage-gate path.
        if payload.get("transcript_path") and "tool_name" not in payload:
            os.makedirs(logs_dir, exist_ok=True)
            rec = build_stop_record(payload, logs_dir)
            if rec is not None:
                append_locked(
                    Path(logs_dir) / "agent-costs.jsonl",
                    json.dumps(rec),
                )
            return
        payload = _normalize_payload(payload)
        if payload is None:
            return  # non-Agent PostToolUse: no subagent cost to capture
        rec = build_record(payload, logs_dir)
        if rec is None:
            return
        os.makedirs(logs_dir, exist_ok=True)
        append_locked(
            Path(logs_dir) / "agent-costs.jsonl",
            json.dumps(rec),
        )
    except Exception:  # noqa: BLE001 -- fail-open: never block agent completion
        try:
            os.makedirs(logs_dir, exist_ok=True)
            with open(os.path.join(logs_dir, "agent-cost-hook-errors.log"), "a") as fh:
                fh.write(traceback.format_exc() + "\n")
        except Exception:  # noqa: BLE001
            pass


if __name__ == "__main__":
    main()
    sys.exit(0)
