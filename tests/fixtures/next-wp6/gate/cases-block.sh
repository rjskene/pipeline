# cases-block.sh — fullsend-block-merge.sh (WP6 case 8, as the build plan's 2.13 has it).
# Sourced by tests/test-next-gate.sh.

gate_project block; ready 8
TAIL="comment=skipped label=skipped"
files() { (cd "$P" && find . -path ./.git -prune -o -type f -exec sha256sum {} + | sort); }
BEFORE="$(files)"
shell 'bash "$S/fullsend-block-merge.sh" 7:block-lock-mismatch'
next_check WP6-8 "the block script prints its line and writes nothing" \
  '[ $RC -eq 0 ] && [ "$OUT" = "BLOCK: issue=#7 pr=#70 reason=block-lock-mismatch $TAIL" ] && ! grep -v "^pr list " "$D/gh.log" && [ "$BEFORE" = "$(files)" ]'
shell 'bash "$S/fullsend-block-merge.sh" 7:no-verdict 8:block-ci 9:block-no-pr'
next_check - "one line per issue, in order; without a worktree the pull request is none" \
  '[ $RC -eq 0 ] && [ "$OUT" = "BLOCK: issue=#7 pr=#70 reason=no-verdict $TAIL
BLOCK: issue=#8 pr=#80 reason=block-ci $TAIL
BLOCK: issue=#9 pr=#none reason=block-no-pr $TAIL" ]'
shell 'bash "$S/fullsend-block-merge.sh" 7: 7'
next_check - "no token: unknown" '[ $RC -eq 0 ] && [ "$(grep -c " pr=#70 reason=unknown $TAIL$" <<<"$OUT")" -eq 2 ]'
CWD="$W" shell 'bash "$S/fullsend-block-merge.sh" 7:block-ci'
next_check - "called from a worktree" '[ "$OUT" = "BLOCK: issue=#7 pr=#70 reason=block-ci $TAIL" ]'
next_gh_rule "$D" 'pr list *' 1 'gh: no network'
shell 'bash "$S/fullsend-block-merge.sh" 7:block-lock-error'
next_check - "the pull request cannot be read: the line has none" \
  '[ $RC -eq 0 ] && [ "$OUT" = "BLOCK: issue=#7 pr=#none reason=block-lock-error $TAIL" ]'
CWD="$T" shell 'bash "$S/fullsend-block-merge.sh" 7:block-ci'
next_check - "outside any project the line is still printed" '[ $RC -eq 0 ] && [ "$OUT" = "BLOCK: issue=#7 pr=#none reason=block-ci $TAIL" ]'
