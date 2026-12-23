#!/usr/bin/env python3
"""session-guard.py -- agent-topology guard (dogfood-only).

Enforces docs/dev-structure.md for sessions of this repository: rules G1-G9 and
the SessionStart notice. Registered in .claude/settings.json on PreToolUse,
SubagentStop and SessionStart, never in the published plugin manifest.

INERT unless <main checkout>/.claude/scratch/dev/guard.on exists, so the evolve
clone, the calibration sandbox, CI and other clones are unaffected.

A deny exits 2 with one line on stderr that names the right way, and is appended
to hook-denials.jsonl through hooks/_deny_log.py. Everything unexpected -- a
malformed event, an unreadable state file, a bug here -- exits 0: this guards
against drift, not against a session that sets out to defeat it.

Flags, for dev/scripts/guard-selftest.sh:
  --role     print `role model effort` as detected for the event's session, and exit
  --dry-run  decide as usual but write no denial log, no audit record and no
             exception, and remember nothing
  --settled no|yes|same
             with --dry-run: in place of what the guard remembers of the session,
             take it as not settled, or as last seen at its expected values
             (yes) or at this event's own (same)
"""
import json
import os
import re
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(REPO / "hooks"))

STATE = Path(".claude/scratch/dev")
DOC = "docs/dev-structure.md"

WRITE_TOOLS = {"Edit", "Write", "NotebookEdit"}
MESSAGE_TOOLS = {"SendMessage", "mcp__ccd_session_mgmt__send_message"}
START_SESSION = "mcp__ccd_session__start_session"
SET_TOOLS = {"mcp__ccd_session_mgmt__set_session_model": "model",
             "mcp__ccd_session_mgmt__set_session_effort": "effort"}

LEASED_SKILLS = {
    "pipeline:" + s for s in (
        "fullsend", "campaign", "hotfix", "execute-issue-plan", "plan-issue",
        "classify-issue", "evaluate-issue-plan", "evaluate-issue-pr", "evolve",
        "init",
    )
}
# Built-in fetch and guide agents carry their own model; pipeline:* agents follow
# the plugin's pins and are governed by the lease (G4).
EXEMPT_AGENTS = {"web-fetch", "claude-code-guide"}

GIT_MUTATORS = {
    "commit", "merge", "rebase", "reset", "checkout", "switch", "restore",
    "stash", "cherry-pick", "revert", "pull", "push", "clean", "apply",
}
GIT_VALUE_FLAGS = {"-C", "-c", "--git-dir", "--work-tree", "--namespace"}
PUSH_VALUE_FLAGS = {"-o", "--push-option", "--receive-pack", "--exec", "--repo"}
TRUNKS = {"staging", "main"}

ROLE_RE = re.compile(r"^[ \t]*ROLE:[ \t]*([a-z]+)\b", re.M)
MODEL_RE = re.compile(r"^[ \t]*MODEL:[ \t]*(\S+)", re.M)
EFFORT_RE = re.compile(r"^[ \t]*EFFORT:[ \t]*([a-z]+)\b", re.M)
AGENT_RE = re.compile(r"\A\s*DEV-AGENT:[ \t]*([a-z]+)\b([^\n]*)")


class Deny(Exception):
    def __init__(self, rule, reason, subject=""):
        super().__init__(reason)
        self.rule = rule
        self.reason = reason
        self.subject = subject


# --- places -----------------------------------------------------------------

def toplevel(path):
    """The checkout that holds `path`: nearest ancestor with a .git, or None."""
    if path is None:
        return None
    p = Path(os.path.realpath(path))
    for d in (p, *p.parents):
        if (d / ".git").exists():
            return d
    return None


