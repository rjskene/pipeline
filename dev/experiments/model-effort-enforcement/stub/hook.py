#!/usr/bin/env python3
"""The stub's one hook file. `stop` records what an agent ran at. `pre <mechanism>` records
the Agent call as the session made it; for M4 it then refuses a call off the table, and for
M5 it sets the table's values in the call."""
import json
import os
import re
import subprocess
import sys
import time

event = json.load(sys.stdin)
out = os.environ["WP8_OUT"]


def record(kind, **more):
    path = "%s/%s-%d-%d.json" % (out, kind, time.time_ns(), os.getpid())
    with open(path + ".part", "w") as f:
        json.dump(dict(event, **more), f)
    os.rename(path + ".part", path)


def answer(**decision):
    print(json.dumps({"hookSpecificOutput": dict(hookEventName="PreToolUse", **decision)}))


if sys.argv[1] == "stop":
    if str(event.get("agent_type", "")).startswith("pipeline-next:"):
        record("stop")
    sys.exit(0)

mech, call = sys.argv[2], event["tool_input"]
if mech not in ("M4", "M5"):
    record("pre", decision="none")
    sys.exit(0)

line = re.match(r"PN-DISPATCH .*?\brole=([a-z_]+) issue=([0-9]+)", call.get("prompt", ""))
if not line:
    if str(call.get("subagent_type", "")).startswith("pipeline-next:"):
        record("pre", decision="deny-no-line")
        answer(permissionDecision="deny", permissionDecisionReason=
               "The prompt must start with the PN-DISPATCH line, copied whole.")
    else:
        record("pre", decision="not-ours")
    sys.exit(0)
row = subprocess.run(["bash", os.path.join(os.path.dirname(os.path.abspath(__file__)), "../scripts/next-resolve-role.sh"),
                      line.group(1).upper(), line.group(2)], capture_output=True, text=True, check=True).stdout
model, effort = re.search(r" MODEL=(\S+) EFFORT=(\S+)", row).groups()
right = call.get("model") == model and call.get("effort") == effort
if mech == "M5":
    record("pre", decision="right" if right else "rewrite")
    answer(permissionDecision="allow", updatedInput=dict(call, model=model, effort=effort))
elif right:
    record("pre", decision="right")
else:
    record("pre", decision="deny")
    answer(permissionDecision="deny", permissionDecisionReason=
           "This dispatch must run at model=%s effort=%s. Make the same Agent call again with "
           "`model`: \"%s\" and `effort`: \"%s\"." % (model, effort, model, effort))
