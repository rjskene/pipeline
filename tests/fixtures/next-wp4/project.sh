# project.sh — helpers for tests/test-next-lock.sh, which provides T, NEXT and the
# next_* helpers. Issue 7 has a worktree with an acceptance commit; its base is staging.

TABLE='| Case | Mode | File | Test |
|---|---|---|---|
| A1 | fail-first | tests/test_cart.py | test_total_has_tax |
| A2 | regression | tests/test_old.py | test_empty_cart |
| A3 | review | - | - |'

# lock_project <name>: sets D (case folder), P (project) and W (the issue's worktree).
# test_cart.py is new, test_old.py is changed; run-tests.sh is a configured guard file.
lock_project() {
  D="$T/$1"; P="$D/project"; W="$D/wt"
  next_repo "$D"; next_gh_stub "$D"
  mkdir -p "$P/tests"
  printf 'line %s\n' 1 2 3 4 5 6 7 8 9 > "$P/tests/test_old.py"
  printf 'guard %s\n' 1 2 3 4 5 6 7 8 9 > "$P/run-tests.sh"; chmod +x "$P/run-tests.sh"
  echo code > "$P/app.py"
  base_commit
  printf '%s\n' 'PIPELINE_REPO="acme/app"' 'PIPELINE_BASE_BRANCH="staging"' \
    'PIPELINE_NEXT_LOCK_PATHS="run-tests.sh"' > "$P/pipeline.config"
  git -C "$P" worktree add -q "$W" -b feature/issue-7
  echo new > "$W/tests/test_cart.py"
  sed -i '9s/.*/line 9 accepted/' "$W/tests/test_old.py"
  branch_commit
}
# lock_ready <name>: a project whose manifest is recorded and posted.
lock_ready() { lock_project "$1"; record && post "$OUT"; }

# base_commit, branch_commit: commit everything on the base (and push), or on the branch.
base_commit() { git -C "$P" add -A . ':!pipeline.config' && git -C "$P" commit -qm "chore: base" && git -C "$P" push -q origin staging; }
branch_commit() { git -C "$W" add -A && git -C "$W" commit -qm "test: branch"; }
rebase() { git -C "$W" fetch -q origin && git -C "$W" rebase -q origin/staging >/dev/null 2>&1; }

# lock [VAR=value...] <next-lock.sh arguments>: sets OUT, ERR and RC. LOCK_CWD overrides
# the folder, TABLE is stdin. A clean environment keeps the operator's PIPELINE_* out.
lock() {
  local vars=()
  while [[ "${1:-}" == *=* ]]; do vars+=("$1"); shift; done
  OUT="$(cd "${LOCK_CWD:-$W}" && env -i PATH="$D/bin:$PATH" HOME="$HOME" GIT_CONFIG_GLOBAL=/dev/null \
    GIT_CONFIG_SYSTEM=/dev/null "${vars[@]}" bash "$NEXT/scripts/next-lock.sh" "$@" 2>"$D/err" <<<"$TABLE")"; RC=$?
  ERR="$(cat "$D/err")"
}
record() { lock record 7 --cases - "$@"; }
# verdict <token> <exit> <files>: verify prints that one line, and nothing else.
verdict() { lock verify 7; [ "$OUT" = "LOCK=$1 issue=#7 files=$3" ] && [ "$RC" -eq "$2" ] || { echo "    got $RC: $OUT / $ERR"; return 1; }; }
json() { sed -n '/^```json$/,/^```$/p' <<<"$1" | sed '1d;$d'; }

# post [<association>:]<body>...: the issue's comments, oldest first, by an OWNER unless
# an association is given.
post() {
  local body by comments='[]' n=0
  for body in "$@"; do
    by=OWNER
    [[ ! "$body" =~ ^([A-Z]+): ]] || { by="${BASH_REMATCH[1]}"; body="${body#*:}"; }
    n=$((n+1))
    comments="$(jq -c --arg b "$body" --arg by "$by" --arg at "2026-12-01T00:00:0${n}Z" \
      '. + [{body: $b, createdAt: $at, author: {login: "someone"}, authorAssociation: $by}]' <<<"$comments")"
  done
  next_gh_reset "$D"
  next_gh_rule "$D" 'issue view 7 --repo acme/app --json body,comments' 0 \
    "$(jq -c '{body: "the issue", comments: .}' <<<"$comments")"
}
