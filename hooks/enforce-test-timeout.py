"""
PreToolUse hook (#1661) - blocks a Bash call that runs the test suite or a
`tests/test*.sh` file without the Bash tool parameter `timeout >= 600000`.
Without it the harness auto-backgrounds the call at 120s, and the agent
then narrates "I'll wait" instead of reading the exit code.

Triggers (matched by argument structure via hooks/command_mask.py, never
raw text, so `cat`/`grep`/`git add` on a test file, quoted strings and
heredoc bodies never trip it):
  - a segment whose head word is `run-test-suite.sh` or a test path
  - a `bash`/`sh` segment whose first non-flag operand is one of those
  - a segment headed by `$PIPELINE_TEST_CMD` / `${PIPELINE_TEST_CMD}`
  - a segment whose words start with the configured PIPELINE_TEST_CMD
    (env var, else $CLAUDE_PROJECT_DIR/pipeline.config), e.g. `npm test`
  (`bash -c "..."` / `eval ...` operands are recursed by segments()).

Exempt: `run_in_background: true` (deliberate backgrounding is governed by
other rules). Fail-open: unreadable/malformed event, unparseable command,
non-numeric timeout, or any exception -> exit 0. Deny -> exit 2.
"""
import os
import re
import shlex
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from subagent_log_utils import read_event_stdin  # noqa: E402
from command_mask import segments, head_index, _basename  # noqa: E402
try:
    import _pipeline_config  # noqa: E402
except ImportError:  # partial install: the configured-command matcher is off
    _pipeline_config = None
try:  # #1352 fail-open: a partial hook install must never crash a guard hook.
    from _deny_log import log_denial  # noqa: E402
except ImportError:
    def log_denial(*_args, **_kwargs):  # noqa: E302
        pass

TIMEOUT_FLOOR_MS = 600000
SUITE_BASENAME = "run-test-suite.sh"
TEST_PATH_RE = re.compile(r"(^|/)tests/test[^/]*\.sh$")
TEST_CMD_VARS = {"$PIPELINE_TEST_CMD", "${PIPELINE_TEST_CMD}"}
SHELLS = {"bash", "sh"}
_NO_SCRIPT_FLAG_RE = re.compile(r"^-[a-zA-Z]*[cn][a-zA-Z]*$")
DENY_MSG = (
    "BLOCKED: test run without Bash timeout >= 600000 — re-issue this exact "
    "call with the Bash tool parameter timeout: 600000 (the harness "
    "auto-backgrounds at 120s otherwise)."
)


def _is_test_target(word: str) -> bool:
    word = word.strip("\"'")
    return _basename(word) == SUITE_BASENAME or bool(TEST_PATH_RE.search(word))


def _configured_test_words() -> list:
    """Words of the configured PIPELINE_TEST_CMD (env var wins over
    pipeline.config), from its command word on. [] = matcher off."""
    value = os.environ.get("PIPELINE_TEST_CMD")
    if value is None and _pipeline_config is not None:
        value = _pipeline_config.read("PIPELINE_TEST_CMD")
    if not value:
        return []
    try:
        words = shlex.split(value)
    except ValueError:
        return []
    idx = head_index(words)
    return words[idx:] if idx != -1 else []


def _is_test_segment(words: list, configured: list) -> bool:
    idx = head_index(words)
    if idx == -1:
        return False
    head = words[idx]
    if head in TEST_CMD_VARS or _is_test_target(head):
        return True
    if configured and words[idx:idx + len(configured)] == configured:
        return True
    if _basename(head) in SHELLS:
        for w in words[idx + 1:]:
            if not w.startswith("-"):
                return _is_test_target(w)
            # `-c`/`-lc`: the operand is a command string (segments() recurses
            # into it); `-n`: syntax check only, nothing executes.
            if _NO_SCRIPT_FLAG_RE.match(w):
                return False
        return False
    return False


def _run(data: dict) -> int:
    tool_input = data.get("tool_input")
    if not isinstance(tool_input, dict):
        return 0
    if tool_input.get("run_in_background"):
        return 0
    command = tool_input.get("command") or ""
    if not isinstance(command, str) or not command:
        return 0
    segs = segments(command)
    if segs is None:
        return 0
    configured = _configured_test_words()
    if not any(_is_test_segment(words, configured) for _, words in segs):
        return 0
    timeout = tool_input.get("timeout")
    if timeout is not None:
        try:
            if int(timeout) >= TIMEOUT_FLOOR_MS:
                return 0
        except (TypeError, ValueError):
            return 0
    print(DENY_MSG, file=sys.stderr)
    log_denial("enforce-test-timeout", data.get("tool_name", ""), DENY_MSG,
               command, session_id=data.get("session_id"))
    return 2


def main() -> int:
    try:
        data = read_event_stdin()
        if not isinstance(data, dict):
            return 0
        return _run(data)
    except Exception:  # noqa: BLE001 - fail-open by contract
        return 0


if __name__ == "__main__":
    sys.exit(main())
