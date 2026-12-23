#!/usr/bin/env bash
# _dev-lib.sh — shared by the dev/scripts/ tools; source it, do not run it.
#
# dev_main_checkout: absolute path of the main checkout of the repository the
# caller stands in, also from a linked worktree (git lists it first).
# dev_state_dir: that checkout's .claude/scratch/dev — the only place the lease,
# the lead pin, the overrides and the audit records live. App-made worktrees
# carry a stale copy of .claude/scratch/, so never read state relative to cwd.
# dev_log EVENT [DETAIL]: one JSON line in log.jsonl for a deliberate act.

dev_main_checkout() {
  local line
  line="$(git worktree list --porcelain 2>/dev/null)" || return 1
  line="${line%%$'\n'*}"
  [ -n "${line#worktree }" ] || return 1
  printf '%s\n' "${line#worktree }"
}

dev_state_dir() {
  local main
  main="$(dev_main_checkout)" || return 1
  printf '%s\n' "$main/.claude/scratch/dev"
}

dev_now() { date -u +%Y-%m-%dT%H:%M:%SZ; }

dev_log() {
  local dir
  dir="$(dev_state_dir)" || return 0
  mkdir -p "$dir"
  jq -cn --arg ts "$(dev_now)" --arg s "${CLAUDE_CODE_SESSION_ID:-unknown}" \
    --arg e "$1" --arg d "${2:-}" \
    '{ts:$ts, session_id:$s, event:$e, detail:$d}' >> "$dir/log.jsonl"
}