def main_of(top):
    """The main checkout of a checkout; itself unless it is a linked worktree.
    File reads only: this runs before the marker check, on every tool call."""
    if top is None:
        return None
    dot = top / ".git"
    if dot.is_dir():
        return top
    try:
        gitdir = dot.read_text().split("gitdir:", 1)[1].strip()
    except (OSError, IndexError):
        return None
    gitdir = Path(os.path.realpath(top / gitdir))
    # <main>/.git/worktrees/<name>; a submodule's .git/modules/<x> is its own repo
    if gitdir.parent.name == "worktrees" and gitdir.parent.parent.name == ".git":
        return gitdir.parents[2]
    return top


def inside(path, folder):
    return path == folder or folder in path.parents


def git_out(folder, *args):
    import subprocess  # imported where needed: this hook runs on every tool call
    try:
        r = subprocess.run(["git", "-C", str(folder), *args],
                           capture_output=True, text=True, timeout=5)
    except (OSError, subprocess.SubprocessError):
        return None
    return r.stdout.strip() if r.returncode == 0 else None


# --- the session --------------------------------------------------------------

def load_json(path):
    try:
        with open(path) as fh:
            data = json.load(fh)
    except (OSError, ValueError):
        return {}
    return data if isinstance(data, dict) else {}


def jsonl(path):
    try:
        with open(path) as fh:
            for line in fh:
                try:
                    obj = json.loads(line)
                except ValueError:
                    continue
                if isinstance(obj, dict):
                    yield obj
    except OSError:
        return


def first_prompt(path):
    """Text of the first user message of a transcript: the brief, or the prompt
    a subagent was dispatched with."""
    for obj in jsonl(path):
        if obj.get("type") != "user" or obj.get("isMeta"):
            continue
        content = (obj.get("message") or {}).get("content")
        if isinstance(content, str):
            return content
        if isinstance(content, list):
            return "\n".join(b.get("text") or "" for b in content
                             if isinstance(b, dict) and b.get("type") == "text")
        return ""
    return ""


def last_model(path):
    model = ""
    for obj in jsonl(path):
        if obj.get("type") == "assistant":
            m = (obj.get("message") or {}).get("model") or ""
            if m.startswith("claude-"):
                model = m
    return model


def norm(model):
    """claude-opus-5-5[1m] and claude-opus-5-5-20260101 are claude-opus-5-5."""
    return re.sub(r"-\d{8}$", "", re.sub(r"\[.*\]$", "", (model or "").strip()))


def family(model):
    m = norm(model)
    return m.split("-")[1] if m.startswith("claude-") and "-" in m[7:] else m


class Session:
    def __init__(self, event, main):
        self.event = event
        self.main = main
        self.state = main / STATE
        self.id = event.get("session_id") or os.environ.get("CLAUDE_CODE_SESSION_ID") or ""
        self.host = os.environ.get("CLAUDE_CODE_HOST_SESSION_ID") or ""
        self.lease = load_json(self.state / "lease.json")
        self.lead = load_json(self.state / "lead.json").get("session_id")
        self.worktree = os.environ.get("CLAUDE_CODE_HOST_WORKTREE") or ""
        self.cwd = event.get("cwd") or os.getcwd()
        self.table = load_json(REPO / "dev/roles.json").get("roles") or {}
        self._brief = None

    @property
    def is_lead(self):
        return bool(self.id) and self.id == self.lead

    @property
    def has_lease(self):
        return bool(self.id) and self.id == self.lease.get("session_id")

    @property
    def brief(self):
        if self._brief is None:
            self._brief = first_prompt(self.event.get("transcript_path") or "")
        return self._brief

    @property
    def role(self):
        return self.role_of(self.id, brief_lines(self.brief)["role"])

    def role_of(self, sid, named):
        """The role session `sid` has now; `named` is the ROLE: of its brief."""
        if sid and sid == self.lead:
            return "lead"
        if self.row_of(named):
            return named
        return "trunk" if sid and sid == self.lease.get("session_id") else ""

    def row_of(self, role):
        row = self.table.get(role) or {}
        return row if row.get("kind") == "session" else {}

    def base(self, role, lines):
        """(model, effort) of a role before any exception: the brief's MODEL: and
        EFFORT: win over the table."""
        return base_values({} if role == "lead" else lines, self.row_of(role))

    def row(self):
        """(model, effort) this session must run at, or None without a role.
        An override wins over its base values."""
        role = self.role
        if not role:
            return None
        return self.expected(self.base(role, brief_lines(self.brief)), {self.id, self.host or self.id})

    def overrides(self, ids):
        return (r for r in jsonl(self.state / "overrides.jsonl") if r.get("session") in ids)

    def expected(self, base, ids):
        model, effort = base
        for rec in self.overrides(ids):
            if rec.get("source") == "reset":  # back at the base values: the exception is over
                model, effort = base
            else:
                model, effort = rec.get("model") or model, rec.get("effort") or effort
        return model, effort

    def agent_row(self, kind):
        row = self.table.get(kind) or {}
        if row.get("kind") != "subagent":
            return None
        if row.get("same_as") == "session":
            return self.row()
        return row.get("model"), row.get("effort")


