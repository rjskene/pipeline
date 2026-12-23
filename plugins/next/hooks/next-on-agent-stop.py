"""
SubagentStop hook for every `pipeline-next:` agent. It does two things.

1. The dispatch record. One JSON line for each agent in
   .claude/scratch/pipeline-next/dispatches.jsonl under the main checkout: what the
   PN-DISPATCH line asked for against the model and effort the agent ran with. An agent
   that is sent back to work stops more than once and still gets one line.

2. The check loop, for `pipeline-next:executor` in all its jobs. It runs next-check.sh:
     green              exit 0
     red                exit 2, the end of the check's log on stderr, so the agent
                        works on. The same text goes out as a JSON block: with an empty
                        stdout the harness takes "No such file" or "can't open" in
                        stderr for a missing hook and lets the agent stop
     red, last try      exit 0; the agent may stop and the receipt stays red
     error              exit 0; no executor can repair it
   PIPELINE_NEXT_CHECK_RETRY_MAX (3) is the number of checks one agent gets, counted by
   agent_id in agent-<id>.json. Each red receipt gets `tries` and `agent_id` added. How
   many checks a loop took that ended green goes to green-loops.jsonl; no run reads it.

The PN-DISPATCH line is the first line of the agent's prompt, which prompt_line finds in
agent_transcript_path. Its issue and worktree are checked before use, and the event's
`cwd` is never trusted.

Never exit 1, which the harness shows to nobody. Anything unexpected exits 0 with a
message on stderr and as a systemMessage, and leaves no green receipt:
next-verify-executor.sh then runs the check itself.
"""
import json
import os
import re
import subprocess
import sys
from datetime import datetime, timezone
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
try:
    from _deny_log import log_denial  # noqa: E402
except ImportError:
    def log_denial(*_args, **_kwargs):  # noqa: E302
        pass

PREFIX = "pipeline-next:"
CHECKED = PREFIX + "executor"
RETRY_MAX = 3
# The harness cuts a long stderr in the middle. The whole message stays under 12,000.
TAIL_CHARS = 10000
FAMILIES = ("haiku", "sonnet", "opus", "fable")
# A value runs up to the next ` key=`, so a path may hold spaces.
FIELD_RE = re.compile(r"(?:^| )([a-z_]+)=(.*?)(?= [a-z_]+=|$)")
CHECK_RE = re.compile(r"^CHECK=(green|red|error) issue=#\d+ head=\S+ log=(.*)$", re.M)


said = []
reply = {}  # what goes to stdout at the end, as one JSON object


def say(message: str) -> None:
    """Tell the user. On exit 0 the harness shows a systemMessage and no stderr; the
    messages go out as one JSON object at the end."""
    said.append("next-on-agent-stop: " + message)
    print(said[-1], file=sys.stderr)


# --- What was dispatched and what ran ----------------------------------------------

def prompt_line(entry):
    """The first line of the agent's prompt, or None when this entry is not the prompt.
    The prompt is the first `user` entry that is not `isMeta`. Attachments may come before
    it: the harness puts in what was queued in the session that called the agent.
    next-agent-guard.py uses this too."""
    if not isinstance(entry, dict) or entry.get("type") != "user" or entry.get("isMeta"):
        return None
    message = entry.get("message")
    content = message.get("content") if isinstance(message, dict) else None
    if isinstance(content, list):
        content = "\n".join(b["text"] for b in content
                            if isinstance(b, dict) and isinstance(b.get("text"), str))
    return content.lstrip().split("\n", 1)[0].rstrip() if isinstance(content, str) else ""


def read_transcript(path: str):
    """(first line of the prompt, last model that answered); empty where unknown."""
    first, model = None, ""
    try:
        with open(path, encoding="utf-8", errors="replace") as f:
            for raw in f:
                if first is not None and '"assistant"' not in raw:
                    continue
                try:
                    entry = json.loads(raw)
                except ValueError:
                    continue
                if first is None:
                    first = prompt_line(entry)
                if isinstance(entry, dict) and entry.get("type") == "assistant":
                    message = entry.get("message")
                    name = message.get("model") if isinstance(message, dict) else None
                    if isinstance(name, str) and name and not name.startswith("<"):
                        model = name
    except OSError:
        pass
    return first or "", model


def parse_dispatch(line: str):
    """The fields of a valid PN-DISPATCH line, else None."""
    if not line.startswith("PN-DISPATCH "):
        return None
    pairs = FIELD_RE.findall(line[len("PN-DISPATCH "):])
    fields = dict(pairs)
    if len(fields) != len(pairs) or fields.get("v") != "1" or not fields.get("role"):
        return None
    issue = fields.get("issue", "")
    # A repro may run before there is an issue.
    if not re.fullmatch(r"[1-9][0-9]{0,9}", issue) and (issue, fields["role"]) != ("0", "repro"):
        return None
    return fields


