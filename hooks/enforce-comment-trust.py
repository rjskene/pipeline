"""
PreToolUse hook - blocks Bash commands that read GitHub issue/PR *comments*
without routing through the trusted comment filter, and direct invocations of
fetch-issue-attachments.sh. This is defense-in-depth layer three for
comment-trust (#549): the helper (scripts/filter-trusted-comments.sh, #545)
hard-drops untrusted-author comment bytes; this hook steers callers toward it
so a forgetful skill or prompt-injection cannot smuggle raw untrusted comment
text into the agent's context via a bare `gh ... view --json ...comments...`.

Blocked (exit 2 + BLOCKED: stderr):
  - `gh issue view ... --json <fields>` where `comments` is one of the fields
  - `gh pr view ... --json <fields>`    where `comments` is one of the fields
    (both the `--json body,comments` and `--json=body,comments` forms)
  - `gh issue view ...` and `gh pr view ...` with `--comments` or its short
    form `-c`, also among other short options; `--comments=false` passes. A
    word in an option's place that cannot be read for certain counts as one
  - any command invoking `fetch-issue-attachments.sh`

Allowed (exit 0):
  - any command containing `filter-trusted-comments.sh` (the trusted helper
    itself shells out to `gh issue view --json body,comments`; checked FIRST)
  - `gh issue/pr view` whose `--json` fields do NOT include `comments`
  - everything else

Scope: decides from DEQUOTED SEGMENTS (hooks/command_mask.py: `segments()`,
depth-1 recursion into a `-c`/`eval` operand) rather than a whole-text regex,
so a raw form living only in a quoted/heredoc/pattern operand is not a
command; an unterminated quote falls back to the pre-#1321 whole-text scan
(`_legacy_scan`, fail closed, never fewer blocks). What passes those checks is
read a second time as the shell and `gh` read it (`_reads_comments_as_run`):
without shell comments, with an open quote closed, past redirections and
substitutions, and inside each substitution on its own. Known gaps,
accepted as out of this layer's contract scope (the helper remains the
hard-drop boundary): (1) `gh issue list` and `gh pr list` with the field
`comments` pass, because status runs save such a list to a file and only count
the comments; the field `reviews` passes too, because the helper does not read
reviews; (2) comments read through `gh api` are not blocked; (3) nor is an
option that only the run brings in: a word from a variable (`$ARGS`,
`${EMPTY}-c`), what a substitution prints, or xargs' input.
"""
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from subagent_log_utils import read_event_stdin  # noqa: E402
from command_mask import (  # noqa: E402
    segments, head_index, substitutions, mask_heredoc_bodies, _scan, _shell_input,
)
try:  # #1352 fail-open: a partial hook install (e.g. a legacy
    # subtree copy missing this file) must never crash a guard hook.
    from _deny_log import log_denial  # noqa: E402
except ImportError:
    def log_denial(*_args, **_kwargs):  # noqa: E302
        pass

HELPER = "filter-trusted-comments.sh"
_SHELL_BASENAMES = {"bash", "sh", "zsh", "dash", "ksh", "source", "."}

HELPER_HINT = (
    "Read issue/PR comments through `scripts/filter-trusted-comments.sh "
    "<N>` instead - it hard-drops comment bytes from untrusted authors "
    "before they reach your context (see #545 / #549). Raw "
    "`--json ...comments...` reads and direct fetch-issue-attachments.sh "
    "calls bypass that trust filter."
)

ATTACH_HINT = (
    "Ingest attachments through `scripts/filter-trusted-comments.sh "
    "fetch-attachments <N>` instead - the sanctioned wrapper that this hook "
    "allows by presence (#1340)."
)


def _basename(word):
    return word.strip("\"'").rsplit("/", 1)[-1]


def _json_field_list(command):
    """Return the comma-split `--json` field list, or None if absent.
    Handles both `--json body,comments` and `--json=body,comments`.
    Used only by `_legacy_scan` (whole-text, unterminated-quote fallback)."""
    m = re.search(r"--json[=\s]+([A-Za-z0-9_,]+)", command)
    if not m:
        return None
    return [f.strip() for f in m.group(1).split(",") if f.strip()]


def _reads_comments(words):
    """True iff `words` is a `gh issue|pr view` segment with `comments`
    in any of its `--json` field lists."""
    i = head_index(words)
    if i == -1 or _basename(words[i]) != "gh":
        return False
    if words[i + 1:i + 3] not in (["issue", "view"], ["pr", "view"]):
        return False
    return _json_comments(words[i + 3:])


