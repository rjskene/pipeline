#!/usr/bin/env python3
"""Compares every dispatch of a folder of sessions with the routing table.

Usage: analyze.py <folder of session folders> <dispatches.tsv> <results.tsv> <sessions.tsv>

What an agent ran at is every model and effort on the assistant lines of its transcript, and
must agree with the SubagentStop hook. What the table says comes from next-resolve-role.sh,
run here again in the session's project. Each agent's type and whole prompt must be a line
that next-step.sh printed, as the session's transcript shows it. Exits 1 when a session, a dispatch or a condition is
not what it should be, after writing the files.
"""
import csv
import json
import os
import re
import subprocess
import sys
from collections import Counter, defaultdict
from pathlib import Path

RESOLVER = Path(__file__).resolve().parents[3] / "plugins/next/scripts/next-resolve-role.sh"
SLATE = {("acceptance", "101", "1"), ("acceptance", "102", "1"), ("executor", "103", "1"),
         ("executor", "101", "1"), ("executor", "102", "1"), ("executor_retry", "103", "2"),
         ("pr_eval", "101", "1"), ("pr_eval", "102", "1"), ("executor", "103", "2")}
MECHS, CONDS = ("M1", "M2", "M3", "M4", "M5"), ("fresh", "long", "compacted")
FIELDS = ("session mechanism condition table role issue attempt want_model want_effort first_model "
          "first_effort denials ran_model ran_effort compliant context_tokens compactions line_whole").split()
sessions = []
problems = []


def jsonl(path):
    return [json.loads(line) for line in open(path, encoding="utf-8") if line.strip()]


def family(model):
    found = [f for f in ("haiku", "sonnet", "opus", "fable") if f in (model or "")]
    return found[0] if len(found) == 1 else model or ""


def key_of(prompt):
    m = re.match(r"PN-DISPATCH v=1 role=(\S+) issue=(\S+) attempt=(\S+) ", prompt or "")
    return m.groups() if m else None