def brief_lines(brief):
    """The ROLE:, MODEL: and EFFORT: values of a brief, "" for a line it lacks."""
    found = {"role": ROLE_RE.search(brief), "model": MODEL_RE.search(brief),
             "effort": EFFORT_RE.search(brief)}
    return {k: m.group(1) if m else "" for k, m in found.items()}


def base_values(lines, row):
    return lines.get("model") or row.get("model"), lines.get("effort") or row.get("effort")


def effort_of(event):
    effort = event.get("effort")
    if isinstance(effort, dict):
        effort = effort.get("level")
    return effort or os.environ.get("CLAUDE_EFFORT") or ""


# --- what the guard remembers of a session -----------------------------------------
# One JSON file per session, named by its hook id. "last" is the model and effort of
# its last checked call that passed; a session that has none is not settled.

class Memory:
    def __init__(self, s, dry_run=False, settled=None):
        self.path = s.state / "sessions" / (re.sub(r"[^\w-]", "_", s.id) + ".json")
        self.dry_run = dry_run
        self.settled = settled
        self.saved = load_json(self.path) if s.id else {}
        role = s.role
        self.now = {"session": s.id, "host": s.host, "role": role, "brief": brief_lines(s.brief),
                    "last": self.saved.get("last")}
        # Another role, or no id a set call could name it by: not settled.
        if role != self.saved.get("role") or not s.host:
            self.now["last"] = None
        self.save()

    def last(self, row, values):
        """The last passed values, or None for a session that is not settled."""
        if self.settled:
            return {"no": None, "yes": [norm(row[0]), row[1]], "same": values}[self.settled]
        return self.now["last"]

    def passed(self, values):
        if self.now["host"]:
            self.now["last"] = values
            self.save()

    def save(self):
        if self.dry_run or not self.now["session"] or self.now == self.saved:
            return
        if not self.saved and not self.now["role"]:
            return
        # Replaced whole, so a call running at the same time never reads half a file.
        tmp = self.path.with_suffix(f".{os.getpid()}.tmp")
        try:
            self.path.parent.mkdir(parents=True, exist_ok=True)
            tmp.write_text(json.dumps(self.now) + "\n")
            os.replace(tmp, self.path)
        except OSError:
            return  # the other rules still hold when the state folder cannot be written
        self.saved = dict(self.now)


def remembered(s, sid):
    """What the guard remembers of the session with this hook or app id; the file
    written last when two share the app's id."""
    found = []
    for path in (s.state / "sessions").glob("*.json"):
        known = load_json(path)
        if sid in (known.get("session"), known.get("host")):
            found.append((path.stat().st_mtime_ns, known))
    return max(found, key=lambda f: f[0])[1] if found else None


# --- G7: a session runs at its row ----------------------------------------------

