"""Two guards of a pipeline-next run, and the table of agent types.

Stop: while run-<session>.json says `running`, the session may stop only when one of its
agents is still out; the harness wakes it when that agent returns. Otherwise exit 2 with
the command to call. guard-<session>.json counts these blocks. A new `updated` in the run
file starts the count again; after MAX_BLOCKS without one the guard sets the run's status
to `stalled` and lets the session stop. Any other status, and a session with no run file,
may stop. The file is the session's own, so a run does not bind other sessions.

  Who is out comes from the event's `background_tasks`, the entries of type `subagent`.
  When the event has no such key, it comes from the run file: a non-empty `out` list
  counts as agents out. An empty or absent one blocks, but without `--idle` in the
  command, because the guard has then not seen that no agent runs.

  A call that was moved to the background holds the run's lock, and the harness wakes the
  session when it ends. So a lock that is held and a task of type `shell` allow the stop.

PreToolUse on Agent: a prompt that opens with `PN-DISPATCH ` may go only to the agent type
of its `role=`, whether or not a run is on. An unknown role is denied, and so is a prompt
that still has next-step.sh's `DISPATCH agent=` in front. A call without that line passes.

  next-run-guard.py --agent-type <role>
prints the agent type of a role, or exits 1 for an unknown one.

A denial is exit 2 with its reason on stderr. An error of the guard's own is exit 0 with a
message on stderr: it never holds the session.
"""
import importlib
import json
import re
import shlex
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
try:
    from _deny_log import log_denial  # noqa: E402
except ImportError:
    def log_denial(*_args, **_kwargs):  # noqa: E302
        pass

# The one table of roles. next-step.sh reads it through --agent-type.
AGENT_TYPES = {
    "acceptance": "pipeline-next:acceptance",
    "executor": "pipeline-next:executor",
    "executor_retry": "pipeline-next:executor",
    "pr_eval": "pipeline-next:pr-eval",
    "repro": "pipeline-next:repro",
}
MAX_BLOCKS = 5  # The harness ignores the ninth block in a row.


def say(message):
    print("next-run-guard: " + message, file=sys.stderr)


def stop_hook():
    """next-on-agent-stop.py: how the hooks find the main checkout, read a dispatch line
    and write a state file."""
    return importlib.import_module("next-on-agent-stop")


def read_json(path):
    """The object in a state file, or None when there is no such file."""
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except FileNotFoundError:
        return None
    if not isinstance(data, dict):
        raise ValueError("%s holds no object" % path)
    return data


def state_file(kind, session):
    """<kind>-<session>.json in the state folder, or None for an id that is no file name."""
    if not isinstance(session, str) or not re.fullmatch(r"[A-Za-z0-9_-]+", session):
        return None
    state = stop_hook().main_checkout() / ".claude" / "scratch" / "pipeline-next"
    return state / ("%s-%s.json" % (kind, session))


def running(session):
    """The run file of a session whose run is running, else None. next-no-ask.py asks too."""
    path = state_file("run", session)
    run = read_json(path) if path else None
    return run if run and run.get("status") == "running" else None


# --- Stop ---------------------------------------------------------------------------