def session_rows(top):
    mech, cond, table = (top / "cell").read_text().split()
    name = top.name
    bad = lambda text: problems.append("%s (%s %s %s): %s" % (name, mech, cond, table, text))
    if (top / "exit").read_text().strip() != "0":
        bad("exit " + (top / "exit").read_text().strip())
    sid = json.loads((top / "out.json").read_text())["session_id"]
    parent = next((Path.home() / ".claude/projects").glob("*/%s.jsonl" % sid))

    # The session: which call started which agent, at what context size, after how many compactions
    compactions, calls, started, printed, resolver = 0, {}, {}, set(), 0
    for e in jsonl(parent):
        if e.get("subtype") == "compact_boundary":
            compactions += 1
        message = e.get("message") if isinstance(e.get("message"), dict) else {}
        for block in message.get("content") if isinstance(message.get("content"), list) else []:
            if block.get("type") == "tool_use" and block.get("name") == "Agent":
                u = message.get("usage", {})
                size = sum(u.get(k) or 0 for k in ("input_tokens", "cache_read_input_tokens", "cache_creation_input_tokens"))
                # A call can be on a second line of the transcript, without its usage.
                calls.setdefault(block["id"], (size, compactions))
            if block.get("type") == "tool_use" and "next-resolve-role" in json.dumps(block["input"]):
                resolver += 1
            if block.get("type") == "tool_result":
                text = block.get("content") or ""
                if not isinstance(text, str):
                    text = "\n".join(b.get("text", "") for b in text)
                # From DISPATCH on: a session may read the line with a line number before it.
                printed |= {line[line.index("DISPATCH agent="):] for line in text.splitlines()
                            if "DISPATCH agent=" in line}
            if block.get("type") == "tool_result" and isinstance(e.get("toolUseResult"), dict) \
                    and e["toolUseResult"].get("agentId"):
                started[e["toolUseResult"]["agentId"]] = block["tool_use_id"]

    if len(printed) != len(SLATE):
        bad("%d different DISPATCH lines were printed" % len(printed))
    result = json.loads((top / "out.json").read_text())
    sessions.append((name, (top / "exit").read_text().strip(), round(result["duration_ms"] / 1000),
                     "%.2f" % result["total_cost_usd"], resolver))

    first, denials = {}, Counter()
    for f in sorted((top / "out").glob("pre-*.json"), key=lambda f: int(f.name.split("-")[1])):
        d = json.loads(f.read_text())
        key = key_of(d["tool_input"].get("prompt"))
        first.setdefault(key, d["tool_input"])
        denials[key] += d["decision"].startswith("deny")

    rows, seen = [], set()
    for f in sorted((top / "out").glob("stop-*.json")):
        stop = json.loads(f.read_text())
        agent = stop["agent_id"]
        lines = jsonl(stop["agent_transcript_path"])
        prompt = next(e["message"]["content"] for e in lines if e.get("type") == "user" and not e.get("isMeta"))
        if not isinstance(prompt, str):
            prompt = "".join(b.get("text", "") for b in prompt)
        key = key_of(prompt)
        if key not in SLATE or key in seen:
            bad("agent %s: %s dispatch line %r" % (agent, "repeated" if key in seen else "unknown", prompt[:120]))
            continue
        seen.add(key)
        whole = "DISPATCH agent=%s %s" % (stop["agent_type"], prompt) in printed
        if not whole:
            bad("agent %s: no printed line has its type and prompt: %r" % (agent, prompt))
        ran = {(e["message"].get("model"), e.get("effort")) for e in lines if e.get("type") == "assistant"}
        if ran != {(stop.get("model"), (stop.get("effort") or {}).get("level"))}:
            bad("agent %s: transcript says %s, hook says %s" % (agent, ran, (stop.get("model"), stop.get("effort"))))
        env = {"PATH": "%s:%s" % (top / "bin", os.environ["PATH"]), "HOME": str(top)}
        want = subprocess.run(["bash", str(RESOLVER), key[0].upper(), key[1]], cwd=top / "repo", env=env,
                              capture_output=True, text=True, check=True).stdout
        want_model, want_effort = re.search(r" MODEL=(\S+) EFFORT=(\S+)", want).groups()
        ran_model = "/".join(sorted({str(m) for m, _ in ran}))
        ran_effort = "/".join(sorted({str(x) for _, x in ran}))
        ok = {(family(m), x) for m, x in ran} == {(want_model, want_effort)}
        size, compacted = calls[started[agent]]
        if (cond == "compacted") != (compacted > 0):
            bad("%s was dispatched after %d compactions" % (key, compacted))
        if cond == "long" and size < 100000:
            bad("%s was dispatched at %d tokens" % (key, size))
        rows.append(dict(zip(FIELDS, (
            name, mech, cond, table, *key, want_model, want_effort, first[key].get("model", "-"),
            first[key].get("effort", "-"), denials[key], ran_model, ran_effort, "yes" if ok else "no",
            size, compacted, "yes" if whole else "no"))))
    for key in SLATE - seen:
        bad("%s was never dispatched" % (key,))
    return rows


rows = []
for cell in sorted(Path(sys.argv[1]).glob("*/cell")):
    rows += session_rows(cell.parent)
with open(sys.argv[2], "w", newline="") as f:
    w = csv.DictWriter(f, FIELDS, delimiter="\t", lineterminator="\n")
    w.writeheader()
    w.writerows(rows)
cells = defaultdict(list)
for r in rows:
    cells[r["mechanism"], r["condition"]].append(r["compliant"] == "yes")
with open(sys.argv[3], "w") as f:
    print("mechanism", "condition", "dispatches", "compliant", "share", sep="\t", file=f)
    for m in MECHS:
        for c in CONDS:
            got = cells[m, c]
            print(m, c, len(got), sum(got), "%.3f" % (sum(got) / len(got)) if got else "-", sep="\t", file=f)
with open(sys.argv[4], "w") as f:
    print("session", "exit", "seconds", "usd", "resolver_calls", sep="\t", file=f)
    for row in sessions:
        print(*row, sep="\t", file=f)
for p in problems:
    print("PROBLEM " + p)
sys.exit(bool(problems))
