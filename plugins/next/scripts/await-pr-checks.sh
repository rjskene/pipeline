#!/usr/bin/env bash
# await-pr-checks.sh — bounded poll until the PR head has >=1 registered check
# (#1709). Run it BEFORE a CI watch: a `gh pr checks` watch started before the
# pushed head's run registers exits at once with `no checks reported`, and the
# wait is lost. Poll-only by design: it reads `gh pr checks --json name` and
# counts locally with jq — never the rollup and never a watch — so it cannot arm
# hooks/enforce-ci-wait.py; callers keep emitting their own watch.
set -uo pipefail

usage() {
  cat <<'USAGE'
Usage: await-pr-checks.sh <PR> [--max-secs N]

Polls `gh pr checks <PR> --json name` until at least one check is registered on
the PR head, or the cap elapses. Prints one line on stdout:
  CHECKS=registered count=<n> reads=<k>   exit 0
  CHECKS=none count=0 reads=<k>           exit 3 (cap reached; callers continue)
Exit 2 on usage error. An empty list, `no checks reported`, a gh error or
non-JSON output all count as zero checks.
Cap: --max-secs > PIPELINE_CI_REGISTER_WAIT_SECS > 90.
Env: PIPELINE_REPO, PIPELINE_CI_REGISTER_WAIT_SECS (90),
     PIPELINE_CI_REGISTER_POLL_SECS (5, sleep between reads).
USAGE
}

PR=""; CAP=""
while [ "$#" -gt 0 ]; do
  case "$1" in
    -h|--help) usage; exit 0 ;;
    --max-secs) CAP="${2:-}"; shift 2 2>/dev/null || shift ;;
    *) [ -z "$PR" ] || { usage >&2; exit 2; }; PR="$1"; shift ;;
  esac
done
case "$PR" in ''|*[!0-9]*) usage >&2; exit 2 ;; esac
CAP="${CAP:-${PIPELINE_CI_REGISTER_WAIT_SECS:-90}}"
case "$CAP" in ''|*[!0-9]*) usage >&2; exit 2 ;; esac
POLL="${PIPELINE_CI_REGISTER_POLL_SECS:-5}"

SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/_resolve-config.sh
[ -f "$SELF_DIR/_resolve-config.sh" ] && source "$SELF_DIR/_resolve-config.sh"

reads=0; n=0
while :; do
  n=$(gh pr checks "$PR" --repo "${PIPELINE_REPO:-}" --json name 2>/dev/null | jq 'length' 2>/dev/null)
  reads=$((reads + 1))
  case "$n" in ''|*[!0-9]*) n=0 ;; esac
  if [ "$n" -gt 0 ]; then
    echo "CHECKS=registered count=$n reads=$reads"; exit 0
  fi
  [ "$SECONDS" -lt "$CAP" ] || break
  sleep "$POLL"
done
echo "CHECKS=none count=0 reads=$reads"
exit 3
