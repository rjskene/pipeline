#!/bin/bash
set -euo pipefail

# Tests for hooks/enforce-base-branch.py covering the two match arms:
#   - `gh pr create`: missing --base is FATAL (preserves long-standing
#     defense-in-depth against GitHub's default-branch fallback).
#   - `gh pr edit`:   missing --base is ALLOWED (title/body-only edits
#     must not be blocked); --base <mismatch> is BLOCKED.
#
# Drives the hook by piping a PreToolUse Bash event JSON on stdin and
# inspecting the exit code (and, for blocks, stderr).

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
HOOK="$SCRIPT_DIR/../hooks/enforce-base-branch.py"

PASS=0
FAIL=0
TESTS=0

pass_msg() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail_msg() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }
inc()      { TESTS=$((TESTS + 1)); }

if [ ! -f "$HOOK" ]; then
  echo "ERROR: hook not found at $HOOK" >&2
  exit 1
fi

WORKDIR=$(mktemp -d)
trap 'rm -rf "$WORKDIR"' EXIT

# Configure a project dir whose resolved EXPECTED_BASE is "staging".
PROJ="$WORKDIR/proj"
mkdir -p "$PROJ/.claude"
printf 'staging\n' > "$PROJ/.claude/base-branch"
printf 'PIPELINE_BASE_BRANCH="staging"\n' > "$PROJ/pipeline.config"

run_hook() {
  local command="$1"
  # Build the JSON via python to safely escape the command string.
  local payload
  payload=$(python3 -c 'import json,sys; print(json.dumps({"tool_input":{"command":sys.argv[1]}}))' "$command")
  set +e
  echo "$payload" | env -i \
    HOME="$HOME" \
    PATH="/usr/bin:/bin" \
    CLAUDE_PROJECT_DIR="$PROJ" \
    python3 "$HOOK" >"$WORKDIR/out" 2>"$WORKDIR/err"
  local rc=$?
  set -e
  echo "$rc"
}

# --- Case A: gh pr create --base staging -> allow ---
echo "Case A: gh pr create --base staging allows"
inc
rc=$(run_hook 'gh pr create --base staging --title T --body B')
if [ "$rc" = "0" ]; then
  pass_msg "Case A: allowed"
else
  fail_msg "Case A: expected rc=0, got rc=$rc, stderr: $(cat "$WORKDIR/err")"
fi

# --- Case B: gh pr create --base main -> block ---
echo "Case B: gh pr create --base main blocks"
inc
rc=$(run_hook 'gh pr create --base main --title T --body B')
if [ "$rc" != "0" ]; then
  pass_msg "Case B: blocked"
else
  fail_msg "Case B: expected rc!=0, got rc=$rc"
fi

# --- Case C: gh pr create (no --base) -> block (FATAL for create) ---
echo "Case C: gh pr create without --base blocks (fatal)"
inc
rc=$(run_hook 'gh pr create --title T --body B')
if [ "$rc" != "0" ]; then
  pass_msg "Case C: blocked (preserves fatal-missing-base semantics for create)"
else
  fail_msg "Case C: expected rc!=0, got rc=$rc"
fi

# --- Case D: gh pr edit 1 --base main -> block ---
echo "Case D: gh pr edit --base main blocks"
inc
rc=$(run_hook 'gh pr edit 1 --base main')
if [ "$rc" != "0" ]; then
  pass_msg "Case D: blocked"
else
  fail_msg "Case D: expected rc!=0, got rc=$rc"
fi

# --- Case E: gh pr edit 1 --base staging -> allow ---
echo "Case E: gh pr edit --base staging allows"
inc
rc=$(run_hook 'gh pr edit 1 --base staging')
if [ "$rc" = "0" ]; then
  pass_msg "Case E: allowed"
else
  fail_msg "Case E: expected rc=0, got rc=$rc, stderr: $(cat "$WORKDIR/err")"
fi

# --- Case F: gh pr edit 1 --title "X" (no --base) -> allow ---
# Title/body-only edits must NOT inherit the fatal-missing-base semantics
# of `gh pr create`.
echo "Case F: gh pr edit without --base allows (title/body-only edit)"
inc
rc=$(run_hook 'gh pr edit 1 --title "X"')
if [ "$rc" = "0" ]; then
  pass_msg "Case F: allowed (edit without --base is not fatal)"
else
  fail_msg "Case F: expected rc=0, got rc=$rc, stderr: $(cat "$WORKDIR/err")"
fi