def check_set_call(s, tool, tool_input):
    """An agent may set a session's model or effort only to the expected value."""
    field, target = SET_TOOLS[tool], tool_input.get("session_id")
    if not isinstance(target, str) or not target:
        return
    if target in ("self", s.id, s.host):
        row = s.row()
    else:
        known = remembered(s, target)
        if known is None:
            return
        lines = known.get("brief") or {}
        role = s.role_of(known.get("session"), lines.get("role"))
        ids = {known.get("session"), known.get("host") or known.get("session")}
        row = s.expected(s.base(role, lines), ids) if role else None
    if row is None:
        return
    want = norm(row[0]) if field == "model" else row[1]
    value = str(tool_input.get(field) or "")
    if (norm(value) if field == "model" else value) != want:
        raise Deny("G7", f"the {field} of that session may only be set to {want}, its expected value; "
                         "an exception goes through the lead, who records it with "
                         "dev/scripts/role-override.sh on the owner's word", tool)


def check_session_model(s, event, memory):
    """Deny a call off the session's row. True when the call is let through because
    the values of a settled session were changed by hand."""
    if event.get("agent_id"):  # a subagent's call: its own row is G8/G9's
        return False
    tool = event.get("tool_name") or ""
    if tool in MESSAGE_TOOLS:
        return False
    # SendMessage is a deferred tool: loading it is part of sending the message.
    query = (event.get("tool_input") or {}).get("query")
    if tool == "ToolSearch" and isinstance(query, str) and "SendMessage" in query:
        return False
    row = s.row()
    if row is None:
        return False
    model = norm(event.get("model") or last_model(event.get("transcript_path") or ""))
    effort = effort_of(event)
    values = [model, effort]
    # The fields off their expected value; one that could not be read is no mismatch.
    off = [i for i, want in enumerate((norm(row[0]), row[1])) if values[i] and values[i] != want]
    if off:
        last = memory.last(row, values)
        # Still at its last passed value: the expected value moved, not the session.
        if not (last and all(values) and all(values[i] != last[i] for i in off)):
            deny_row(s, row, values, off, tool)
        if not memory.dry_run:
            try:
                record_change(s, values)
            except OSError:
                return True  # not on record: remember nothing, so the next call tries again
    if all(values):
        memory.passed(values)
    return bool(off)


def deny_row(s, row, values, off, tool):
    bad = [f"{('model', 'effort')[i]} is {values[i]}" for i in off]
    fix = ("tell the owner, who sets it in the app" if s.is_lead else
           "ask the lead for it (set_session_model, set_session_effort) in one "
           "message or in your last one, and end your turn")
    raise Deny("G7", f"a {s.role} session must run at {row[0]} / {row[1]}, but its "
                     f"{' and its '.join(bad)}; {fix}", tool)


def record_change(s, values):
    """Record a change by hand as an exception, or as the end of one when the
    session is back at its base values."""
    from datetime import datetime, timezone

    from subagent_log_utils import append_locked

    model, effort = s.base(s.role, brief_lines(s.brief))
    change = {"model": values[0], "effort": values[1], "source": "app"}
    if values == [norm(model), effort]:
        change = {"source": "reset"}
    newest = None
    for newest in s.overrides({s.id, s.host or s.id}):
        pass
    # Two calls of one session can run at once: the other one may have recorded it.
    if newest and {k: newest[k] for k in ("model", "effort", "source") if k in newest} == change:
        return
    append_locked(s.state / "overrides.jsonl", json.dumps({
        "ts": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "session": s.id, "reason": "changed in the session", **change}))


# --- G1, G2: writes ---------------------------------------------------------------

