"""
PreToolUse hook (#1722) - denies the AskUserQuestion tool while
PIPELINE_HEADLESS is true (env first, then pipeline.config).

Nobody can answer a question in a headless run, so asking one ends the slate.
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
    "BLOCKED: PIPELINE_HEADLESS=true, nobody can answer. Apply the named "
    "default and log `HEADLESS-DEFAULT: <site> decision=<what> reason=<why>` "
    "(skills/fullsend/SKILL.md, Headless contract), then continue."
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