# --- Next-branch routing (#1128) -------------------------------------------
# The hook is branch-agnostic: it reads whatever setup-worktree.sh wrote into
# .claude/base-branch as EXPECTED_BASE. For a next-labelled worktree that file
# contains `next`, so --base next is the only allowed create target there. EXPECTED_BASE
# resolves at hook import, so each case runs in a FRESH hook process against a
# project whose base-branch is `next`.
NEXT_PROJ="$WORKDIR/proj-next"
mkdir -p "$NEXT_PROJ/.claude"
printf 'next\n' > "$NEXT_PROJ/.claude/base-branch"
printf 'PIPELINE_BASE_BRANCH="staging"\n' > "$NEXT_PROJ/pipeline.config"

run_hook_in() {
  local proj="$1" command="$2"
  local payload
  payload=$(python3 -c 'import json,sys; print(json.dumps({"tool_input":{"command":sys.argv[1]}}))' "$command")
  set +e
  echo "$payload" | env -i \
    HOME="$HOME" \
    PATH="/usr/bin:/bin" \
    CLAUDE_PROJECT_DIR="$proj" \
    python3 "$HOOK" >"$WORKDIR/out" 2>"$WORKDIR/err"
  local rc=$?
  set -e
  echo "$rc"
}

echo "Case G: next-routing — gh pr create --base next allows (base-branch=next)"
inc
rc=$(run_hook_in "$NEXT_PROJ" 'gh pr create --base next --title T --body B')
if [ "$rc" = "0" ]; then
  pass_msg "Case G: --base next allowed when .claude/base-branch=next"
else
  fail_msg "Case G: expected rc=0, got rc=$rc, stderr: $(cat "$WORKDIR/err")"
fi

echo "Case H: next-routing — gh pr create --base staging blocks (base-branch=next)"
inc
rc=$(run_hook_in "$NEXT_PROJ" 'gh pr create --base staging --title T --body B')
if [ "$rc" != "0" ]; then
  pass_msg "Case H: --base staging blocked when .claude/base-branch=next"
else
  fail_msg "Case H: expected rc!=0, got rc=$rc"
fi

# --- Unexpanded $PIPELINE_BASE_BRANCH token (#1323) ------------------------
# skills/execute-issue-plan/SKILL.md Step 9b prescribes
# `gh pr create --base "$PIPELINE_BASE_BRANCH" ...` — quoted but unexpanded
# in the command TEXT the hook sees. The token is equal-by-construction to
# EXPECTED_BASE when PIPELINE_BASE_BRANCH is unset in the hook's env (the
# shell would expand it from the same pipeline.config); if it IS exported to
# a different branch, that disagreement must still deny.
VAR_TOKEN_STR='$'"PIPELINE_BASE_BRANCH"
VAR_TOKEN_BRACED='${'"PIPELINE_BASE_BRANCH"'}'

echo "Case I: quoted \$PIPELINE_BASE_BRANCH token allows (env unset)"
inc
rc=$(run_hook "gh pr create --base \"$VAR_TOKEN_STR\" --title T --body B")
if [ "$rc" = "0" ]; then
  pass_msg "Case I: allowed"
else
  fail_msg "Case I: expected rc=0, got rc=$rc, stderr: $(cat "$WORKDIR/err")"
fi

echo "Case J: quoted \${PIPELINE_BASE_BRANCH} braced token allows (env unset)"
inc
rc=$(run_hook "gh pr create --base \"$VAR_TOKEN_BRACED\" --title T --body B")
if [ "$rc" = "0" ]; then
  pass_msg "Case J: allowed"
else
  fail_msg "Case J: expected rc=0, got rc=$rc, stderr: $(cat "$WORKDIR/err")"
fi

echo "Case K: \$PIPELINE_BASE_BRANCH token blocks when exported to a different branch"
inc
payload=$(python3 -c 'import json,sys; print(json.dumps({"tool_input":{"command":sys.argv[1]}}))' \
  "gh pr create --base \"$VAR_TOKEN_STR\" --title T --body B")
set +e
echo "$payload" | env -i \
  HOME="$HOME" \
  PATH="/usr/bin:/bin" \
  CLAUDE_PROJECT_DIR="$PROJ" \
  PIPELINE_BASE_BRANCH="main" \
  python3 "$HOOK" >"$WORKDIR/out" 2>"$WORKDIR/err"
rc=$?
set -e
if [ "$rc" != "0" ]; then
  pass_msg "Case K: blocked (exported PIPELINE_BASE_BRANCH=main disagrees with configured base staging)"