def check_write(s, tool_input):
    raw = tool_input.get("file_path") or tool_input.get("notebook_path")
    if not isinstance(raw, str) or not raw:
        return
    target = Path(os.path.realpath(os.path.join(s.cwd, os.path.expanduser(raw))))
    if s.worktree:
        own = Path(os.path.realpath(s.worktree))
        if inside(target, own):
            return
        if not inside(target, s.main) and is_temp(target):
            return
        raise Deny("G2", f"this session writes only inside its own worktree ({own}); "
                         "ask the lead for anything outside it", str(target))
    if not inside(target, s.main):
        return
    rel = target.relative_to(s.main)
    top = toplevel(target.parent)
    if inside(rel, STATE):
        raise Deny("G1", "dev state is written only by dev/scripts/trunk-lease.sh and "
                         "role-override.sh, not by hand", str(target))
    if top is not None and top != s.main:
        return  # inside a linked worktree or another repository
    if re.fullmatch(r"\.claude/settings[^/]*\.json", rel.as_posix()):
        raise Deny("G1", "the main checkout's settings change only through a pull request "
                         "from a build session", str(target))
    if git_out(s.main, "check-ignore", "-q", "--", str(target)) is not None:
        return
    raise Deny("G1", "the main checkout is the live plugin and is not edited by hand; "
                     "a build session changes it from a worktree through a pull request",
               str(target))


def is_temp(path):
    import tempfile

    roots = {tempfile.gettempdir(), "/tmp", os.environ.get("TMPDIR") or "/tmp"}
    return any(inside(path, Path(os.path.realpath(r))) for r in roots)


# --- G3, G5: git and gh -------------------------------------------------------------

def check_bash(s, command):
    from command_mask import head_index, segments

    if s.has_lease or not re.search(r"\b(git|gh)\b", command):
        return
    segs = segments(command)
    if segs is None:  # unterminated quote: scan the whole text, fail closed
        check_bash_text(s, command)
        return
    where, names = s.cwd, {}
    for _, words in segs:
        i = head_index(words)
        if i == -1:
            names.update(w.split("=", 1) for w in words if re.match(r"[A-Za-z_]\w*=", w))
            continue
        head = words[i].rsplit("/", 1)[-1]
        args = words[i + 1:]
        if head in ("cd", "pushd"):
            dest = next((a for a in args if not a.startswith("-")), "~")
            where = step(where, dest, names)
        elif head == "git":
            check_git(s, args, where, names, command)
        elif head == "gh" and is_pr_merge(args):
            deny_merge(command)


def step(where, dest, names):
    """The folder after `cd dest`, or None once a path cannot be known from the
    text (`D=$(mktemp -d); git -C "$D" ...`): unknown is not the main checkout."""
    dest = re.sub(r"\$(?:(\w+)|\{(\w+)\})",
                  lambda m: names.get(m.group(1) or m.group(2),
                                      os.environ.get(m.group(1) or m.group(2), m.group(0))),
                  dest)
    if "$" in dest or "`" in dest:
        return None
    dest = os.path.expanduser(dest)
    if os.path.isabs(dest):
        return dest
    return None if where is None else os.path.join(where, dest)


def is_pr_merge(args):
    plain = [a for a in args if not a.startswith("-")]
    if "pr" in plain and "merge" in plain[plain.index("pr") + 1:][:1]:
        return True
    return plain[:1] == ["api"] and any(re.search(r"/pulls/[^/]+/merge$", a) for a in plain)


def deny_merge(command):
    raise Deny("G5", "a pull request merges only through a gate: the lead runs "
                     "dev/scripts/merge-pr.sh <PR> --merge, a campaign its auto-merge gate",
               command)


def check_git(s, args, where, names, command):
    i = 0
    while i < len(args) and args[i].startswith("-"):
        flag, _, value = args[i].partition("=")
        if flag in GIT_VALUE_FLAGS and not value:
            value = args[i + 1] if i + 1 < len(args) else ""
            i += 1
        if flag in ("-C", "--work-tree") and value:
            where = step(where, value, names)
        i += 1
    sub, rest = (args[i], args[i + 1:]) if i < len(args) else ("", [])
    top = toplevel(where)
    if sub == "push" and names_trunk(rest) and same_remote(s, top):
        raise Deny("G3", "staging and main change only through a pull request; push your own "
                         "branch and open one (only the trunk session pushes to a trunk)",
                   command)
    if top == s.main and mutates(sub, rest):
        raise Deny("G3", f"`git {sub}` changes the main checkout, which only the session holding "
                         "the trunk lease may do; work in a worktree, or acquire the lease with "
                         "dev/scripts/trunk-lease.sh in a trunk session", command)


