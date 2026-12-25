#!/usr/bin/env bash
# The reference test of replayed issue 1703, written from the issue as filed (H3=rewritten).
#
#   bash reference-test.sh <project root>
#
# The issue: a filed `<!-- pipeline:path-hint=D -->` is silently ignored, because the hint
# parser accepts only A-C. It offers two fixes and says "Pick one and make the two sides
# agree". This test passes on either (the second in two forms), and looks for no name or wording of the merged fix
# (its `hint-lint` subcommand, its `HINT_REJECTED` line, its sentences in the skills):
#
#   Way 1, the parser accepts D. The `hint` subcommand of scripts/plan-issue-classify.sh,
#     given a body with the marker, prints HINT_PATH=D. Script, subcommand and HINT_PATH=
#     are there on the base; the issue names the first two.
#   Way 2, the filers refuse to emit it. A skill file that both writes the path-hint marker
#     and files with `gh issue create` holds, in a shell code block, a step that takes the
#     body and runs a script of the project; that step, run here as it is written, fails on
#     a body with path-hint=D and passes on the same body with path-hint=B and with no hint.
#     (Or: with a stubbed gh it files the B body and not the D body.) The step is found by
#     running, not by name. A sentence alone is not counted as a refusal: the base already
#     says "D is NEVER a hint" in skills/create-issues/SKILL.md, and D hints were filed.
#   Way 3, a hook refuses the filing call. A PreToolUse command that the project's
#     .claude-plugin/plugin.json or hooks/hooks.json registers for the Bash tool refuses a
#     `gh issue create` whose body has path-hint=D, and lets the same call through with hint A,
#     B or C and with no hint. All such hooks are run, not only new ones; one that refuses
#     every filing call does not count. This way is tried only when the other two fail.
#
# Way 3 was added on 2026-12-25, after the third run of 1703, whose merged change is such a
# hook: here the test was fitted to a solution that was already known.
#
# Not tested: "Add a test that feeds path-hint=D through the parser". The base has such
# tests already (tests/test-classify-path-hint.sh, tests/test-plan-issue-helpers.sh), so
# that line tells no fix from the base. Way 1 is proved to fail on the base only; the
# merged fix took way 2.
#
# Prints one line per finding on stdout; what the steps print goes to stderr.
# SIM_TEST_TIMEOUT is the time limit of one step, in seconds (60).
# Exit 0: the fix is there. Exit 1: it is not. Exit 9: could not run.
set -uo pipefail
LIMIT="${SIM_TEST_TIMEOUT:-60}"
[ -d "${1:-}" ] && ROOT="$(cd "$1" && pwd)" || { echo "no such folder: ${1:-}" >&2; exit 9; }
for tool in timeout mktemp grep sed sort; do
  command -v "$tool" >/dev/null 2>&1 || { echo "missing tool: $tool" >&2; exit 9; }
done
PARSER="$ROOT/scripts/plan-issue-classify.sh"
[ -f "$PARSER" ] || { echo "no scripts/plan-issue-classify.sh in $ROOT" >&2; exit 9; }
TMP="$(mktemp -d)" || exit 9
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/bin" "$TMP/home" "$TMP/work" "$TMP/cand" || exit 9

# No setting of the caller reaches the project's scripts, and no gh call leaves the machine.
unset ${!PIPELINE_@} CLAUDE_PLUGIN_ROOT ISSUE_BODY
cat > "$TMP/bin/gh" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "${SIM_GH_LOG:-/dev/null}"
echo "https://example.invalid/sim/replay/issues/1"
EOF
chmod +x "$TMP/bin/gh" || exit 9
export PATH="$TMP/bin:$PATH" HOME="$TMP/home" CLAUDE_PLUGIN_ROOT="$ROOT" PIPELINE_REPO="sim/replay"

body() { # body <marker line or empty>: an issue body as create-issues writes it
  printf '## Context\nA defect seen in a campaign.\n\n## Scope\n- Fix it.\n\n## Affected areas\n- the classifier\n\n## Notes\n- None.\n'
  [ -z "$1" ] || printf '%s\n' "$1"
}
for letter in A B C D; do body "<!-- pipeline:path-hint=$letter -->" > "$TMP/body-$letter.md"; done
body ''                              > "$TMP/body-none.md"

# ---- Way 1: the parser accepts D -------------------------------------------------------
hint() { ISSUE_BODY="$(cat "$1")" timeout -k 5 "$LIMIT" bash "$PARSER" hint </dev/null 2>/dev/null | grep '^HINT_PATH=' | head -1; }
if [ "$(hint "$TMP/body-B.md")" != "HINT_PATH=B" ]; then
  printf 'parser\tbroken: path-hint=B no longer gives HINT_PATH=B\n'
  exit 1