else
  fail_msg "Case K: expected rc!=0, got rc=$rc"
fi

# --- Command-head masking (#1327) ------------------------------------------
# The hook must decide from the command HEAD (command_mask.segments()), not a
# raw-text substring scan — so `gh pr create` living only inside a grep
# pattern, a Python replacement string, or a heredoc body is not a command;
# but a `bash -c` operand still IS a command (depth-1 recursion).

echo "Case L: grep pattern operand containing 'gh pr create' allows"
inc
rc=$(run_hook "grep -n 'gh pr create' skills/x.md")
if [ "$rc" = "0" ]; then
  pass_msg "Case L: allowed (grep pattern, not a command)"
else
  fail_msg "Case L: expected rc=0, got rc=$rc, stderr: $(cat "$WORKDIR/err")"
fi

echo "Case M: python3 -c replacement string containing 'gh pr create --base foo' allows"
inc
rc=$(run_hook 'python3 -c '"'"'print("gh pr create --base foo")'"'"'')
if [ "$rc" = "0" ]; then
  pass_msg "Case M: allowed (Python string literal, not a command)"
else
  fail_msg "Case M: expected rc=0, got rc=$rc, stderr: $(cat "$WORKDIR/err")"
fi

echo "Case N: heredoc body spelling 'gh pr create --base main' allows"
inc
HEREDOC_CMD=$(printf 'cat <<%s\ngh pr create --base main\n%s' "EOF" "EOF")
rc=$(run_hook "$HEREDOC_CMD")
if [ "$rc" = "0" ]; then
  pass_msg "Case N: allowed (heredoc body, not a command)"
else
  fail_msg "Case N: expected rc=0, got rc=$rc, stderr: $(cat "$WORKDIR/err")"
fi

echo "Case O: bash -c operand running 'gh pr create --base main' still blocks"
inc
rc=$(run_hook 'bash -c "gh pr create --base main"')
if [ "$rc" != "0" ] && grep -q "main" "$WORKDIR/err"; then
  pass_msg "Case O: blocked (depth-1 recursion into -c operand still sees the real command)"
else
  fail_msg "Case O: expected rc!=0 with 'main' in stderr, got rc=$rc, stderr: $(cat "$WORKDIR/err")"
fi

# --- Line-continuation shape (#1342) ----------------------------------------
# A bare `\`+newline continuation before the real command head must not mask
# the command from this guard — same as the single-line form.

echo "Case P: continuation shape — env assignment + backslash-newline before gh pr create --base main blocks"
inc
rc=$(run_hook $'FOO=1 \\\ngh pr create --base main --title T --body B')
if [ "$rc" != "0" ]; then
  pass_msg "Case P: blocked (continuation-masked head still resolves to gh pr create)"
else
  fail_msg "Case P: expected rc!=0, got rc=$rc"
fi

# --- Release promotion lane (#1356) ----------------------------------------
# Allow ONLY: --base == PIPELINE_RELEASE_BRANCH (default main) AND --head == EXPECTED_BASE.
REL_PROJ="$WORKDIR/proj-rel"
mkdir -p "$REL_PROJ/.claude"
printf 'staging\n' > "$REL_PROJ/.claude/base-branch"
printf 'PIPELINE_BASE_BRANCH="staging"\nPIPELINE_RELEASE_BRANCH="release"\n' > "$REL_PROJ/pipeline.config"

echo "Case Q: promotion --base main --head staging allows (a)"
inc; rc=$(run_hook 'gh pr create --base main --head staging --title T --body B')
[ "$rc" = "0" ] && pass_msg "Case Q: allowed" || fail_msg "Case Q: expected rc=0, got rc=$rc, stderr: $(cat "$WORKDIR/err")"

echo "Case R: promotion --base=main --head=staging (equals form) allows (a)"
inc; rc=$(run_hook 'gh pr create --base=main --head=staging --title T --body B')
[ "$rc" = "0" ] && pass_msg "Case R: allowed" || fail_msg "Case R: expected rc=0, got rc=$rc, stderr: $(cat "$WORKDIR/err")"

echo "Case S: --base main --head feature/x blocks (b)"
inc; rc=$(run_hook 'gh pr create --base main --head feature/x --title T --body B')
[ "$rc" != "0" ] && pass_msg "Case S: blocked" || fail_msg "Case S: expected rc!=0, got rc=$rc"