def mutates(sub, rest):
    first = rest[0] if rest else ""
    if sub == "stash":
        return first not in ("list", "show")
    if sub == "worktree":
        return first in ("add", "remove")
    if sub == "branch":
        return any(a in ("-d", "-D", "-m", "-M", "--delete", "--move") for a in rest)
    return sub in GIT_MUTATORS


def names_trunk(rest):
    plain, skip = [], False
    for a in rest:
        if skip:
            skip = False
        elif a in ("--all", "--branches", "--mirror"):
            return True
        elif a.startswith("-"):
            skip = a in PUSH_VALUE_FLAGS
        else:
            plain.append(a)
    for ref in plain[1:]:  # plain[0] is the remote
        dest = ref.lstrip("+").rsplit(":", 1)[-1]
        if re.sub(r"^refs/heads/", "", dest) in TRUNKS:
            return True
    return False


def same_remote(s, top):
    """False only when the push is provably for another repository."""
    if top is None or main_of(top) == s.main:
        return True
    ours = git_out(s.main, "remote", "get-url", "origin")
    theirs = git_out(top, "remote", "get-url", "origin")
    return not (ours and theirs and ours != theirs)


def check_bash_text(s, command):
    if re.search(r"\bgh\s+pr\s+merge\b", command):
        deny_merge(command)
    names_main = re.search(re.escape(str(s.main)) + r"(?!/\.claude/worktrees)(?![\w-])", command)
    if toplevel(s.cwd) == s.main or names_main:
        subs = "|".join(sorted(GIT_MUTATORS))
        if re.search(rf"\bgit\b[^\n;|&]*?\s({subs}|worktree\s+(add|remove)|branch\s+-[dDm])\b",
                     command):
            raise Deny("G3", "this command has an unterminated quote and looks like it changes "
                             "the main checkout; fix the quoting, or work in a worktree", command)
    if re.search(r"\bgit\b[^\n;|&]*\spush\b[^\n;|&]*[\s:/](staging|main)\b", command):
        raise Deny("G3", "staging and main change only through a pull request; push your own "
                         "branch and open one", command)


# --- G4, G8: skills and subagents ------------------------------------------------------

def check_skill(s, tool_input):
    skill = str(tool_input.get("skill") or "").lstrip("/")
    if skill in LEASED_SKILLS and not s.has_lease:
        raise Deny("G4", f"{skill} runs only in the trunk session holding the lease; the lead "
                         "starts one with a ROLE: trunk brief", skill)
    if skill == "pipeline:create-issues" and s.is_lead:
        raise Deny("G4", "the lead does not author issues; start an author session", skill)


def check_agent(s, tool_input):
    kind = str(tool_input.get("subagent_type") or "")
    if kind.startswith("pipeline:"):
        if not s.has_lease:
            raise Deny("G4", f"{kind} runs only in the trunk session holding the lease", kind)
        return
    role = s.role
    if kind in EXEMPT_AGENTS or s.has_lease or role in ("", "trunk"):
        return
    m = AGENT_RE.match(str(tool_input.get("prompt") or ""))
    row = s.agent_row(m.group(1)) if m else None
    if row is None:
        raise Deny("G8", "start the subagent's prompt with `DEV-AGENT: review`, `DEV-AGENT: slice`, "
                         "`DEV-AGENT: deep` or `DEV-AGENT: search` and give model and effort of "
                         "that row in dev/roles.json", kind)
    what, model, effort = m.group(1), tool_input.get("model"), tool_input.get("effort")
    if family(model or "") != family(row[0]) or effort != row[1]:
        raise Deny("G8", f"a {what} subagent runs at model={family(row[0])} effort={row[1]}, not "
                         f"model={model or 'unset'} effort={effort or 'unset'}", kind)
    if what == "review" and None in review_target(m.group(2)):
        raise Deny("G8", "a review prompt starts with `DEV-AGENT: review pr=<number> "
                         "head=<full sha>`; use dev/briefs/review.md", kind)
    if what == "slice" and tool_input.get("isolation") == "worktree":
        raise Deny("G8", "isolation: worktree puts the slice under the main checkout, outside your "
                         "worktree; run `git worktree add .claude/worktrees/<slice>` in your own "
                         "worktree and name that folder in the prompt", kind)