def free(lock):
    """Take the run's lock, an open file; False when a call of next-step.sh has it."""
    from subagent_log_utils import fcntl
    if fcntl is not None:
        try:
            fcntl.flock(lock.fileno(), fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            return False
    return True


def at_work(session):
    """Whether a call of next-step.sh has the run's lock."""
    path = state_file("run", session).with_suffix(".lock")
    if not path.exists():
        return False
    with open(path, "a", encoding="utf-8") as lock:
        return not free(lock)


def stall(session, updated):
    """Set the status to `stalled`, unless next-step.sh is at work or has written since."""
    path = state_file("run", session)
    with open(path.with_suffix(".lock"), "a", encoding="utf-8") as lock:
        if not free(lock):
            print(json.dumps({"systemMessage": "next-run-guard: a call of next-step.sh is still at "
                              "work and nothing waits for it. Later, go on with "
                              "/pipeline-next:run --resume"}))
            return
        run = read_json(path)
        if run and run.get("status") == "running" and run.get("updated") == updated:
            stop_hook().write_json(path, dict(run, status="stalled"))
            message = ("next-run-guard: the run is stalled: the session stopped %d times and "
                       "next-step.sh was not called. Go on with /pipeline-next:run --resume"
                       % (MAX_BLOCKS + 1))
            print(json.dumps({"systemMessage": message}))


def on_stop(event):
    session = event.get("session_id")
    run = running(session)
    if run is None:
        return 0
    tasks = event.get("background_tasks")
    seen = isinstance(tasks, list)
    if any(isinstance(t, dict) and t.get("type") == "subagent" for t in tasks) if seen \
            else run.get("out"):
        return 0
    if seen and any(isinstance(t, dict) and t.get("type") == "shell" for t in tasks) \
            and at_work(session):
        return 0

    counter, updated = state_file("guard", session), run.get("updated")
    count = read_json(counter) or {}
    blocks = count.get("blocks", 0) if count.get("updated") == updated else 0
    if blocks >= MAX_BLOCKS:
        stall(session, updated)
        return 0
    stop_hook().write_json(counter, {"v": 1, "updated": updated, "blocks": blocks + 1})
    message = (
        "run not finished, call next-step.sh (but if a call has just ended in the background, do "
        "what its last lines say instead) in the foreground, with the Bash timeout at "
        "600000, and do what it prints: bash %s --session %s%s" % (
            shlex.quote(str(HERE.parent / "scripts" / "next-step.sh")), session,
            " --idle" if seen else ""))
    log_denial("next-run-guard", "Stop", message, session_id=session)
    print(message, file=sys.stderr)
    return 2


# --- PreToolUse on Agent ------------------------------------------------------------

def on_agent(event):
    call = event.get("tool_input") or {}
    line = str(call.get("prompt") or "").lstrip().split("\n", 1)[0].rstrip()
    if line.startswith("DISPATCH agent="):
        # next-on-agent-stop.py and next-agent-guard.py would not know this agent.
        message = "BLOCKED: the prompt starts at PN-DISPATCH; leave out `DISPATCH agent=...`"
        log_denial("next-run-guard", "Agent", message, line, session_id=event.get("session_id"))
        print(message, file=sys.stderr)
        return 2
    if not line.startswith("PN-DISPATCH "):
        return 0
    role = dict(stop_hook().FIELD_RE.findall(line[len("PN-DISPATCH "):])).get("role", "")
    right, given = AGENT_TYPES.get(role), call.get("subagent_type") or "no subagent_type"
    if right == given:
        return 0
    if right:
        message = ("BLOCKED: a PN-DISPATCH line with role=%s goes to subagent_type \"%s\", not "
                   "to %s; call Agent again with that type and the same prompt"
                   % (role, right, given))
    else:
        message = ("BLOCKED: the PN-DISPATCH line has no known role (role=%s); copy the line as "
                   "next-step.sh printed it. The roles: %s" % (role, ", ".join(AGENT_TYPES)))
    log_denial("next-run-guard", "Agent", message, line, session_id=event.get("session_id"))
    print(message, file=sys.stderr)
    return 2


def main():
    if len(sys.argv) > 1:
        if len(sys.argv) != 3 or sys.argv[1] != "--agent-type":
            print("Usage: next-run-guard.py --agent-type <role>", file=sys.stderr)
            return 2
        if sys.argv[2] not in AGENT_TYPES:
            say("unknown role '%s'" % sys.argv[2])
            return 1
        print(AGENT_TYPES[sys.argv[2]])
        return 0
    try:
        from subagent_log_utils import read_event_stdin
        event = read_event_stdin()
        if not isinstance(event, dict) or not event:
            say("the event could not be read; nothing was checked")
            return 0
        if event.get("hook_event_name") == "Stop":
            return on_stop(event)
        if event.get("hook_event_name") == "PreToolUse" and event.get("tool_name") == "Agent":
            return on_agent(event)
    except Exception as error:  # noqa: BLE001 - never hold the owner's session
        say("not checked, %s: %s" % (type(error).__name__, error))
    return 0


if __name__ == "__main__":
    sys.exit(main())