def _json_comments(args):
    """True iff any `--json` field list of `args` includes `comments`: `gh` joins
    them. A redirection glued to a list (`comments>out.json`) is no part of it."""
    for j, w in enumerate(args):
        if w == "--json":
            fields_str = args[j + 1] if j + 1 < len(args) else ""
        elif w.startswith("--json="):
            fields_str = w[len("--json="):]
        else:
            continue
        fields = re.split(r"[<>]", fields_str, maxsplit=1)[0].split(",")
        if "comments" in (f.strip() for f in fields):
            return True
    return False


def _end_of(word, i):
    """Where the `{` or `(` at `word[i]` is closed, or the end of `word`."""
    left, depth = word[i], 0
    for k in range(i, len(word)):
        depth += (word[k] == left) - (word[k] == "})"[left == "("])
        if not depth:
            return k
    return len(word)


def _may_become_option(word):
    """True when the shell can make a comments option of `word`, which does not
    start with a dash. Only the start of a word can: an escape in $'...', a list
    in braces, or an option inside `${...}`. A variable and a substitution are
    taken for what they stand for, so `${N}-checks.json` is a file name."""
    if re.search(r"\$\{?IFS\b", word):
        return True
    while word:
        if word.startswith("${"):
            end = _end_of(word, 1)
            # `${N:-current}`, `${V:+-c}`, `${V/x/-c}`: what may come in its place
            other = re.match(r"(?:\w+|[^\w\s])(?:\[[^]]*\])?(?::?[-+=]|/.*/)(.*)", word[2:end], re.S)
            if other and (_may_become_option(other[1]) or re.fullmatch(
                    r"-(?:-comments|[A-Za-z]*c[A-Za-z]*)(?:=.*)?", other[1], re.S)):
                return True
            word = word[end + 1:]
        elif word.startswith("$("):
            word = word[_end_of(word, 1) + 1:]
        elif word.startswith("`"):
            word = word[1:].partition("`")[2]
        elif re.match(r"\$[\w@*#?!$]", word):
            word = re.sub(r"\$(?:\w+|.)", "", word, count=1)
        else:
            return bool(re.match(r"\$?\\[0-9xuU]|\$-|\{(?:.*,)?-", word, re.S))
    return False


def _comments_option(args):
    """True when `args`, the words after `gh issue|pr view`, ask for comments,
    or hold a word in an option's place that cannot be read for certain."""
    is_value = False
    for w in args:
        was_value, is_value = is_value, False
        if w.startswith("--"):
            name, _, value = w.partition("=")
            if name == "--comments" and value != "false":
                return True
            if not was_value:
                if not re.fullmatch(r"--[a-z-]*", name):
                    return True
                is_value = w in ("--jq", "--template", "--json", "--repo")
        elif w.startswith("-"):
            if re.fullmatch(r"-[A-Za-z]*c[A-Za-z]*", w):
                return True
            for k, letter in enumerate(w[1:], 2):
                if letter in "qtR":  # the rest is its value, else the next word
                    is_value = not was_value and k == len(w)
                    break
                if letter == "c" and w[k:] != "=false":
                    return True
                if not letter.isalpha() and not was_value:
                    return True
                if w[k:k + 1] == "=":  # a value belongs to the letter before it
                    break
        elif not was_value and _may_become_option(w):
            return True
    return False


def _view_args(words):
    """The words after `gh` of each `gh issue|pr view` in a segment, without
    those two. `gh` need not come first (`xargs -I {} gh`, `find -exec gh`) and
    takes options before `view` too; a word from a variable may be `gh`."""
    if words and _basename(words[0]) in ("echo", "printf"):
        return
    for i, w in enumerate(words):
        if w.startswith("#"):
            return
        if _basename(w) not in ("gh", "gh.exe") and "$" not in w:
            continue
        names, after_option = [], False
        for j in range(i + 1, len(words)):
            if words[j].startswith("-"):
                after_option = True
            elif words[j] in (("view",) if names else ("issue", "pr")):
                names.append(j)
                after_option = False
                if len(names) == 2:
                    yield [x for k, x in enumerate(words[i + 1:], i + 1) if k not in names]
                    break
            elif after_option:
                after_option = False
            else:
                break


def _closed(text):
    """`text` without its shell comments and with an open quote closed, so that
    _scan can read it; quotes are read as _scan reads them."""
    out, quote, i = [], "", 0
    while i < len(text):
        ch = text[i]
        if ch == "\\" and quote != "'":
            if i + 1 < len(text):
                out.append(text[i:i + 2])
            i += 2
            continue
        if quote:
            if ch == quote[-1]:
                quote = ""
        elif text.startswith("$'", i):
            quote = "$'"
            out.append("$")
            i += 1
        elif ch in "\"'":
            quote = ch
        elif ch == "#" and (i == 0 or text[i - 1] in " \t\n;&|()"):
            while i < len(text) and text[i] != "\n":
                i += 1
            continue
        out.append(text[i])
        i += 1
    return "".join(out) + quote[-1:]