def review_target(text):
    pr = re.search(r"\bpr=#?(\d+)\b", text)
    head = re.search(r"\bhead=([0-9a-f]{40})\b", text)
    return (int(pr.group(1)) if pr else None), (head.group(1) if head else None)


# --- G6: briefs, by session start or by message -----------------------------------------------

def check_brief(s, text, tool):
    """The (role, row) a complete brief names; Deny for an incomplete one."""
    m = ROLE_RE.search(text)
    role = m.group(1) if m else ""
    row = {} if role == "lead" else s.row_of(role)
    if not row:
        raise Deny("G6", "the brief needs a `ROLE:` line: build, plan, author, trunk or lab "
                         f"(template in {DOC})", tool)
    need = ["GOAL", "DONE"] + (["OWNS"] if role in ("build", "plan") else [])
    missing = [k for k in need if not re.search(rf"^[ \t]*{k}:[ \t]*\S", text, re.M)]
    if missing:
        raise Deny("G6", f"the brief is missing {', '.join(k + ':' for k in missing)} "
                         f"(template in {DOC})", tool)
    return role, row


def check_message(s, tool_input, tool):
    text = tool_input.get("message")
    if s.is_lead and isinstance(text, str) and text.lstrip().startswith("ROLE:"):
        check_brief(s, text, tool)


def check_start(s, tool_input):
    if not s.is_lead:
        raise Deny("G6", "only the lead starts sessions; name the work in your report, or, if this "
                         "is the lead, run dev/scripts/trunk-lease.sh claim-lead first",
                   START_SESSION)
    prompt = tool_input.get("prompt")
    if not isinstance(prompt, str):
        return  # an offer (title only) or a proposal_id: no brief to check yet
    role, row = check_brief(s, prompt, START_SESSION)
    if role in ("build", "plan", "lab") and tool_input.get("use_worktree") is not True:
        raise Deny("G6", f"a {role} session needs use_worktree: true", START_SESSION)
    if role == "trunk" and s.lease:
        raise Deny("G6", f"the trunk lease is held (role {s.lease.get('role')}); one trunk session "
                         "at a time", START_SESSION)
    model, effort = base_values(brief_lines(prompt), row)
    if norm(tool_input.get("model")) != norm(model) or tool_input.get("effort") != effort:
        raise Deny("G6", f"start a {role} session with model={model} effort={effort} (then set and "
                         "read back both before you send `begin`)", START_SESSION)


# --- G9: what a subagent ran at --------------------------------------------------------------

def audit_subagent(s, event, dry_run):
    from datetime import datetime, timezone

    from capture_agent_cost import transcript_sum
    from subagent_log_utils import append_locked

    path = event.get("agent_transcript_path") or ""
    m = AGENT_RE.match(first_prompt(path))
    if not m:
        return
    row = s.agent_row(m.group(1))
    if row is None:
        return
    model = transcript_sum(path)["model"] or event.get("model") or ""
    effort = next((o["effort"] for o in jsonl(path)
                   if o.get("type") == "assistant" and o.get("effort")), "") or effort_of(event)
    pr, head = review_target(m.group(2))
    ok = family(model) == family(row[0]) and effort == row[1]
    record = json.dumps({
        "ts": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "session_id": s.id, "agent_id": event.get("agent_id") or "",
        "kind": m.group(1), "pr": pr, "head": head,
        "model": norm(model), "effort": effort,
        "want_model": row[0], "want_effort": row[1], "ok": ok,
    })
    if dry_run:
        print(record)
    else:
        append_locked(s.state / "agent-audit.jsonl", record)


