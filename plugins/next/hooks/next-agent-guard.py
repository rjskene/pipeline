"""PreToolUse hook (Bash): what a pipeline-next stage agent may not run.

It binds a subagent whose agent_type starts with `pipeline-next:`. The owner's
session and every other agent pass. Denied, with exit 2 and one line on stderr
that names the right way:
  - git that changes state outside the project's `.claude/worktrees/`, or in a
    folder the command does not make clear
  - a commit on, or a push to, the base or the release branch
  - staging everything: `git add -A`, `.`, `-u`, `git commit -a` and the like
  - a commit or a push without the project's git hooks: `--no-verify`, and `-n` of a commit
  - merging a pull request, closing an issue, changing a label: by `gh`, by
    plain `gh api`, or by the run's own scripts
  - a pr-eval commit that scripts/next-eval-fix-check.sh, where it exists, does
    not answer with EVALFIX=none or EVALFIX=ok. That check counts what is
    staged, so a pr-eval commit may not stage files in the same call.

The working tree comes from the command: `cd`, `git -C`, `--git-dir`,
`--work-tree`, and variables the command sets. A command that names no absolute
folder runs in the event's `cwd`. That can be a worktree and still not the
agent's, so it must then be the one on the PN-DISPATCH line. The line opens the
agent's prompt, in its transcript. A PreToolUse event does not carry
agent_transcript_path; the path is built from transcript_path and agent_id.

It stops mistakes and shortcuts, not an adversary. Not caught:
  - helpers a stage agent starts: their events carry their own agent_type
    (`general-purpose`) and name no parent
  - git or gh run by a script, an alias, `find -exec`, backticks, a `$(...)`
    inside double quotes, or a wrapper whose option takes a word (`env -C <dir>`);
    files that reach `git add` through xargs
  - `git config`, which writes the settings all worktrees share, and `git -c`, with which
    one command can leave out the project's git hooks too
  - a push whose refspec is a variable the command does not set; a base branch
    moved locally by `git branch -f`, `git fetch a:b` or `update-ref`
  - the body of `gh api --input`
  - file writes outside the worktree

Exit 0 on an event or a command it cannot parse, and on any error of its own.
"""
import importlib
import json
import os
import re
import subprocess
import sys
from fnmatch import fnmatchcase
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from _pipeline_config import read as read_config  # noqa: E402
from subagent_log_utils import read_event_stdin  # noqa: E402
from command_mask import (  # noqa: E402
    SHELL_WORDS, _basename, head_index, mask_command, segments,
)
try:
    from _deny_log import log_denial  # noqa: E402
except ImportError:
    def log_denial(*_args, **_kwargs):  # noqa: E302
        pass

FIX_CHECK = Path(__file__).resolve().parent.parent / "scripts" / "next-eval-fix-check.sh"
FIX_CHECK_TIMEOUT = 50

MUTATING = {
    "add", "stage", "commit", "push", "pull", "merge", "rebase", "reset", "checkout",
    "switch", "restore", "rm", "mv", "cherry-pick", "revert", "am", "apply", "clean",
    "stash", "worktree", "branch", "tag", "remote", "notes", "submodule", "bisect",
    "update-ref", "update-index", "read-tree", "sparse-checkout", "filter-branch",
}
READ_VERBS = {  # the first operand that makes the subcommand a read; "" is none at all
    "stash": {"list", "show"}, "worktree": {"list"}, "remote": {"", "show", "get-url"},
    "notes": {"", "list", "show"}, "submodule": {"", "status", "summary"},
    "sparse-checkout": {"list"}, "bisect": {"log", "view"},
}
READ_OPTIONS = {  # branch and tag only read without an operand, or with one of these
    "--list", "-l", "--contains", "--no-contains", "--merged", "--no-merged", "--points-at",
}
APPLY_READS = {"--check", "--stat", "--numstat", "--summary"}
COMMITTING = {"commit", "merge", "cherry-pick", "revert", "am"}
STAGING = {"add", "stage", "rm", "mv", "apply"}
GIT_VALUE_OPTIONS = {"-C", "-c", "--git-dir", "--work-tree", "--namespace", "--config-env"}
COMMIT_VALUES = ("mFcCt", {
    "--message", "--file", "--reuse-message", "--reedit-message", "--template", "--author",
    "--date", "--fixup", "--squash", "--trailer", "--cleanup",
})
PUSH_VALUES = ("o", {"--push-option", "--repo", "--receive-pack", "--exec"})
API_VALUES = ("XfFHqtp", {
    "--method", "--field", "--raw-field", "--header", "--jq", "--template", "--preview",
    "--input", "--cache", "--hostname",
})

