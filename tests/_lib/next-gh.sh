# tests/_lib/next-gh.sh — a `gh` stub answered from rules. Source it.
#
#   next_gh_stub <dir>                          writes <dir>/bin/gh; the caller puts
#                                               <dir>/bin first on PATH. Calls are
#                                               logged to <dir>/gh.log, one per line.
#   next_gh_rule <dir> <pattern> <rc> [body]    answer calls whose arguments, joined by
#                                               spaces, match the bash pattern <pattern>
#   next_gh_reset <dir>                         forget the rules and the log
#
# The newest matching rule wins. As the real gh does, `--jq`/`-q` is applied to the
# body when the call succeeds. A failing call prints its body on stderr. A call no
# rule matches fails with `gh stub: no rule`, so a test never reaches the network.
next_gh_reset() { rm -rf "$1/gh-rules" "$1/gh.log"; mkdir -p "$1/gh-rules"; : > "$1/gh.log"; }
next_gh_rule() {
  local n
  n="$(printf '%05d' "$(( $(find "$1/gh-rules" -name '*.pat' | wc -l) + 1 ))")"
  printf '%s' "$2" > "$1/gh-rules/$n.pat"
  printf '%s' "$3" > "$1/gh-rules/$n.rc"
  printf '%s' "${4:-}" > "$1/gh-rules/$n.body"
}
next_gh_stub() {
  mkdir -p "$1/bin"
  next_gh_reset "$1"
  { echo '#!/bin/bash'; printf 'DIR=%q\n' "$1"; cat <<'STUB'
args="$*"; printf '%s\n' "${args//$'\n'/ }" >> "$DIR/gh.log"
filter=""; prev=""
for a in "$@"; do
  case "$prev" in --jq|-q) filter="$a" ;; esac
  case "$a" in --jq=*) filter="${a#--jq=}" ;; esac
  prev="$a"
done
while IFS= read -r pat; do
  # shellcheck disable=SC2053
  [[ "$args" == $(cat "$pat") ]] || continue
  rc="$(cat "${pat%.pat}.rc")"; body="${pat%.pat}.body"
  if [ "$rc" != 0 ]; then cat "$body" >&2; exit "$rc"; fi
  if [ -n "$filter" ]; then jq -r "$filter" "$body"; else cat "$body"; fi
  exit
done < <(ls -r "$DIR"/gh-rules/*.pat 2>/dev/null)
echo "gh stub: no rule for: $args" >&2
exit 1
STUB
  } > "$1/bin/gh"
  chmod +x "$1/bin/gh"
}
