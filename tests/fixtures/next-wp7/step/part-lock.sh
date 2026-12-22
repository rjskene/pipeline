# --- The lock, rows l and m --------------------------------------------------------------------------
fresh; issue 1; issue 2; issue 3
forged() { # a locked file changed after the check that was green
  good_executor "$1"; leave "$1"; LEFT=1; in_wt "$1" 'echo true > tests/a1.sh; git add -A; git commit -qm x; git push -q'
  jq --arg h "$(git -C "$(wt 1)" rev-parse HEAD)" '.head=$h | .tree_head=$h' "$STATE/check-1.json" > "$D/x" && mv "$D/x" "$STATE/check-1.json"
}
base_moves() { good_executor "$1"; on_staging "mkdir -p tests; echo 'grep -q done src/$(field "$1" issue).txt # base' > tests/a$(field "$1" issue).sh"; }
rechecked() { # rebases with the base's text, which the lock allows
  in_wt "$1" 'git fetch -q origin; git rebase origin/staging || { git checkout --ours tests; git add -A; GIT_EDITOR=true git rebase --continue; }; ! git ls-remote --exit-code origin "refs/heads/'"$(field "$1" branch)"'" || git push -q --force-with-lease origin HEAD'
  table "$(rows "$(field "$1" issue)")" "$1"
}
moves_again() { rechecked "$1"; on_staging "echo '# again' >> tests/a3.sh"; }
ACT=([1/executor]=forged [2/executor]=base_moves [3/executor]=base_moves [2/acceptance/recheck]=rechecked [3/acceptance/recheck]=moves_again)
drive
next_check WP7-1l "LOCK=mismatch: lock-mismatch, and nobody is sent" 'parked 1 lock-mismatch && [ "$(sent "issue=1 ")" = 2 ]'
next_check WP7-1m "LOCK=recheck: the acceptance agent looks again, the lock is recorded again and the issue goes on" \
  'merged 2 && [ "$(sent "role=acceptance issue=2 attempt=1 task=recheck")" = 1 ] && [ "$(count_on issues/2 "## Acceptance tests")" = 2 ]'
next_check WP7-1m "... at most twice, then lock-recheck-exhausted" \
  'parked 3 lock-recheck-exhausted && [ "$(sent "role=acceptance issue=3 attempt=1 task=recheck")" = 2 ]'
