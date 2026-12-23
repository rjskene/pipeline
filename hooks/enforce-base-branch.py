"""
PreToolUse hook — ensures all PRs target the worktree's configured base
branch or the next-integration branch.

EXPECTED_BASE is resolved at hook-invocation time by reading
``$CLAUDE_PROJECT_DIR/.claude/base-branch`` (written by
setup-worktree.sh). If that file is missing, empty, or unreadable, the
hook falls back to ``PIPELINE_BASE_BRANCH`` read from
``$CLAUDE_PROJECT_DIR/pipeline.config`` (default ``"main"``). This lets
a worktree cut from ``next`` (or any other non-default base) correctly
gate its own ``gh pr create`` calls.

NEXT_BRANCH is ``PIPELINE_NEXT_BRANCH``: ``pipeline.config`` first, then
the environment, then ``"next"``; an empty value counts as unset. It is
accepted from any checkout, because issues with the next label are routed
there. The hook does not read the issue: auto-merge-gate.sh refuses to
merge into that branch for an issue that is not routed there.

Strict allowlist: blocks ``gh pr create`` unless it explicitly uses
``--base`` with EXPECTED_BASE or NEXT_BRANCH. Also blocks
``gh pr edit --base <X>`` for any other ``X`` (defense-in-depth against
post-creation retargeting); ``gh pr edit`` without ``--base`` is
unaffected because it represents a title/body-only edit. The short form
``-B <X>`` is held to the same branches, but ``gh pr create`` still needs
the long flag. ``gh pr new`` is gh's alias of ``gh pr create``. A command
in ``$(...)`` or in backticks is held to the same rules, also inside double
quotes, in the text given to ``bash -c`` or ``eval``, and in a heredoc whose
delimiter is not quoted or that a shell reads, because the shell runs it there.

Release promotion lane (#1356): a narrow exception admits the
``staging`` -> ``main`` release promotion PR. ``gh pr create`` is
allowed when ``--base`` equals ``PIPELINE_RELEASE_BRANCH`` (read from
``pipeline.config``, default ``"main"``) AND ``--head`` is present and
equals ``EXPECTED_BASE``. A missing ``--head``, or a ``--head`` other
than the configured base branch, still denies. This lane is
segment-only: ``_legacy_scan`` (the unparseable-command fallback) never
extracts ``--head`` and so can never admit a promotion PR.
"""
import os
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from _pipeline_config import read as _read_config  # noqa: E402
from subagent_log_utils import read_event_stdin  # noqa: E402
from command_mask import segments, substitutions, head_index  # noqa: E402
try:  # #1352 fail-open: a partial hook install (e.g. a legacy
    # subtree copy missing this file) must never crash a guard hook.
    from _deny_log import log_denial  # noqa: E402
except ImportError:
    def log_denial(*_args, **_kwargs):  # noqa: E302
        pass


def _resolve_expected_base() -> str:
    root = Path(os.environ.get("CLAUDE_PROJECT_DIR", os.getcwd()))
    meta = root / ".claude" / "base-branch"
    try:
        value = meta.read_text().strip()
    except OSError:
        value = ""
    if value:
        return value
    return _read_config("PIPELINE_BASE_BRANCH", "main", project_dir=root)


EXPECTED_BASE = _resolve_expected_base()


def _resolve_release_branch() -> str:
    # #1356 release lane. Config-file only (same source as the
    # EXPECTED_BASE fallback); no env override, no .claude/ metadata file.
    root = Path(os.environ.get("CLAUDE_PROJECT_DIR", os.getcwd()))
    return _read_config("PIPELINE_RELEASE_BRANCH", "main", project_dir=root)


RELEASE_BRANCH = _resolve_release_branch()


def _resolve_next_branch() -> str:
    """Return the next-integration branch, or "" when it is named like the
    release branch: that name must not open the release lane. An empty
    release setting counts as "main" here."""
    root = Path(os.environ.get("CLAUDE_PROJECT_DIR", os.getcwd()))
    value = (_read_config("PIPELINE_NEXT_BRANCH", project_dir=root).strip()
             or os.environ.get("PIPELINE_NEXT_BRANCH", "").strip()
             or "next")
    return "" if value == (RELEASE_BRANCH.strip() or "main") else value


NEXT_BRANCH = _resolve_next_branch()