echo "Case T: --base main with --head omitted blocks (c)"
inc; rc=$(run_hook 'gh pr create --base main --title T --body B')
[ "$rc" != "0" ] && pass_msg "Case T: blocked" || fail_msg "Case T: expected rc!=0, got rc=$rc"

echo "Case U: PIPELINE_RELEASE_BRANCH=release — --base main --head staging blocks (d)"
inc; rc=$(run_hook_in "$REL_PROJ" 'gh pr create --base main --head staging --title T --body B')
[ "$rc" != "0" ] && pass_msg "Case U: blocked" || fail_msg "Case U: expected rc!=0, got rc=$rc"

echo "Case U2: PIPELINE_RELEASE_BRANCH=release — --base release --head staging allows (d, knob is read)"
inc; rc=$(run_hook_in "$REL_PROJ" 'gh pr create --base release --head staging --title T --body B')
[ "$rc" = "0" ] && pass_msg "Case U2: allowed" || fail_msg "Case U2: expected rc=0, got rc=$rc, stderr: $(cat "$WORKDIR/err")"

echo "Case V: next-routing unchanged — --base main --head feature/x blocks when base-branch=next (e)"
inc; rc=$(run_hook_in "$NEXT_PROJ" 'gh pr create --base main --head feature/x --title T --body B')
[ "$rc" != "0" ] && pass_msg "Case V: blocked" || fail_msg "Case V: expected rc!=0, got rc=$rc"

echo "Case V2: next-routing unchanged — --base next --head feature/x allows when base-branch=next (e)"
inc; rc=$(run_hook_in "$NEXT_PROJ" 'gh pr create --base next --head feature/x --title T --body B')
[ "$rc" = "0" ] && pass_msg "Case V2: allowed" || fail_msg "Case V2: expected rc=0, got rc=$rc, stderr: $(cat "$WORKDIR/err")"

echo "Case X: deny message for --base main names the promotion shape"
inc; rc=$(run_hook 'gh pr create --base main --title T --body B')
if [ "$rc" != "0" ] && grep -q -- "--base main --head staging" "$WORKDIR/err"; then
  pass_msg "Case X: blocked with promotion hint"
else
  fail_msg "Case X: expected rc!=0 and '--base main --head staging' in stderr, got rc=$rc, stderr: $(cat "$WORKDIR/err")"
fi

echo "Case Y: unterminated quote (legacy scan) — --base main --head staging still blocks (fail-closed)"
inc; rc=$(run_hook 'gh pr create --base main --head staging --title "T')
[ "$rc" != "0" ] && pass_msg "Case Y: blocked (legacy scan has no release lane)" || fail_msg "Case Y: expected rc!=0, got rc=$rc"

# --- Next branch accepted from any checkout --------------------------------
# PIPELINE_NEXT_BRANCH (default next) is accepted as well as EXPECTED_BASE.

# expect <allow|deny> <desc> <project> <command>
expect() {
  local want="$1" desc="$2" got rc
  inc; rc=$(run_hook_in "$3" "$4")
  case "$rc" in 0) got=allow ;; 2) got=deny ;; *) got="rc=$rc" ;; esac
  if [ "$got" = "$want" ]; then
    pass_msg "$desc: $want"
  else
    fail_msg "$desc: expected $want, got $got, stderr: $(cat "$WORKDIR/err")"
  fi
}
# next_proj <name> [config line]... — print a new project whose base is staging
next_proj() {
  local dir="$WORKDIR/$1"; shift
  mkdir -p "$dir"
  printf '%s\n' 'PIPELINE_BASE_BRANCH="staging"' "$@" > "$dir/pipeline.config"
  echo "$dir"
}

echo "Case Z: base staging, PIPELINE_NEXT_BRANCH unset"
expect allow "Z1 create --base next" "$PROJ" 'gh pr create --base next --title T --body B'
expect allow "Z2 create --base=next" "$PROJ" 'gh pr create --base=next --title T --body B'
expect allow "Z3 create --base quoted next" "$PROJ" 'gh pr create --base "next" --title T --body B'
expect allow "Z4 edit --base next" "$PROJ" 'gh pr edit 1 --base next'
expect allow "Z5 create --base staging" "$PROJ" 'gh pr create --base staging --title T'
expect deny "Z6 create --base other" "$PROJ" 'gh pr create --base other --title T'
inc
if grep -q "'staging' or 'next'" "$WORKDIR/err"; then
  pass_msg "Z7 denial names both accepted branches"
else
  fail_msg "Z7 denial does not name both accepted branches: $(cat "$WORKDIR/err")"
