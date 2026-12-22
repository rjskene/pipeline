"""
PreToolUse hook (#1722) - denies the AskUserQuestion tool while headless mode is
on: the default in a project with a pipeline.config, unless PIPELINE_HEADLESS is
"false" there or in the environment (env first).

A run must not wait on an answer: in print mode a question ends the slate.
`## Headless contract` in skills/fullsend/SKILL.md already bans it in prose, but
a skill body can be lost at compaction in a long session; this hook cannot.

Fail-open: unreadable/malformed event, or any exception -> exit 0.
Deny -> exit 2.
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from _pipeline_config import headless  # noqa: E402
from subagent_log_utils import read_event_stdin  # noqa: E402
try:  # #1352 fail-open: a partial hook install must never crash a guard hook.
    from _deny_log import log_denial  # noqa: E402
except ImportError:
    def log_denial(*_args, **_kwargs):  # noqa: E302
        pass

ASK_TOOL = "AskUserQuestion"
DENY_MSG = (
    "BLOCKED: headless mode is on (PIPELINE_HEADLESS defaults to true). Apply "
    "the named default and log `HEADLESS-DEFAULT: <site> decision=<what> "
    "reason=<why>` (skills/fullsend/SKILL.md, Headless contract), then continue. "
    "Only the operator restores prompts, with PIPELINE_HEADLESS=\"false\" in "
    "pipeline.config."
)


def main() -> int:
    try:
        event = read_event_stdin()
        if event.get("tool_name") != ASK_TOOL or not headless():
            return 0
        print(DENY_MSG, file=sys.stderr)
        log_denial("enforce-headless-no-ask", ASK_TOOL, DENY_MSG, "",
                   session_id=event.get("session_id"))
        return 2
    except Exception:  # noqa: BLE001 - fail-open by contract
        return 0


if __name__ == "__main__":
    sys.exit(main())