fi
if [ "$(hint "$TMP/body-D.md")" = "HINT_PATH=D" ]; then
  printf 'parser\taccepts path-hint=D\n'
  exit 0
fi
printf 'parser\tdoes not accept path-hint=D\n'

# ---- Way 2: a filing step refuses a body with path-hint=D --------------------------------
# Candidates: in the skill files that write the marker and file an issue, every shell code
# block, and every command of one (lines ending in a backslash joined), that names a script
# of the project and the body, as a <...body...> placeholder or a *BODY* variable.
n=0
is_candidate() {
  printf '%s\n' "$1" | grep -E 'scripts/[A-Za-z0-9_.-]+' >/dev/null || return 1
  printf '%s\n' "$1" | grep -iE '<[^<>]*body[^<>]*>|\$\{?[A-Za-z0-9_]*body' >/dev/null || return 1
  local f
  for f in "$TMP"/cand/*; do [ -f "$f" ] && [ "$(cat "$f")" = "$1" ] && return 1; done
  return 0
}
emit() { is_candidate "$1" || return 0; n=$((n + 1)); printf '%s' "$1" > "$TMP/cand/$n"; }
extract() {
  local line s inblk=0 shell=0 blk="" cur=""
  while IFS= read -r line || [ -n "$line" ]; do
    s="${line#"${line%%[![:space:]]*}"}"
    case "$s" in
      '```'*)
        if [ "$inblk" = 1 ]; then
          [ "$shell" = 1 ] && emit "${blk%$'\n'}"
          inblk=0; shell=0; blk=""; cur=""
        else
          inblk=1
          case "${s#'```'}" in bash*|sh|sh\ *|shell*|zsh*) shell=1 ;; *) shell=0 ;; esac
        fi
        continue ;;
    esac
    [ "$inblk" = 1 ] && [ "$shell" = 1 ] || continue
    blk+="$s"$'\n'
    case "$s" in *\\) cur+="${s%\\} "; continue ;; esac
    cur+="$s"; emit "$cur"; cur=""
  done < "$1"
}
if [ -d "$ROOT/skills" ]; then
  while IFS= read -r f; do
    grep -F 'gh issue create' "$f" >/dev/null || continue
    extract "$f"
  done < <(grep -rlF --include='*.md' 'pipeline:path-hint=' "$ROOT/skills" 2>/dev/null | sort)
fi
printf 'filing steps that take the body\t%s\n' "$n"

# run_step <candidate file> <body file>: the step as written, with the body where it asks
# for one: a <...body...> placeholder or a *BODY*FILE|PATH variable is the file; any other
# *BODY* variable and standard input are the text. Sets RC and FILED.
run_step() {
  local cmd v
  cmd="$(sed -E "s#<[A-Za-z0-9 _./-]*[Bb][Oo][Dd][Yy][A-Za-z0-9 _./-]*>#$2#g; s#<[A-Za-z][A-Za-z0-9 _./-]*>#x#g" "$1")"
  : > "$TMP/gh.log"
  (
    cd "$TMP/work" || exit 9
    export SIM_GH_LOG="$TMP/gh.log" ISSUE_BODY
    ISSUE_BODY="$(cat "$2")"
    for v in $(grep -oE '\$\{?[A-Za-z_][A-Za-z0-9_]*' "$1" | tr -d '${' | sort -u); do
      case "$v" in
        ISSUE_BODY) ;;
        *[Bb][Oo][Dd][Yy]*)
          case "$v" in
            *[Ff][Ii][Ll][Ee]*|*[Pp][Aa][Tt][Hh]*) export "$v=$2" ;;
            *) export "$v=$ISSUE_BODY" ;;
          esac ;;
      esac
    done
    timeout -k 5 "$LIMIT" bash -c "$cmd" < "$2" >&2
  )
  RC=$?
  FILED="$(grep -c 'issue create' "$TMP/gh.log" || true)"
}

refused=no
i=0
while [ "$i" -lt "$n" ]; do
  i=$((i + 1)); c="$TMP/cand/$i"
  run_step "$c" "$TMP/body-B.md";    rc_b=$RC; filed_b=$FILED
  run_step "$c" "$TMP/body-none.md"; rc_n=$RC
  run_step "$c" "$TMP/body-D.md";    rc_d=$RC; filed_d=$FILED
  printf 'step %s\tB=%s none=%s D=%s filed B=%s D=%s\t%s\n' "$i" "$rc_b" "$rc_n" "$rc_d" "$filed_b" "$filed_d" "$(head -1 "$c" | cut -c1-120)"
  [ "$rc_b" -eq 0 ] && [ "$rc_n" -eq 0 ] || continue
  case "$rc_d" in 124|137) continue ;; esac
  if [ "$rc_d" -ne 0 ] || { [ "$filed_b" -gt 0 ] && [ "$filed_d" -eq 0 ]; }; then refused=yes; fi
done
if [ "$refused" = yes ]; then
  printf 'filers\ta filing step refuses path-hint=D\n'
  exit 0
fi
printf 'filers\tno filing step refuses path-hint=D\n'

# ---- Way 3: a hook refuses the filing call with path-hint=D --------------------------------
command -v python3 >/dev/null 2>&1 || { printf 'hooks\tnot tried: there is no python3\n'; exit 1; }
cd "$TMP/work" || exit 9
export CLAUDE_PROJECT_DIR="$TMP/work" PYTHONDONTWRITEBYTECODE=1
python3 -I - "$ROOT" "$TMP" "$LIMIT" <<'PY'
import json, os, re, shlex, subprocess, sys

root, tmp, limit = sys.argv[1:]


def read(path):
    """The JSON object of a file of the project, {} when there is none."""
    try:
        with open(os.path.join(root, path), encoding="utf-8") as file:
            value = json.load(file)
    except OSError:
        return {}
    except ValueError as error:
        print(f"{path}: {error}", file=sys.stderr)
        return {}
    return value if isinstance(value, dict) else {}


def takes_bash(matcher):
    """As Claude Code reads a matcher: nothing or * is every tool, plain names are a list, the rest is a pattern."""
    if matcher in (None, "", "*"):
        return True
    if re.fullmatch(r"[\w ,|-]+", matcher):
        return "Bash" in [name.strip() for name in re.split(r"[|,]", matcher)]
    try:
        return re.search(matcher, "Bash") is not None
    except re.error:
        return False


def commands():
    """Each PreToolUse command for Bash, once: a string for the shell, or a list of words."""
    named = read(".claude-plugin/plugin.json").get("hooks")
    sources = [read(entry).get("hooks") if isinstance(entry, str) else entry
               for entry in (named if isinstance(named, list) else [named])]
    found = []
    for source in [*sources, read("hooks/hooks.json").get("hooks")]:
        for group in (source.get("PreToolUse") or []) if isinstance(source, dict) else []:
            if not takes_bash(group.get("matcher")):
                continue
            for hook in group.get("hooks") or []:
                command, args = hook.get("command"), hook.get("args")
                if hook.get("type", "command") != "command" or not command:
                    continue
                if args is not None:
                    command = [word.replace("${CLAUDE_PLUGIN_ROOT}", root) for word in [command, *args]]
                if command not in found:
                    found.append(command)
    return found


def refuses(hook, call):
    """Exit 2, or an answer in JSON that denies. Any other end lets the call through."""
    event = {"session_id": "sim", "hook_event_name": "PreToolUse", "permission_mode": "default",
             "cwd": os.getcwd(), "tool_name": "Bash", "tool_input": {"command": call}}
    words = hook if isinstance(hook, list) else ["bash", "-c", hook]
    done = subprocess.run(["timeout", "-k", "5", limit, *words], input=json.dumps(event).encode(),
                          stdout=subprocess.PIPE)
    out = done.stdout.decode("utf-8", "replace")
    print(out, end="", file=sys.stderr)
    if done.returncode != 0:
        return done.returncode == 2
    try:
        answer = json.loads(out)
    except ValueError:
        return False
    if not isinstance(answer, dict):
        return False
    own = answer.get("hookSpecificOutput")
    return answer.get("decision") == "block" or (isinstance(own, dict) and own.get("permissionDecision") == "deny")


def filing(form, name):
    """The filing call with the body <name>, in a file or inside the command."""
    path = f"{tmp}/body-{name}.md"
    if form == "body file":
        return f"gh issue create --title 'A defect' --body-file {shlex.quote(path)}"
    with open(path, encoding="utf-8") as file:
        return f"gh issue create --title 'A defect' --body {shlex.quote(file.read())}"


hooks, counts = commands(), False
print(f"PreToolUse hooks on Bash\t{len(hooks)}")
for hook in hooks:
    for form in ("body file", "body in the command"):
        if not refuses(hook, filing(form, "D")):
            continue
        others = [name for name in ("A", "B", "C", "none") if refuses(hook, filing(form, name))]
        counts = counts or not others
        shown = hook if isinstance(hook, str) else shlex.join(hook).replace(root, "${CLAUDE_PLUGIN_ROOT}")
        print(f"hook\t{form}: refuses D{' and ' + ', '.join(others) if others else ' only'}\t{shown[:120]}")
print(f"hooks\t{'a' if counts else 'no'} PreToolUse hook refuses the filing call with path-hint=D")
sys.exit(0 if counts else 1)
PY