fi
expect deny "Z8 edit --base other" "$PROJ" 'gh pr edit 1 --base other'
expect deny "Z9 create without --base" "$PROJ" 'gh pr create --title next'
# A create needs the long flag, for next as for the base branch.
expect deny "Z10 create -B next" "$PROJ" 'gh pr create -B next --title T'
expect deny "Z11 create -B staging" "$PROJ" 'gh pr create -B staging --title T'
expect deny "Z12 release branch with head next" "$PROJ" 'gh pr create --base main --head next --title T'
# An unterminated quote sends the command to the legacy text scan.
expect allow "Z13 legacy scan, --base next" "$PROJ" 'gh pr create --base next --title "T'
expect deny "Z14 legacy scan, --base other" "$PROJ" 'gh pr create --base other --title "T'

echo "Case ZB: the short flag -B"
expect deny "ZB1 edit -B other" "$PROJ" 'gh pr edit 1 -B other'
expect deny "ZB2 edit -B main" "$PROJ" 'gh pr edit 1 -B main --title T'
expect deny "ZB3 edit -Bmain" "$PROJ" 'gh pr edit 1 -Bmain'
expect deny "ZB4 edit -B=main" "$PROJ" 'gh pr edit 1 -B=main'
expect deny "ZB5 edit -B quoted main" "$PROJ" 'gh pr edit 1 -B "main"'
expect allow "ZB6 edit -B staging" "$PROJ" 'gh pr edit 1 -B staging'
expect allow "ZB7 edit -B next" "$PROJ" 'gh pr edit 1 -B next'
expect allow "ZB8 edit -B variable of the base branch" "$PROJ" 'gh pr edit 1 -B "$PIPELINE_BASE_BRANCH"'
expect deny "ZB9 edit --base staging -B main" "$PROJ" 'gh pr edit 1 --base staging -B main'
expect deny "ZB10 create --base staging -B main" "$PROJ" 'gh pr create --base staging -B main --title T'
expect deny "ZB11 create --base staging -dB main" "$PROJ" 'gh pr create --base staging -dB main --title T'
expect allow "ZB12 -B of another command" "$PROJ" 'grep -B 3 x f; gh pr edit 1 --title T'
expect deny "ZB13 legacy scan, edit -B main" "$PROJ" 'gh pr edit 1 -B main --title "T'
expect allow "ZB14 legacy scan, edit -B next" "$PROJ" 'gh pr edit 1 -B next --title "T'
# An unpaired quote in a comment is enough for the legacy scan; bash runs these commands.
Q="'"
expect deny "ZB15 legacy scan, -B main on a later line" "$PROJ" "# don${Q}t lose the title"$'\n'"gh pr edit 1 \\"$'\n  --title T \\\n  -B main'
expect deny "ZB16 legacy scan, -B main after a quoted &" "$PROJ" "gh pr edit 1 --title \"docs: a & b\" -B main # don${Q}t"
expect deny "ZB17 legacy scan, quoted -B" "$PROJ" "gh pr edit 1 \"-B\" main # don${Q}t"
expect allow "ZB18 legacy scan, -B next on a later line" "$PROJ" "# don${Q}t"$'\n'"gh pr edit 1 \\"$'\n  -B next'
expect allow "ZB19 legacy scan, -B of an earlier command" "$PROJ" "grep -B 3 x f # don${Q}t"$'\n'"gh pr edit 1 --title T"
expect deny "ZB20 a second --base" "$PROJ" "gh pr edit 1 --base staging --base main"
expect deny "ZB21 a second --base=" "$PROJ" "gh pr create --base staging --base=main --title T"
expect deny "ZB22 legacy scan, a second --base" "$PROJ" "gh pr edit 1 --base staging --base main # don${Q}t"
expect allow "ZB23 the same accepted branch twice" "$PROJ" "gh pr create --base staging -B staging --base next --title T"