MERGE = "a stage agent does not merge; push your branch, report and stop, and the run merges"
CLOSE = "a stage agent does not close issues; report and stop, and the run closes the issue"
LABEL = "a stage agent does not change labels; report and stop, and the run sets them"
RUN_SCRIPTS = {
    "transition-issue.sh": LABEL, "finalize-issue-labels.sh": LABEL,
    "fullsend-merge-green.sh": MERGE, "fullsend-merge-loop.sh": MERGE,
    "cleanup-worktree.sh": CLOSE,
}
GRAPHQL = (
    (re.compile(r"\b(mergePullRequest|enablePullRequestAutoMerge|mergeBranch)\b"), MERGE),
    (re.compile(r"\bcloseIssue\b"), CLOSE),
    (re.compile(r"\b(addLabelsTo|removeLabelsFrom|clearLabelsFrom)Labelable\b"), LABEL),
)

VAR_RE = re.compile(r"\$(?:\{(\w+)\}|(\w+))")
ASSIGN_RE = re.compile(r"^([A-Za-z_]\w*)=(.*)$", re.S)
REDIRECT_RE = re.compile(r"^\d*(?:>{1,2}|<{1,3}-?)(.*)$", re.S)


def run(*argv):
    """stdout of a command, or None when it fails."""
    env = {k: v for k, v in os.environ.items() if k not in ("GIT_DIR", "GIT_WORK_TREE")}
    try:
        out = subprocess.run(argv, capture_output=True, text=True, timeout=10, env=env)
    except (OSError, subprocess.SubprocessError):
        return None
    return out.stdout.strip() if out.returncode == 0 else None


def parse(args, shorts="", longs=(), attached=""):
    """(options, operands). `shorts` and `longs` take a value; `attached` letters
    take one only in the same word (`-uno`)."""
    options, operands = {}, []
    it = iter(args)
    for arg in it:
        if arg == "--":
            operands.extend(it)
        elif arg.startswith("--"):
            name, eq, value = arg.partition("=")
            if not eq and name in longs:
                value = next(it, "")
            options.setdefault(name, []).append(value)
        elif arg.startswith("-") and len(arg) > 1:
            for i, letter in enumerate(arg[1:], 2):
                value = ""
                if letter in shorts:
                    value = arg[i:].lstrip("=") or next(it, "")
                options.setdefault("-" + letter, []).append(value)
                if letter in shorts or letter in attached:
                    break
        else:
            operands.append(arg)
    return options, operands


def clean(words):
    """The words without redirections and without a trailing comment."""
    out, skip = [], False
    for word in words:
        redirect = REDIRECT_RE.match(word)
        if word == "#":
            break
        if skip:
            skip = False
        elif redirect:
            skip = not redirect.group(1)
        else:
            out.append(word)
    return out


def entries(handle):
    for raw in handle:
        try:
            yield json.loads(raw)
        except ValueError:
            continue


def dispatch_of(data):
    """The fields of the agent's PN-DISPATCH line; {} when it cannot be read."""
    path = data.get("agent_transcript_path") or "%s/subagents/agent-%s.jsonl" % (
        re.sub(r"\.jsonl$", "", data.get("transcript_path") or ""), data.get("agent_id"))
    try:
        prompt_line = importlib.import_module("next-on-agent-stop").prompt_line
        with open(path, encoding="utf-8", errors="replace") as handle:
            line = next((found for found in map(prompt_line, entries(handle))
                         if found is not None), "")
    except (OSError, ImportError):
        return {}
    if not line.startswith("PN-DISPATCH "):
        return {}
    return dict(re.findall(r"(\w+)=(.*?)(?=\s+\w+=|\s*$)", line))


def is_everything(pathspec, top):
    """True for a pathspec that covers the current folder or the whole tree."""
    spec = pathspec.replace("\\", "")
    if spec.startswith((":!", ":^", ":(exclude")):
        return True
    spec = re.sub(r"^:(\([^)]*\)|/)?", "", spec)
    spec = re.sub(r"/\*+$", "", os.path.normpath(spec or "."))
    if os.path.isabs(spec):
        real = os.path.realpath(spec)
        return top == real or top.startswith(real.rstrip("/") + "/")
    return spec in (".", "*", "**") or set(spec.split("/")) == {".."}