ACCEPTED_BASES = [EXPECTED_BASE]
if NEXT_BRANCH and NEXT_BRANCH != EXPECTED_BASE:
    ACCEPTED_BASES.append(NEXT_BRANCH)


def _extract_head(words):
    """Return the --head value (`--head X` / `--head=X`), or None."""
    for j, w in enumerate(words):
        if w == "--head":
            return words[j + 1] if j + 1 < len(words) else None
        if w.startswith("--head="):
            return w[len("--head="):]
    return None


def _is_release_promotion(actual_base, actual_head):
    """#1356: base == RELEASE_BRANCH AND head == EXPECTED_BASE. A missing
    --head never qualifies (gh would default the head to the current
    branch)."""
    if actual_head is None:
        return False
    return actual_base == RELEASE_BRANCH and actual_head.strip("'\"") == EXPECTED_BASE


# Treat the unexpanded $PIPELINE_BASE_BRANCH token as the configured base
# (#1323). skills/execute-issue-plan/SKILL.md prescribes
# `--base "$PIPELINE_BASE_BRANCH"` — quoted but unexpanded in the command
# TEXT the hook sees. The two token forms are assembled by concatenation on
# purpose: tests/test-plugin-hooks-runtime-config.sh greps this file for the
# braced `${...}` placeholder form (legacy .template-substitution guard) and
# must not misfire on a Python string literal.
_BASE_VAR = "PIPELINE_BASE_BRANCH"


def _basename(word: str) -> str:
    return word.strip("\"'").rsplit("/", 1)[-1]


def _next_subcommand(words, i):
    """Return the index of the first word from ``i`` on that is neither a
    flag nor a flag's value, as gh finds its subcommand: `--flag` and `-f`
    take the next word, `--flag=x`, `-f=x` and `-fx` do not."""
    while i < len(words) and words[i].startswith("-"):
        w = words[i]
        joined = "=" in w or (len(w) > 2 and not w.startswith("--"))
        i += 1 if joined or w in ("-h", "--help") else 2
    return i


_KINDS = {"create": "create", "new": "create", "edit": "edit"}


def _pr_command_kind(words):
    """Return "create" | "edit" | None for a dequoted-words segment whose
    head word (after NAME= assignments / reserved words / wrapper words,
    per command_mask.head_index()) is `gh`, followed by `pr`, followed by
    `create`, its alias `new`, or `edit`. Flags may stand before either, as
    in `gh pr -R <repo> edit`."""
    i = head_index(words)
    if i == -1 or _basename(words[i]).replace("\\", "") != "gh":  # `\gh` runs gh too
        return None
    i = _next_subcommand(words, i + 1)
    if words[i:i + 1] != ["pr"]:
        return None
    i = _next_subcommand(words, i + 1)
    return _KINDS.get(words[i]) if i < len(words) else None


def _extract_base(words):
    """Return the --base value from a segment's dequoted words (both
    `--base X` and `--base=X` forms), or None if absent."""
    for j, w in enumerate(words):
        if w == "--base":
            return words[j + 1] if j + 1 < len(words) else None
        if w.startswith("--base="):
            return w[len("--base="):]
    return None


# `-B X`, `-B=X`, `-BX`, also after gh's flags without a value (`-dB X`), and the long flag.
_ANY_BASE = re.compile(r"(?:-[defw]*B=?|--base=|--base$)(.*)", re.DOTALL)


def _extract_all_bases(words):
    """Return every value given with -B or --base."""
    values = []
    for j, w in enumerate(words):
        match = _ANY_BASE.fullmatch(w)
        if match:
            values.append(match.group(1) or "".join(words[j + 1:j + 2]))
    return values