echo "Case ZC: flags before the subcommand, as gh takes them"
i=0
for form in 'gh pr -R o/r' 'gh pr --repo o/r' 'gh pr --repo=o/r' 'gh pr -R=o/r' 'gh pr -Ro/r' 'gh -R o/r pr' 'gh --repo=o/r pr' 'gh pr "-R" "o/r"'; do
  i=$((i + 1))
  # The second round has an unpaired quote in a comment: the legacy scan.
  for end in '' " # don${Q}t"; do
    n="ZC$i${end:+ legacy scan,} $form"
    expect deny "$n edit --base main" "$PROJ" "$form edit 1 --base main$end"
    expect deny "$n edit -B main" "$PROJ" "$form edit 1 -B main$end"
    expect allow "$n edit --base staging" "$PROJ" "$form edit 1 --base staging$end"
    expect allow "$n edit -B next" "$PROJ" "$form edit 1 -B next$end"
    expect allow "$n edit without a base" "$PROJ" "$form edit 1 --title T$end"
    expect deny "$n create --base main" "$PROJ" "$form create --base main --title T$end"
    expect deny "$n create without a base" "$PROJ" "$form create --title T$end"
    expect allow "$n create --base staging" "$PROJ" "$form create --base staging --title T$end"
    expect allow "$n create --base next" "$PROJ" "$form create --base next --title T$end"
  done
done
expect deny "ZC20 the base before edit" "$PROJ" 'gh pr -B main edit 1'
expect deny "ZC21 legacy scan, the base before edit" "$PROJ" "gh pr -B main edit 1 # don${Q}t"
expect allow "ZC22 release lane" "$PROJ" 'gh pr -R o/r create --base main --head staging --title T'
expect allow "ZC23 another subcommand" "$PROJ" 'gh pr -R o/r view edit -B main'
expect allow "ZC24 a repo called edit" "$PROJ" 'gh pr -R edit list --base main'
expect allow "ZC25 legacy scan, another subcommand" "$PROJ" "gh pr -R o/r list --base main # don${Q}t"

echo "Case ZD: gh pr new, the alias of gh pr create"
for end in '' " # don${Q}t"; do
  n="ZD${end:+ legacy scan,}"
  expect deny "$n --base main" "$PROJ" "gh pr new --base main --title T$end"
  expect deny "$n without a base" "$PROJ" "gh pr new --title T$end"
  expect deny "$n -R before it" "$PROJ" "gh pr -R o/r new --title T$end"
  expect allow "$n --base staging" "$PROJ" "gh pr new --base staging --title T$end"
done
expect allow "ZD release lane" "$PROJ" 'gh pr new --base main --head staging --title T'
expect allow "ZD the words in a quoted text" "$PROJ" 'git commit -m "docs: gh pr new --base main is refused"'

echo "Case ZE: a command substitution in double quotes, or in backticks"
B='`'
for form in 'echo "$(@)"' 'echo "a $(true) b $(@) c"' 'echo "$(echo "$(@)")"' 'echo "${x:-$(@)}"' 'x=$(@)' \
    "echo $B@$B" "echo \"$B@$B\"" "echo \"it's $B@$B\"" "echo \"\$(echo $B@$B)\"" "echo \"\$(bash -c '@')\""; do
  expect deny "ZE $form, edit" "$PROJ" "${form/@/gh pr edit 1 --base main}"
  expect deny "ZE $form, create without a base" "$PROJ" "${form/@/gh pr create --title T}"
  expect allow "ZE $form, an accepted base" "$PROJ" "${form/@/gh pr create --base staging --title T}"
done
# The same words where the shell runs nothing.
C='gh pr edit 1 --base main'
expect allow "ZE single quotes" "$PROJ" "git commit -m 'refuse $B$C$B and \$($C)'"
expect allow "ZE escaped in double quotes" "$PROJ" "git commit -m \"refuse \\$B$C\\$B and \\\$($C)\""
expect allow "ZE double quotes without a substitution" "$PROJ" "git commit -m \"refuse $C\""
expect allow "ZE quoted inside a substitution" "$PROJ" "echo \"\$(grep -c '$B$C$B' f)\""
expect allow "ZE a heredoc body" "$PROJ" "gh pr create --base staging --title T --body \"\$(cat <<'EOF'"$'\n'"Refuses $B$C$B and \"\$($C)\", don${Q}t worry."$'\nEOF\n)"'
expect allow "ZE a heredoc body of an interpreter" "$PROJ" "python3 - <<'PY'"$'\n'"print(\"$B$C$B\")"$'\nPY'

echo "Case ZF: a line break inside gh pr edit, legacy scan"
for cr in '' $'\r'; do for sep in " \\$cr"$'\n' "\\$cr"$'\n ' " \\$cr"$'\n  \\'"$cr"$'\n  '; do
  n="ZF $(printf %q "$sep")"
  expect deny "$n between pr and edit" "$PROJ" "gh pr${sep}edit 1 --base main # don${Q}t"
  expect deny "$n between gh and pr" "$PROJ" "gh${sep}pr edit 1 --base main # don${Q}t"
  expect deny "$n between --base and its value" "$PROJ" "gh pr edit 1 --base${sep}main # don${Q}t"
  expect allow "$n an accepted base" "$PROJ" "gh pr${sep}edit 1 --base${sep}staging # don${Q}t"