def _in_one_piece(text, inner):
    """`text` with each of its substitutions `inner` as one word and without the
    `&` and `|` of a redirection, at which _scan would end the command."""
    for sub in sorted(set(inner), key=len, reverse=True):
        for left, right in (("$(", ")"), ("<(", ")"), (">(", ")"), ("`", "`")):
            text = text.replace(left + sub + right, "$_")
    return re.sub(r"[<>]&|&>|>\|", "> ", text)


def _reads_comments_as_run(command):
    """The form in which any `gh issue|pr view` that `command` runs reads
    comments, or None. Every reading of a text counts, so that a wrong one hides
    nothing that another one shows."""
    if "view" not in re.sub(r"\\\n|[\\\"']", "", command):
        return None  # most commands: spares them the readings below
    texts = [command]
    for text in texts:  # grows by the texts that the shell runs in turn
        masked = mask_heredoc_bodies(text)
        closed = _closed(masked)
        inner = substitutions(text) + substitutions(closed)  # a heredoc body holds some too
        for reading in (_in_one_piece(masked, inner), _in_one_piece(closed, inner)):
            scanned = _scan(reading, unescape=True)
            for _, words in scanned[0] if scanned else []:
                for args in _view_args(words):
                    if _json_comments(args):
                        return "--json ...comments..."
                    if _comments_option(args):
                        return "--comments"
                inner.append(_shell_input(words))
        texts += [t for t in dict.fromkeys(inner) if t and t not in texts]
    return None


def _invokes_attachments(words):
    """True iff `words`' command word (or, for a shell-headed segment, its
    first non-flag operand) basenames to fetch-issue-attachments.sh."""
    i = head_index(words)
    if i == -1:
        return False
    candidates = [words[i]]
    if _basename(words[i]) in _SHELL_BASENAMES:
        nxt = next((w for w in words[i + 1:] if not w.startswith("-")), None)
        if nxt is not None:
            candidates.append(nxt)
    return any(_basename(c) == "fetch-issue-attachments.sh" for c in candidates)


def _deny_form(form, command, tool_name, session_id):
    reason = (
        f"BLOCKED: raw `gh ... view {form}` bypasses "
        "the comment-trust filter.\n" + HELPER_HINT
    )
    print(reason, file=sys.stderr)
    log_denial("enforce-comment-trust", tool_name, reason, command,
                session_id=session_id)
    return 2


def _legacy_scan(command: str, tool_name: str = "Bash", session_id=None) -> int:
    """Pre-#1321 whole-text scan - used ONLY when segments() cannot parse the
    command (unterminated quote). Fail closed: never fewer blocks than
    before #1321."""
    if re.search(r"\bgh\s+(?:issue|pr)\s+view\b", command):
        fields = _json_field_list(command)
        if fields and "comments" in fields:
            return _deny_form("--json ...comments...", command, tool_name, session_id)
        if re.search(r"\bgh\s+(?:issue|pr)\s+view\b.*--comments(?!=false\b)(?![\w-])", command, re.S):
            return _deny_form("--comments", command, tool_name, session_id)
    if "fetch-issue-attachments.sh" in command:
        reason = (
            "BLOCKED: direct `fetch-issue-attachments.sh` bypasses the "
            "comment-trust filter.\n" + ATTACH_HINT + "\n" + HELPER_HINT
        )
        print(reason, file=sys.stderr)
        log_denial("enforce-comment-trust", tool_name, reason, command,
                    session_id=session_id)
        return 2
    return 0


def main():
    data = read_event_stdin()
    command = data.get("tool_input", {}).get("command", "")
    if not command:
        return 0

    tool_name = data.get("tool_name", "Bash")
    session_id = data.get("session_id")

    # Allow-by-presence FIRST, on the RAW text (Case H): the trusted helper
    # internally runs `gh issue view --json body,comments`, so its own
    # command string (and any pipeline routing through it) must pass before
    # the bypass checks below.
    if HELPER in command:
        return 0

    segs = segments(command)
    if segs is None:
        rc = _legacy_scan(command, tool_name=tool_name, session_id=session_id)
        if rc:
            return rc

    for _, words in segs or []:
        if _reads_comments(words):
            return _deny_form("--json ...comments...", command, tool_name, session_id)
        if _invokes_attachments(words):
            reason = (
                "BLOCKED: direct `fetch-issue-attachments.sh` bypasses the "
                "comment-trust filter.\n" + ATTACH_HINT + "\n" + HELPER_HINT
            )
            print(reason, file=sys.stderr)
            log_denial("enforce-comment-trust", tool_name, reason, command,
                        session_id=session_id)
            return 2

    form = _reads_comments_as_run(command)
    if form:
        return _deny_form(form, command, tool_name, session_id)
    return 0


if __name__ == "__main__":
    sys.exit(main())