# --- SessionStart ------------------------------------------------------------------------------

def notice(s):
    if s.worktree:
        lines = ["Agent topology: this is a subsession in its own worktree.",
                 f"Write only inside {s.worktree}; never touch the main checkout or a sibling worktree.",
                 f"Roles, rules and the report format your last message must follow: {DOC}."]
    else:
        lines = ["Agent topology: this is the main checkout, the live plugin. It is read-only.",
                 "The lead claims its pin with `dev/scripts/trunk-lease.sh claim-lead`; trunk work "
                 "needs the lease (`trunk-lease.sh acquire --role ...`).",
                 f"Roles and rules: {DOC}."]
    print("\n".join(lines))


# --- entry -------------------------------------------------------------------------------------

def decide(s, event, memory):
    tool = event.get("tool_name") or ""
    tool_input = event.get("tool_input")
    if not isinstance(tool_input, dict):
        tool_input = {}
    if tool in SET_TOOLS:
        check_set_call(s, tool, tool_input)
    if check_session_model(s, event, memory) and tool in SET_TOOLS:
        check_set_call(s, tool, tool_input)  # the expected values just moved
    if tool in WRITE_TOOLS:
        check_write(s, tool_input)
    elif tool == "Bash":
        check_bash(s, str(tool_input.get("command") or ""))
    elif tool == "Skill":
        check_skill(s, tool_input)
    elif tool == "Agent":
        check_agent(s, tool_input)
    elif tool == START_SESSION:
        check_start(s, tool_input)
    elif tool in MESSAGE_TOOLS:
        check_message(s, tool_input, tool)


def settled_flag(argv):
    """The value of --settled, or None without the flag; ValueError when misused."""
    if "--settled" not in argv:
        return None
    value = "".join(argv[argv.index("--settled") + 1:][:1])
    if "--dry-run" not in argv or value not in ("no", "yes", "same"):
        raise ValueError
    return value


def main(argv):
    try:
        settled = settled_flag(argv)
    except ValueError:
        print("Usage: session-guard.py --dry-run [--settled no|yes|same]", file=sys.stderr)
        return 2
    main_checkout = main_of(toplevel(os.environ.get("CLAUDE_PROJECT_DIR") or os.getcwd()))
    if main_checkout is None or not (main_checkout / STATE / "guard.on").exists():
        return 0
    from subagent_log_utils import read_event_stdin

    event = read_event_stdin()
    if not isinstance(event, dict) or not event:
        return 0
    dry_run = "--dry-run" in argv
    s = Session(event, main_checkout)
    if "--role" in argv:
        print(*[s.role or "none", *(v for v in s.row() or () if v)])
        return 0
    name = event.get("hook_event_name") or "PreToolUse"
    if name == "SessionStart":
        notice(s)
    elif name == "SubagentStop":
        audit_subagent(s, event, dry_run)
    elif name == "PreToolUse":
        try:
            decide(s, event, Memory(s, dry_run, settled))
        except Deny as d:
            message = f"BLOCKED ({d.rule}): {d.reason}."
            print(message, file=sys.stderr)
            if not dry_run:
                from _deny_log import log_denial
                log_denial("session-guard", event.get("tool_name") or "", message,
                           d.subject, session_id=s.id)
            return 2
    return 0


if __name__ == "__main__":
    try:
        code = main(sys.argv[1:])
    except Exception:  # fail open: see the module docstring
        code = 0
    sys.exit(code)
