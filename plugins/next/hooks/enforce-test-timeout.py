"""
PreToolUse hook (#1661) - sets the Bash tool parameter `timeout` to 600000 on
a call that runs the test suite or a `tests/test*.sh` file without
`timeout >= 600000`, and lets it run. It does so on Claude Code 2.1.326 or
later, by AI_AGENT, which is known to keep a hook's change to a call; on an
older or unknown version it blocks the call as before. It also blocks where
the call it hands back could differ in more than the limit: `_changed_call`.
Without the limit the harness auto-backgrounds the call at 120s, and the agent
then narrates "I'll wait" instead of reading the exit code.

Triggers (matched by argument structure via hooks/command_mask.py, never
raw text, so `cat`/`grep`/`git add` on a test file, single-quoted strings,
literal text in double quotes and quoted-delimiter heredoc bodies not fed
to a shell never trip it):
  - a segment whose head word is `run-test-suite.sh` or a test path
  - a `bash`/`sh` segment whose first non-flag operand is one of those
  - a segment headed by `$PIPELINE_TEST_CMD` / `${PIPELINE_TEST_CMD}`
  - a segment whose words start with the configured PIPELINE_TEST_CMD
    (env var, else $CLAUDE_PROJECT_DIR/pipeline.config), e.g. `npm test`
  - a `$(...)` or backtick substitution the shell expands, inside double
    quotes too, whose body holds any of the above (#1764)
  (`bash -c "..."` / `eval ...` operands are recursed by segments()).

Exempt: `run_in_background: true` (deliberate backgrounding is governed by
other rules).
Exempt (#1708): every top-level test list ends in a bare `&` with stdout
sent to a file, sits outside `(`/`{` grouping, and is followed only by
instant commands (`echo`, `printf`, `true`, `:`) - the call returns at once.
Anything else after it (`wait`, `sleep`, `fg`, `tail`, a loop, ...) keeps
the timeout required. A test inside a substitution is never exempt: the
shell waits for it.
Fail-open: unreadable/malformed event, unparseable command, non-numeric
timeout, or any exception -> exit 0. Deny -> exit 2. A set limit -> exit 0 and
one JSON object on stdout, without a permission decision.
"""
import codecs
import json
import os
import re
import shlex
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from subagent_log_utils import read_event_stdin  # noqa: E402
from command_mask import (  # noqa: E402
    segments, head_index, _basename, mask_command, mask_heredoc_bodies,
)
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
# Claude Code's name for itself, and the first version known to keep one hook's
# `updatedInput` when several hooks answer the same call.
_HARNESS_RE = re.compile(r"^claude-code_(\d+)-(\d+)-(\d+)(_|$)")
KEEPS_CHANGES_FROM = (2, 1, 326)
SUITE_BASENAME = "run-test-suite.sh"
TEST_PATH_RE = re.compile(r"(^|/)tests/test[^/]*\.sh$")
TEST_CMD_VARS = {"$PIPELINE_TEST_CMD", "${PIPELINE_TEST_CMD}"}
SHELLS = {"bash", "sh"}
_NO_SCRIPT_FLAG_RE = re.compile(r"^-[a-zA-Z]*[cn][a-zA-Z]*$")
_STDOUT_FILE_RE = re.compile(r"(?:^|[\s;])(?:1?>[>|]?(?!&)|&>{1,2})\s*[^\s&|;]")
_GROUP_CHARS = set("(){}")
_PARAM_EXP_RE = re.compile(r"\$\{[^{}()]*\}")  # `${VAR}` is not a group
# A quoted-delimiter heredoc fed to a non-shell interpreter: the shell
# expands nothing in it, and mask_heredoc_bodies() leaves it unmasked.
_INTERP_HEREDOC_RE = re.compile(
    r"(?ms)^([^\n]*\b(?:python[0-9.]*|node|perl|ruby)\b[^\n]*"
    r"<<-?[ \t]*(['\"])([A-Za-z_]\w*)\2[^\n]*\n).*?^\t*\3$")