def _decide(kind, actual_base, actual_head=None):
    """Return (exit_code, message_or_None) for a matched `gh pr create|edit`
    segment. Preserves the long-standing decision semantics: missing --base
    on `create` is FATAL; a --base mismatch (after resolving the #1323
    $PIPELINE_BASE_BRANCH token) is blocked unless it is the #1356 release
    promotion lane; `edit` without --base is a title/body-only edit and is
    allowed."""
    use = " or ".join(f"--base {b}" for b in ACCEPTED_BASES)
    if actual_base is None:
        if kind == "create":
            # Without --base, `gh pr create` silently falls back to the
            # repo's default branch on GitHub.
            return 2, (
                f"BLOCKED: PRs must explicitly use {use}. "
                f"Without --base, `gh pr create` defaults to the repo's default branch on GitHub."
            )
        return 0, None

    actual_base = actual_base.strip("'\"")

    # If PIPELINE_BASE_BRANCH is unset in the hook's env, the token is
    # equal-by-construction (the shell expands it from the same
    # pipeline.config EXPECTED_BASE was resolved from) and is allowed. If it
    # IS exported, check THAT value like a literal one — an exported
    # override that names no accepted branch still denies.
    if actual_base in ("$" + _BASE_VAR, "${" + _BASE_VAR + "}"):
        env_value = os.environ.get(_BASE_VAR)
        actual_base = EXPECTED_BASE if env_value is None else env_value

    if actual_base not in ACCEPTED_BASES:
        if _is_release_promotion(actual_base, actual_head):
            return 0, None
        subcommand = "gh pr create" if kind == "create" else "gh pr edit"
        hint = ""
        if actual_base == RELEASE_BRANCH:
            hint = (f" Release promotion is the only exception: "
                    f"--base {RELEASE_BRANCH} --head {EXPECTED_BASE}.")
        names = " or ".join(f"'{b}'" for b in ACCEPTED_BASES)
        return 2, (
            f"BLOCKED: `{subcommand}` must target {names}, not '{actual_base}'. "
            f"Use {use}.{hint}"
        )
    return 0, None


# `gh pr create|new|edit` in unparsed text, with flags and their values before `pr` or after it.
_FLAGS = r"(?:\s+['\"]?-\S*(?:\s+(?!['\"]?-)\S+)?)*"
_PR_COMMAND = re.compile(rf"\bgh{_FLAGS}\s+pr{_FLAGS}\s+(create|new|edit)\b")


def _legacy_scan(command: str, tool_name: str = "Bash", session_id=None) -> int:
    """Pre-#1327 whole-text scan — used ONLY when segments() cannot parse
    the command (unterminated quote). Fail closed: never fewer blocks than
    before #1327."""
    text = re.sub(r"\\\r?\n", "", command)  # a line continuation, as the shell joins it
    found = list(_PR_COMMAND.finditer(text))
    if not found:
        return 0
    is_create = any(_KINDS[m.group(1)] == "create" for m in found)

    match = re.search(r"--base[=\s]+(\S+)", text)
    actual_base = match.group(1) if match else None
    kind = "create" if is_create else "edit"

    # #1356: no head extraction here — the release lane is segment-only;
    # legacy stays fail-closed.
    rc, message = _decide(kind, actual_base)
    if rc == 0:
        # Every -B and --base from the first such command to the end of the text: without a
        # parse nothing tells where the command ends, so a `grep -B 3` after it denies too.
        rest = text[found[0].start():]
        for value in re.findall(r"[\s'\"](?:-[defw]*B|--base\b)['\"=\s]*(\S+)", rest):
            rc, message = _decide("edit", value)
            if rc != 0:
                break
    if message:
        print(message, file=sys.stderr)
    if rc != 0:
        log_denial("enforce-base-branch", tool_name, message or "", command,
                    session_id=session_id)
    return rc


def main() -> int:
    data = read_event_stdin()
    command = data.get("tool_input", {}).get("command", "")
    if not command:
        return 0

    tool_name = data.get("tool_name", "Bash")
    session_id = data.get("session_id")

    segs = []
    for text in [command, *substitutions(command)]:
        parsed = segments(text)
        if parsed is None:
            return _legacy_scan(command, tool_name=tool_name, session_id=session_id)
        segs += parsed

    for _, words in segs:
        kind = _pr_command_kind(words)
        if kind is None:
            continue
        head = _extract_head(words)
        rc, message = _decide(kind, _extract_base(words), head)
        # gh takes the last of several, so each must name an accepted branch.
        for value in _extract_all_bases(words):
            if rc == 0:
                rc, message = _decide("edit", value, head)
        if rc != 0:
            if message:
                print(message, file=sys.stderr)
            log_denial("enforce-base-branch", tool_name, message or "", command,
                        session_id=session_id)
            return rc

    return 0


if __name__ == "__main__":
    sys.exit(main())