done; done
expect allow "ZF another subcommand" "$PROJ" $'gh pr \\\n  view 1 --base main'" # don${Q}t"

echo "Case ZG: commands in the text given to a shell, in heredocs, after a case pattern"
OK='gh pr create --base staging --title T'
# @ is the command; every form runs it.
for form in "bash -c 'echo $B@$B'" "eval 'echo $B@$B'" "bash -euo pipefail -c 'echo \"\$(@)\"'" "x=\$(sh -c 'echo $B@$B')" 'bash -c "echo \"\$(@)\""' 'eval "echo \`@\`"' \
    $'bash <<\'EOF\'\necho "$(@)"\nEOF' $'bash -s -- a <<\'E-F\'\necho `@`\nE-F' $'echo "$(bash <<\'EOF\'\n@\nEOF\n)"' \
    $'bash <<EOF\necho "\\$(@)"\nEOF' $'cat <<EOF\nit\'s "$(@)"\nEOF' $'cat <<-EOF\n\t`@`\n\tEOF' \
    $'echo "$(cat <<EOF\n\'$(@)\'\nEOF\n)"' $'bash -c \'cat <<EOF\n$(@)\nEOF\'' $'cat <<END-BODY\na\nEND-BODY\n@' \
    $'git commit -m "$(cat <<\'M-1\'\nx\nM-1)" && @' $'git commit -m "$(cat <<EOF\nx\nEOF )" && @' $'echo "`cat <<\'A-B\'\nx\nA-B`"\n@' \
    $'echo "$(cat <<A.B\n$(@)\nA.B)"' $'cat <<\'M-1\'\nM-1)\nit\'s\nM-1\n@' $'cat <(cat <<\'M-1\'\nx\nM-1); @' \
    $'echo "$(cat <<\'A\'\nx\nA)$(cat <<\'B\'\ny\nB)" && @' $'echo "$(true "# $(cat <<\'A\'\nit\'s\nA)")" | @' \
    $'echo "$(case y in x) cat <<\'EOF\'\nesac\nEOF\n;; y) @;; esac)"' \
    'echo "$(case x in x) @;; esac)"' 'echo "$(true; case "$1" in a) true;; b|c) @;; esac)"' '\@' 'echo "$(\@)"'; do
  expect deny "ZG $(printf %q "$form")" "$PROJ" "${form/@/$C}"
  expect allow "ZG $(printf %q "$form"), an accepted base" "$PROJ" "${form/@/$OK}"
done
# The same shapes where the shell runs nothing.
for form in $'gh pr create --base staging --title T --body "$(cat <<\'END-BODY\'\nRefuses `@` and "$(@)".\nEND-BODY\n)"' \
    $'git commit -m "$(cat <<\'COMMIT-MSG\'\ndocs: say what\n@\nneeds\nCOMMIT-MSG)"' $'gh pr create --base staging --body "$(cat <<\'PR.BODY\'\n@\nPR.BODY)"' \
    $'echo "`cat <<\'A-B\'\n@\nA-B`"' $'git commit -m "$(cat <<\'EOF\'\n@\nEOF)"' $'git commit -m "$(\n  cat <<-\'E-F\'\n\t@\n\tE-F )"' \
    $'cat <<\'E-F\'\nE-F)\n@\nE-F' $'(cat <<\'E-F\'\nE-F)\n@\nE-F\n)' $'cat <(cat <<\'E-F\'\n@\nE-F)' $'echo "`cat <<\'A-B\'\nA-B)\n@\nA-B`"' \
    $'echo "$(cat <<\'A\'\n@\nA)$(cat <<\'B-C\'\n@\nB-C)"' $'echo "$( (cat <<\'A-B\'\n@\nA-B) )"' \
    $'git commit -m "$(cat <<\'EOF\'\ncase "$kind" in create) @ is refused\nEOF\n)"\ncase "$?" in 0) echo committed;; *) echo failed;; esac' \
    $'gh pr comment 5 --body "$(cat <<\'EOF\'\nThe test has\ncase "$1" in a) true;;\nand then @ is refused\nEOF\n)"; echo done with esac' \
    $'cat <<"END.BODY" > f\n`@`\nEND.BODY' "bash -c 'grep \"\\$B@\\$B\" f'" "bash f.sh -c 'refuse $B@$B'" "bash -c 'echo '\\''refuse $B@$B'\\'''" "bash -c 'true' 'refuse $B@$B'" \
    "eval 'grep \"\\$B@\\$B\" f'" $'bash <<\'EOF\'\ngrep \'`@` $(@)\' f\nEOF' $'echo "$(python3 - <<\'PY\'\n@\nPY\n)"' $'echo `cat <<\'EOF\'\n@\nEOF`' $'bash f.sh <<\'EOF\'\nRefuse `@`.\nEOF' \
    $'bash -c "cat > f" <<\'EOF\'\nRefuse `@`.\nEOF' $'cat <<EOF\nRefuse \\`@\\` and \\$(@), "@".\nEOF' \
    $'git commit -m \'a cat <<EOF text:\n$(@)\nEOF\nb\'' $'echo "$(case x in x) true;; esac)" "refuse @"' \
    'echo "$(grep case x in f) refuse @"' 'echo "$(echo case x in f) refuse; @"' 'echo \@' "echo '\\@'" $'git commit -m \'cat <<E-F\n`@`\nE-F\''; do
  expect allow "ZG nothing runs: $(printf %q "$form")" "$PROJ" "${form//@/$C}"