def same_model(requested: str, actual: str) -> bool:
    """`opus` is any opus model; a full id is that id, whatever its date or variant."""
    requested, actual = requested.lower(), actual.lower()
    if requested in FAMILIES:
        return requested in re.split(r"[^a-z0-9]+", actual)

    def plain(name):
        name = re.sub(r"\[[^]]*\]$", "", name)
        return re.sub(r"-\d{8}$", "", name)
    return plain(requested) == plain(actual)


def build_record(event: dict, fields: dict, model: str) -> dict:
    effort = event.get("effort")
    effort = effort.get("level") if isinstance(effort, dict) else effort
    effort = effort if isinstance(effort, str) else ""
    asked_model, asked_effort = fields.get("model", ""), fields.get("effort", "")
    match = "unknown"
    if model and effort:
        match = same_model(asked_model, model) and asked_effort.lower() == effort.lower()
    attempt = fields.get("attempt", "")
    return {
        "v": 1,
        "ts": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "session": str(event.get("session_id") or ""),
        "agent_id": str(event.get("agent_id") or ""),
        "role": fields["role"],
        "issue": int(fields["issue"]),
        "attempt": int(attempt) if re.fullmatch(r"[0-9]{1,9}", attempt) else attempt,
        "task": fields.get("task", ""),
        "reason": fields.get("reason", ""),
        "requested_model": asked_model,
        "requested_effort": asked_effort,
        "actual_model": model,
        "actual_effort": effort,
        "match": match,
    }


def append_record(path: Path, record: dict) -> None:
    """Append under a lock, unless this agent has its line already."""
    from subagent_log_utils import fcntl
    path.parent.mkdir(parents=True, exist_ok=True)
    with open(path, "a+", encoding="utf-8") as f:
        if fcntl is not None:
            fcntl.flock(f.fileno(), fcntl.LOCK_EX)
        f.seek(0)
        text = f.read()
        for line in text.splitlines():
            try:
                old = json.loads(line)
            except ValueError:
                continue
            if (isinstance(old, dict) and record["agent_id"]
                    and old.get("agent_id") == record["agent_id"]
                    and old.get("session") == record["session"]):
                return
        # A writer that was killed may have left half a line.
        start = "\n" if text and not text.endswith("\n") else ""
        f.write(start + json.dumps(record, ensure_ascii=False) + "\n")
        f.flush()  # before the lock goes with the file


# --- The project --------------------------------------------------------------------

def git(folder, *args) -> str:
    out = subprocess.run(["git", "-C", str(folder), *args],
                         capture_output=True, text=True, timeout=60)
    return out.stdout.strip() if out.returncode == 0 else ""


def main_checkout() -> Path:
    root = os.environ.get("PIPELINE_PROJECT_ROOT")
    if root:
        return Path(root).resolve()
    start = os.environ.get("CLAUDE_PROJECT_DIR") or os.getcwd()
    common = git(start, "rev-parse", "--path-format=absolute", "--git-common-dir")
    return (Path(common).parent if common else Path(start)).resolve()


def checked_worktree(main: Path, value: str):
    """The worktree of the dispatch line if it is one of this project's, else None."""
    if not value.startswith("/"):
        return None
    path = Path(value).resolve()
    if (main / ".claude" / "worktrees").resolve() not in path.parents:
        return None
    # A plain folder there would make git answer for the checkout around it.
    if git(path, "rev-parse", "--show-toplevel") != str(path):
        return None
    return path


def retry_max(main: Path) -> int:
    value = os.environ.get("PIPELINE_NEXT_CHECK_RETRY_MAX")
    if value is None:
        import _pipeline_config
        value = _pipeline_config.read("PIPELINE_NEXT_CHECK_RETRY_MAX", project_dir=main)
    m = re.match(r"[\"']?0*([1-9][0-9]{0,3})(?![0-9])", value.strip())
    return int(m.group(1)) if m else RETRY_MAX


# --- The check loop -----------------------------------------------------------------

def write_json(path: Path, data: dict) -> None:
    tmp = path.with_name(".%s.%d" % (path.name, os.getpid()))
    tmp.write_text(json.dumps(data) + "\n", encoding="utf-8")
    os.replace(tmp, path)


def log_tail(path: str) -> str:
    with open(path, "rb") as f:
        f.seek(0, os.SEEK_END)
        f.seek(max(0, f.tell() - 4 * TAIL_CHARS))
        text = f.read().decode("utf-8", errors="replace").replace("\0", "")
    return text if len(text) <= TAIL_CHARS else "[...]\n" + text[-TAIL_CHARS:]