INSTANT = {"echo", "printf", "true", ":"}
DENY_MSG = (
    "BLOCKED: test run without Bash timeout >= 600000 — the whole call was "
    "rejected and nothing in it ran (no file write, no other command); "
    "re-issue this exact call with the Bash tool parameter timeout: 600000 "
    "(the harness auto-backgrounds at 120s otherwise)."
)
SET_MSG = (
    "This call runs tests, so a hook set its Bash tool parameter timeout to "
    "600000; the command itself runs as written."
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


def _scan_substitutions(text: str, i: int, closer: str, bodies: list) -> int:
    """Append to `bodies` the text of each `$(...)` / backtick substitution
    the shell expands in text[i:], up to the unquoted `closer` (")" for a
    `$(` body, "" for end of text); returns the closer's index. Skips single
    quotes, `$'...'`, escapes and comments. ValueError when unterminated."""
    n, depth, in_dq = len(text), 0, False
    while i < n:
        ch = text[i]
        if ch == "\\":
            i += 2
        elif ch == "`":
            end = i + 1
            while end < n and text[end] != "`":
                end += 2 if text[end] == "\\" else 1
            if end >= n:
                raise ValueError("unterminated backtick")
            body = re.sub(r"\\([`$\\])", r"\1", text[i + 1:end])
            bodies.append(body)
            _scan_substitutions(body, 0, "", bodies)
            i = end + 1
        elif text.startswith("$(", i):
            end = _scan_substitutions(text, i + 2, ")", bodies)
            bodies.append(text[i + 2:end])
            i = end + 1
        elif ch == '"':
            in_dq = not in_dq
            i += 1
        elif in_dq:
            i += 1
        elif text.startswith("$'", i):
            i += 2
            while i < n and text[i] != "'":
                i += 2 if text[i] == "\\" else 1
            i += 1
        elif ch == "'":
            i = text.index("'", i + 1) + 1
        elif ch == "#" and (i == 0 or text[i - 1] in " \t\n;&|()"):
            while i < n and text[i] != "\n":
                i += 1
        elif ch == "(":
            depth += 1
            i += 1
        elif ch == ")" and closer and depth == 0:
            return i
        else:
            depth -= ch == ")"
            i += 1
    if closer:
        raise ValueError("unterminated substitution")
    return n


def _substitution_runs_test(command: str, configured: list) -> bool:
    """True when a `$(...)` or backtick substitution runs a test. Heredoc
    bodies the shell does not run are dropped first. Any doubt -> False
    (fail-open)."""
    bodies: list = []
    try:
        text = _INTERP_HEREDOC_RE.sub(r"\1\3", mask_heredoc_bodies(command))
        _scan_substitutions(text, 0, "", bodies)
    except ValueError:
        pass  # keep the substitutions closed before the malformed part
    return any(_is_test_segment(words, configured)
               for body in bodies for _, words in segments(body) or [])


def _top_level_lists(command: str):
    """(lo, hi, terminator) per top-level list of the quote-blanked text,
    plus that text. Splits on `&&`, `||`, `;`, newline and a bare `&` (not
    in `&&`, `>&`, `<&`, `|&`, `&>`); a lone `|` keeps a pipeline whole.
    Quoted interiors become `x` (word-shaped). None on an unterminated
    quote."""
    text = mask_command(command)
    bare = []
    quote = ""
    i, n = 0, len(text)
    while i < n:
        ch = text[i]
        if quote:
            if ch == "\\" and quote != "'" and i + 1 < n:
                bare.append("xx")
                i += 2
                continue
            if ch == "'" if quote == "$'" else ch == quote:
                quote = ""
            bare.append("x")
            i += 1
            continue
        if ch == "\\" and i + 1 < n:
            bare.append("x" if text[i + 1] == "\n" else "xx")
            if text[i + 1] == "\n":
                bare.append(" ")
            i += 2
            continue
        if ch == "$" and text[i + 1:i + 2] == "'":
            quote = "$'"
            bare.append("xx")
            i += 2
            continue
        if ch in "\"'":
            quote = ch
            bare.append("x")
            i += 1
            continue
        bare.append(ch)
        i += 1
    if quote:
        return None
    bare = "".join(bare)
    lists, lo, i = [], 0, 0
    while i < n:
        two = bare[i:i + 2]
        ch = bare[i]
        if two in ("&&", "||"):
            lists.append((lo, i, two))
            i += 2
            lo = i
            continue
        if ch in ";\n":
            lists.append((lo, i, ch))
        elif (ch == "&" and (i == 0 or bare[i - 1] not in "><|")
              and bare[i + 1:i + 2] != ">"):
            lists.append((lo, i, "&"))
        else:
            i += 1
            continue
        i += 1
        lo = i
    lists.append((lo, n, ""))
    return lists, bare


def _is_instant(words: list) -> bool:
    """True only for a segment headed by echo/printf/true/: (allowlist)."""
    idx = head_index(words)
    return idx != -1 and words[idx] in INSTANT


def _backgrounded_exempt(command: str, configured: list) -> bool:
    """True when every top-level test list is backgrounded with a bare `&`
    and stdout to a file, with no `(){}` grouping, and every list after it
    is instant (echo/printf/true/:, no `$(`/backtick substitution). Any
    doubt -> False (the timeout stays required)."""
    try:
        scanned = _top_level_lists(command)
        if scanned is None:
            return False
        lists, bare = scanned
        source = mask_heredoc_bodies(command)
        seen_bg_test = False
        for lo, hi, term in lists:
            segs = segments(source[lo:hi])
            if segs is None:
                return False
            if seen_bg_test and (
                    "$(" in source[lo:hi] or "`" in source[lo:hi]
                    or not all(_is_instant(w) for _, w in segs)):
                return False
            if any(_is_test_segment(w, configured) for _, w in segs):
                piece = _PARAM_EXP_RE.sub("", bare[lo:hi])
                if (term != "&" or not _STDOUT_FILE_RE.search(piece)
                        or _GROUP_CHARS & set(piece)):
                    return False
                seen_bg_test = True
        return seen_bg_test
    except Exception:  # noqa: BLE001 - doubt keeps the timeout required
        return False


def _keeps_changes() -> bool:
    """True when this Claude Code is known to keep a hook's changed input."""
    found = _HARNESS_RE.match(os.environ.get("AI_AGENT", ""))
    return bool(found) and tuple(map(int, found.groups()[:3])) >= KEEPS_CHANGES_FROM


def _comes_back_equal(value) -> bool:
    """True when `value` is sure to be the same after json.dumps and the reader
    at the other end: no half of a surrogate pair, no number that a double
    cannot hold, no infinity or NaN."""
    if isinstance(value, str):
        return not any("\ud800" <= c <= "\udfff" for c in value)
    if isinstance(value, (int, float)):
        return -2**53 <= value <= 2**53
    if isinstance(value, dict):
        return all(_comes_back_equal(v) for pair in value.items() for v in pair)
    if isinstance(value, list):
        return all(map(_comes_back_equal, value))
    return value is None


def _changed_call(tool_input: dict) -> str:
    """The answer that sets the limit, or "" where any other part of the call
    could change on the way: Claude Code writes UTF-8, and Python reads stdin
    in the locale's encoding, so a command read otherwise is not the one sent."""
    try:
        if codecs.lookup(sys.stdin.encoding).name != "utf-8" or not _comes_back_equal(tool_input):
            return ""
        return json.dumps({"hookSpecificOutput": {
            "hookEventName": "PreToolUse",
            "updatedInput": {**tool_input, "timeout": TIMEOUT_FLOOR_MS},
            "additionalContext": SET_MSG,
        }})
    except Exception:  # noqa: BLE001 - in doubt the call is rejected, not passed
        return ""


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
    in_substitution = _substitution_runs_test(command, configured)
    if not in_substitution and not any(
            _is_test_segment(words, configured) for _, words in segs):
        return 0
    if not in_substitution and _backgrounded_exempt(command, configured):
        return 0
    timeout = tool_input.get("timeout")
    if timeout is not None:
        try:
            if int(timeout) >= TIMEOUT_FLOOR_MS:
                return 0
        except (TypeError, ValueError):
            return 0
    changed = _changed_call(tool_input) if _keeps_changes() else ""
    if changed:
        print(changed)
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