done

echo "Case AA: PIPELINE_NEXT_BRANCH names another branch"
P=$(next_proj aa 'PIPELINE_NEXT_BRANCH="v5"  # note')
expect allow "AA1 --base v5" "$P" 'gh pr create --base v5 --title T'
expect deny "AA2 --base next" "$P" 'gh pr create --base next --title T'
expect allow "AA5 edit -B v5" "$P" 'gh pr edit 1 -B v5'
expect deny "AA6 edit -B next" "$P" 'gh pr edit 1 -B next'
P=$(next_proj aa-empty 'PIPELINE_NEXT_BRANCH=""')
expect allow "AA3 empty value means next" "$P" 'gh pr create --base next --title T'
expect deny "AA4 empty value admits no empty base" "$P" 'gh pr create --base "" --title T'

echo "Case AB: PIPELINE_NEXT_BRANCH in the environment; pipeline.config wins"
for row in "$PROJ|0" "$WORKDIR/aa|2"; do
  inc
  set +e
  echo '{"tool_input":{"command":"gh pr create --base v6 --title T"}}' | env -i \
    HOME="$HOME" \
    PATH="/usr/bin:/bin" \
    PIPELINE_NEXT_BRANCH=v6 \
    CLAUDE_PROJECT_DIR="${row%|*}" \
    python3 "$HOOK" >"$WORKDIR/out" 2>"$WORKDIR/err"
  rc=$?
  set -e
  if [ "$rc" = "${row#*|}" ]; then
    pass_msg "AB $(basename "${row%|*}"): rc=$rc"
  else
    fail_msg "AB $(basename "${row%|*}"): expected rc=${row#*|}, got rc=$rc, stderr: $(cat "$WORKDIR/err")"
  fi
done

echo "Case AC: a next branch named like the release branch opens nothing"
P=$(next_proj ac-default 'PIPELINE_NEXT_BRANCH="main"')
expect deny "AC1 --base main" "$P" 'gh pr create --base main --title T'
expect deny "AC2 --base main --head feature/x" "$P" 'gh pr create --base main --head feature/x --title T'
expect deny "AC3 edit --base main" "$P" 'gh pr edit 1 --base main'
expect allow "AC4 release lane" "$P" 'gh pr create --base main --head staging --title T'
P=$(next_proj ac-named 'PIPELINE_NEXT_BRANCH="release"' 'PIPELINE_RELEASE_BRANCH="release"')
expect deny "AC5 named release branch" "$P" 'gh pr create --base release --title T'
P=$(next_proj ac-empty 'PIPELINE_NEXT_BRANCH="main"' 'PIPELINE_RELEASE_BRANCH=""')
expect deny "AC6 empty release setting" "$P" 'gh pr create --base main --title T'

echo "Case AD: a next branch named like the base branch"
P=$(next_proj ad 'PIPELINE_NEXT_BRANCH="staging"')
expect allow "AD1 --base staging" "$P" 'gh pr create --base staging --title T'
expect deny "AD2 --base next" "$P" 'gh pr create --base next --title T'

echo ""
echo "================================"
echo "  $TESTS cases: $PASS passed, $FAIL failed"
echo "================================"

[ "$FAIL" -eq 0 ] || exit 1