def green_loop(state: Path, counter: Path, event: dict, issue: str) -> None:
    """One line for a loop that ended green, with the green check counted. Not in the receipt:
    later checks write that anew. Nothing depends on the line, so a failure is silent."""
    try:
        red = json.loads(counter.read_text(encoding="utf-8"))["tries"] if counter.exists() else 0
        line = json.dumps({
            "session": str(event.get("session_id") or ""), "agent_id": str(event["agent_id"]),
            "issue": int(issue), "tries": int(red) + 1})
        with open(state / "green-loops.jsonl", "a", encoding="utf-8") as f:
            f.write(line + "\n")
    except (OSError, ValueError, KeyError, TypeError):
        pass


def check_loop(event: dict, fields: dict, main: Path, state: Path) -> int:
    issue = fields["issue"]
    worktree = checked_worktree(main, fields.get("worktree", ""))
    if worktree is None or issue == "0":
        say("issue #%s was not checked: %r is not a worktree under %s/.claude/worktrees."
            % (issue, fields.get("worktree", "")[:200], main))
        return 0
    agent = re.sub(r"[^A-Za-z0-9_-]", "_", str(event.get("agent_id") or ""))[:100]
    if not agent:
        # Without an id the tries cannot be counted, and the agent could be held for ever.
        say("issue #%s was not checked: the event has no agent_id." % issue)
        return 0

    env = dict(os.environ, PIPELINE_PROJECT_ROOT=str(main))
    run = subprocess.run(
        ["bash", str(HERE.parent / "scripts" / "next-check.sh"), issue, str(worktree)],
        cwd=str(main), env=env, stdin=subprocess.DEVNULL, capture_output=True, text=True,
        errors="replace")
    found = CHECK_RE.search(run.stdout)
    if not found:
        say("issue #%s: next-check.sh gave no result (exit %d): %s"
            % (issue, run.returncode, (run.stderr or run.stdout).strip()[-500:]))
        return 0
    check, log = found.groups()
    counter = state / ("agent-%s.json" % agent)
    if check == "green":
        green_loop(state, counter, event, issue)
        counter.unlink(missing_ok=True)
        return 0
    if check == "error":
        say("issue #%s: the check could not run: %s"
            % (issue, run.stderr.strip()[-500:] if log == "none" else "see " + log))
        return 0

    tries = 1
    if counter.exists():
        tries += int(json.loads(counter.read_text(encoding="utf-8"))["tries"])
    write_json(counter, {"tries": tries, "issue": int(issue)})
    receipt = state / ("check-%s.json" % issue)
    write_json(receipt, dict(json.loads(receipt.read_text(encoding="utf-8")),
                             tries=tries, agent_id=agent))
    cap = retry_max(main)
    if tries >= cap:
        say("issue #%s: the check is still red after %d of %d tries, see %s"
            % (issue, tries, cap, log))
        return 0
    message = (
        "The check of issue #%s is red (try %d of %d), so you cannot stop yet. Fix the "
        "cause, commit, push, then stop again; the check runs again when you do. If a "
        "locked file was changed, restore it to the acceptance commit's version: a locked "
        "test is never edited, skipped or deleted. The end of %s:\n\n%s"
        % (issue, tries, cap, log, log_tail(log)))
    log_denial("next-on-agent-stop", "SubagentStop", message, session_id=event.get("session_id"))
    print(message, file=sys.stderr)
    reply.update(decision="block", reason=message)
    return 2


def main() -> int:
    from subagent_log_utils import read_event_stdin
    event = read_event_stdin()
    if not isinstance(event, dict) or not event:
        say("the event could not be read; nothing was recorded or checked.")
        return 0
    agent_type = str(event.get("agent_type") or "")
    if not agent_type.startswith(PREFIX):
        return 0
    first, model = read_transcript(str(event.get("agent_transcript_path") or ""))
    fields = parse_dispatch(first)
    if fields is None:
        say("%s has no valid PN-DISPATCH line; nothing was recorded or checked." % agent_type)
        return 0
    root = main_checkout()
    state = root / ".claude" / "scratch" / "pipeline-next"
    fallback = event.get("model")
    record = build_record(event, fields, model or (fallback if isinstance(fallback, str) else ""))
    try:
        append_record(state / "dispatches.jsonl", record)
    except OSError as e:  # the check matters more than the record
        say("the dispatch record was not written: %s" % e)
    if agent_type != CHECKED:
        return 0
    return check_loop(event, fields, root, state)


if __name__ == "__main__":
    try:
        code = main()
    except Exception as e:  # noqa: BLE001 - never exit 1, never hold the agent
        say("unexpected error, the agent was not checked: %s: %s" % (type(e).__name__, e))
        code = 0
    if said:
        reply["systemMessage"] = "\n".join(said)
    if reply:
        print(json.dumps(reply))
    sys.exit(code)