class Guard:
    """Walks one command in order and keeps what a shell would: the folder, the
    variables, the branch. `check` returns the reason to deny, or None."""

    def __init__(self, data):
        self.dispatch = dispatch_of(data)
        self.pr_eval = data["agent_type"] == "pipeline-next:pr-eval"
        self.dir = data.get("cwd") or os.getcwd()
        self.named = False    # the command itself gave an absolute folder
        self.branch = None    # the branch the command switched to
        self.staged = False   # the command staged something before its commit
        self.vars = {}
        project = os.environ.get("CLAUDE_PROJECT_DIR") or self.dir
        self.common = run("git", "-C", project, "rev-parse", "--path-format=absolute",
                          "--git-common-dir")
        main = os.path.dirname(self.common) if self.common else project
        self.worktrees = os.path.realpath(os.path.join(main, ".claude", "worktrees"))
        self.base = (os.environ.get("PIPELINE_BASE_BRANCH")
                     or read_config("PIPELINE_BASE_BRANCH", "main", project_dir=main))
        release = read_config("PIPELINE_RELEASE_BRANCH", "main", project_dir=main)
        self.protected = {self.base, release, self.dispatch.get("base") or self.base}
        self.home = self.dispatch.get("worktree") or "<your worktree>"

    # --- the walk -------------------------------------------------------------------
    def check(self, command):
        segs = segments(command)
        if segs is None:  # often an apostrophe in a comment line
            command = re.sub(r"(?m)^[ \t]*#.*$", "", command)
            segs = segments(command)
            if segs is None:
                return None
        text = mask_command(command)
        subshells, outer, at, previous = [], None, 0, None
        # segments() lists what `bash -c "..."` runs last, at its parent's offset.
        for start, words in sorted(segs, key=lambda seg: seg[0]):
            if start == previous:
                outer = outer or self.place()
            elif outer:
                self.dir, self.named, self.branch = outer
                outer = None
            for char in text[at:start]:
                if char == "(":
                    subshells.append(self.place())
                elif char == ")" and subshells:
                    self.dir, self.named, self.branch = subshells.pop()
            at = previous = start
            reason = self.segment(clean(words))
            if reason:
                return reason
        return None

    def place(self):
        return self.dir, self.named, self.branch

    def segment(self, words):
        i = head_index(words)
        head = _basename(words[i]) if i != -1 else ""
        args = [self.expand(w) for w in words[i + 1:]] if head else []
        if not head or head in ("export", "declare", "local", "readonly"):
            for name, value in filter(None, map(self.assignment, args or words)):
                self.vars[name] = value
        elif head in ("cd", "pushd", "popd"):
            self.change_dir(head, args)
        elif head == "git":
            return self.git(args, dict(filter(None, map(self.assignment, words[:i]))))
        elif head == "gh":
            return self.gh(args)
        else:
            if head in SHELL_WORDS:
                options, operands = parse(args)
                head = _basename(operands[0]) if operands and "-n" not in options else ""
            if head in RUN_SCRIPTS:
                return "%s: %s" % (head, RUN_SCRIPTS[head])
        return None

    def assignment(self, word):
        match = ASSIGN_RE.match(word)
        return match and (match.group(1), self.expand(match.group(2)))

    def expand(self, word):
        """Variables filled in; one nothing sets stays as written."""
        def value(match):
            name = match.group(1) or match.group(2)
            if name == "PWD" and self.dir:
                return self.dir
            known = self.vars.get(name, os.environ.get(name))
            if known is None and name == "PIPELINE_BASE_BRANCH":
                known = self.base
            return match.group(0) if known is None else known
        return VAR_RE.sub(value, word)

    def change_dir(self, head, args):
        target = next((a for a in args if a == "-" or not a.startswith("-")), None)
        if target is None and head == "cd":
            target = "~"
        self.dir, self.named = self.join(self.dir, self.named, target if head != "popd" else None)

    @staticmethod
    def join(folder, named, target):
        """(folder, named) after going to target; folder None when it is unclear."""
        if target in (None, "-") or "$" in target or "`" in target:
            return None, named
        target = os.path.expanduser(target)
        if os.path.isabs(target):
            return target, True
        return (os.path.join(folder, target) if folder else None), named

    # --- git ------------------------------------------------------------------------
    def git(self, args, env):
        folder, named, config = self.dir, self.named, []
        where = ["--%s=%s" % (option, env[name]) for name, option in
                 (("GIT_DIR", "git-dir"), ("GIT_WORK_TREE", "work-tree")) if name in env]
        i = 0
        while i < len(args) and args[i].startswith("-"):
            name, eq, value = args[i].partition("=")
            if name in GIT_VALUE_OPTIONS and not eq:
                i += 1
                value = args[i] if i < len(args) else ""
            if name == "-C":
                folder, named = self.join(folder, named, value)
            elif name in ("--git-dir", "--work-tree"):
                where.append("%s=%s" % (name, value))
            elif name == "-c":
                config += ["-c", value]
            i += 1
        if i >= len(args):
            return None
        sub, rest = args[i], args[i + 1:]
        if not self.mutates(sub, rest):
            return None
        what = "git " + sub
        fix = "run it as: cd %s && %s ..." % (self.home, what)
        for option in where:
            value = option.partition("=")[2]
            if self.join(folder, named, value)[0] is None:
                folder = None
            named = named or os.path.isabs(value)
        if folder is None:
            return "%s: the command does not make clear which folder this runs in; %s" % (what, fix)
        git = ["git", "-C", folder, *config, *where]
        found = (run(*git, "rev-parse", "--path-format=absolute", "--show-toplevel",
                     "--git-dir") or "").split("\n")
        top = os.path.realpath(found[0] or folder)
        main_git_dir = len(found) > 1 and self.common and (
            os.path.realpath(found[1]) == os.path.realpath(self.common))
        if main_git_dir or not top.startswith(self.worktrees + "/"):
            return "%s: this would change %s, which is not a worktree of this project; %s" % (
                what, "the main checkout" if main_git_dir else top, fix)
        mine = self.dispatch.get("worktree")
        if mine and not named and not (top + "/").startswith(os.path.realpath(mine) + "/"):
            return "%s: the command names no folder and would change %s, not your worktree; %s" % (
                what, top, fix)
        return self.git_change(git, top, sub, rest)

    @staticmethod
    def mutates(sub, rest):
        if sub not in MUTATING or "--dry-run" in rest:
            return False
        options, operands = parse(rest)
        if sub in ("branch", "tag"):
            return bool(operands) and not READ_OPTIONS & set(options)
        if sub == "apply":
            return not APPLY_READS & set(options)
        return (operands[0] if operands else "") not in READ_VERBS.get(sub, ())

    def git_change(self, git, top, sub, rest):
        values = {"commit": COMMIT_VALUES, "push": PUSH_VALUES}.get(sub, ("", ()))
        options, operands = parse(rest, *values, attached="Su" if sub == "commit" else "")
        everything = {"add": {"-A", "-u", "--all", "--update", "--no-ignore-removal"},
                      "commit": {"-a", "--all"}}
        everything["stage"] = everything["add"]
        if sub in everything and (everything[sub] & set(options)
                                  or any(is_everything(p, top) for p in operands)):
            return ("git %s: do not stage everything; stage each file by name: "
                    "git add <file> <file>" % sub)
        # Git takes a long option cut short, too. `git push -n` is a dry run.
        if (sub in ("commit", "push") and any(
                len(o) > len("--no-v") and "--no-verify".startswith(o) for o in options)
                or sub == "commit" and "-n" in options):
            return ("git %s: do not skip the project's git hooks; run it without %s, and fix what "
                    "the hook reports" % (sub, "-n or --no-verify" if sub == "commit" else "--no-verify"))
        if sub in ("checkout", "switch"):
            self.follow_branch(rest, operands)
            return None
        branch = self.branch or run(*git, "symbolic-ref", "-q", "--short", "HEAD") or ""
        ours = self.dispatch.get("branch") or "<your feature branch>"
        if sub in COMMITTING and branch in self.protected:
            return "git %s: '%s' is not yours to commit on; first run: git switch %s" % (
                sub, branch, ours)
        if sub == "push" and self.pushes_protected(git, branch, options, operands[1:]):
            return ("git push: a stage agent pushes only its feature branch, never %s; run: "
                    "git push origin HEAD:refs/heads/%s" % (
                        " or ".join(sorted(self.protected)), ours))
        if sub in STAGING:
            self.staged = True
        if sub == "commit" and self.pr_eval and FIX_CHECK.is_file():
            if self.staged or operands or {"-i", "-o", "-p"} & set(options):
                return ("git commit: stage the fixes in one Bash call and commit in the next, "
                        "without file names, so that the fix check sees what is staged")
            return self.fix_check()
        return None

    def follow_branch(self, rest, operands):
        options, _ = parse(rest, "bBcC", ("--create", "--force-create", "--orphan"))
        for name in ("-b", "-B", "-c", "-C", "--create", "--force-create", "--orphan"):
            if name in options:
                self.branch = options[name][0]
                return
        if len(operands) == 1 and "--" not in rest:
            # Else a file or a branch by another name: git knows after the command ran.
            if operands[0] in self.protected | {self.dispatch.get("branch")}:
                self.branch = operands[0]

    def pushes_protected(self, git, branch, options, refspecs):
        if {"--all", "--branches", "--mirror"} & set(options):
            return True
        targets = []
        for spec in refspecs:
            source, colon, target = spec.replace("\\", "").lstrip("+").partition(":")
            if colon and not source and not target:
                return True  # `:` pushes every branch both sides have
            target = target or source
            targets.append(branch if target in ("HEAD", "@") else target)
        if not refspecs:
            upstream = run(*git, "rev-parse", "--symbolic-full-name", "@{push}") or ""
            targets = [branch, re.sub(r"^refs/remotes/[^/]+/", "", upstream)]
        targets = [re.sub(r"^(refs/)?heads/", "", t) for t in targets]
        return any(fnmatchcase(name, target) for name in self.protected for target in targets)

    def fix_check(self):
        issue, worktree = self.dispatch.get("issue"), self.dispatch.get("worktree")
        if not issue or not worktree:
            return ("git commit: the PN-DISPATCH line cannot be read, so the fix check cannot "
                    "run; report the fix in your evaluation and do not commit it")
        try:
            out = subprocess.run(["bash", str(FIX_CHECK), issue], cwd=worktree, text=True,
                                 capture_output=True, timeout=FIX_CHECK_TIMEOUT)
            line, code = " ".join(out.stdout.split()), "exit %d" % out.returncode
        except (OSError, subprocess.SubprocessError) as error:
            line, code = "", type(error).__name__
        if code == "exit 0" and line in ("EVALFIX=none", "EVALFIX=ok"):
            return None
        return ("git commit: the fix check says '%s' (%s); a fix is at most three files and no "
                "locked test: unstage the rest and flag it in your evaluation" % (line, code))

    # --- gh -------------------------------------------------------------------------
    @staticmethod
    def gh(args):
        operands = parse(args, "R", ("--repo", "--hostname"))[1]
        verb = operands[:2]
        if verb == ["pr", "merge"]:
            return "gh pr merge: " + MERGE
        if verb == ["issue", "close"]:
            return "gh issue close: " + CLOSE
        if verb[:1] == ["label"] and verb[1:] not in ([], ["list"]):
            return "gh label: " + LABEL
        if any(a.partition("=")[0] in ("--add-label", "--remove-label") for a in args):
            return "gh %s: %s" % (" ".join(verb), LABEL)
        if verb[:1] != ["api"]:
            return None
        options, operands = parse(args, *API_VALUES)
        path = operands[1].partition("?")[0].rstrip("/") if len(operands) > 1 else ""
        fields = [f for name in ("-f", "-F", "--field", "--raw-field")
                  for f in options.get(name, [])]
        if path == "graphql":
            text = "\n".join(fields)
            return next(("gh api: " + why for rule, why in GRAPHQL if rule.search(text)), None)
        method = (options.get("-X") or options.get("--method")
                  or ["POST" if fields or "--input" in options else "GET"])[-1].upper()
        if method == "GET":
            return None
        one_issue = re.search(r"/issues/[^/]+$", path)
        if re.search(r"/pulls/[^/]+/merge$|/merges$", path):
            return "gh api: " + MERGE
        if re.search(r"/labels(/|$)", path) or (
                one_issue and any(f.startswith("labels") for f in fields)):
            return "gh api: " + LABEL
        if one_issue and "state=closed" in fields:
            return "gh api: " + CLOSE
        return None


def main():
    try:
        data = read_event_stdin()
        if not (data.get("agent_type") or "").startswith("pipeline-next:"):
            return 0
        command = (data.get("tool_input") or {}).get("command")
        if not data.get("agent_id") or not command:
            return 0
        reason = Guard(data).check(command)
        if not reason:
            return 0
        message = "BLOCKED: " + " ".join(reason.split())
        print(message, file=sys.stderr)
    except Exception:  # noqa: BLE001 - a guard that fails must not stop the session
        return 0
    log_denial("next-agent-guard", data.get("tool_name", "Bash"), message, command,
               session_id=data.get("session_id"))
    return 2


if __name__ == "__main__":
    sys.exit(main())
