"""Nobody answers while a pipeline-next run is running, so nothing may wait for an answer.

PreToolUse on AskUserQuestion: denied, exit 2 with the reason on stderr.
PermissionRequest: answered with a deny, as JSON on stdout with exit 0, which ends the
prompt. With PIPELINE_PERMISSION_BRIDGE_DIR set permission-bridge.py answers instead.

Both only while run-<session>.json says `running`. The event of a stage agent carries the
session id of the run's session, so its prompts are covered too. In any other session, and
on an error of the hook's own, it says nothing and the prompt is shown as usual; the error
goes to stderr.
"""
import importlib
import json
import os
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
try:
    from _deny_log import log_denial  # noqa: E402
except ImportError:
    def log_denial(*_args, **_kwargs):  # noqa: E302
        pass

ASK = ("BLOCKED: a pipeline-next run is running and nobody answers questions. Take the "
       "conservative reading of what is unclear, go on, and name the choice in your report")
PERMISSION = ("denied by pipeline-next (next-no-ask.py): a run is running and nobody answers "
              "permission prompts. The denial is final: skip this step, do not try it again or "
              "another way, go on with the rest and name it in your report")


def main():
    try:
        from subagent_log_utils import read_event_stdin
        event = read_event_stdin()
        if not isinstance(event, dict) or not event:
            print("next-no-ask: the event could not be read; nothing was checked",
                  file=sys.stderr)
            return 0
        kind, tool = event.get("hook_event_name"), str(event.get("tool_name") or "")
        asks = kind == "PreToolUse" and tool == "AskUserQuestion"
        prompts = (kind == "PermissionRequest"
                   and not os.environ.get("PIPELINE_PERMISSION_BRIDGE_DIR", "").strip())
        session = event.get("session_id")
        if not (asks or prompts) or not importlib.import_module("next-run-guard").running(session):
            return 0
    except Exception as error:  # noqa: BLE001 - an error leaves the prompt to the owner
        print("next-no-ask: not checked, %s: %s" % (type(error).__name__, error), file=sys.stderr)
        return 0
    if asks:
        log_denial("next-no-ask", tool, ASK, session_id=session)
        print(ASK, file=sys.stderr)
        return 2
    call = event.get("tool_input")
    command = call.get("command") if isinstance(call, dict) else None
    log_denial("next-no-ask", tool, PERMISSION, command if isinstance(command, str) else "",
               session_id=session)
    print(json.dumps({"hookSpecificOutput": {
        "hookEventName": "PermissionRequest",
        "decision": {"behavior": "deny", "message": PERMISSION}}}))
    return 0


if __name__ == "__main__":
    sys.exit(main())
