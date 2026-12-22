#!/bin/bash
# A `gh` with a memory, for cases-post.sh: a posted comment is in the next read. It lies
# at <dir>/bin/gh and serves <dir>/pr.json and <dir>/issue.json. A call that matches the
# bash pattern in <dir>/gh-fail fails. Anything else goes to the rules of next-gh.sh.
D="$(cd "$(dirname "$0")/.." && pwd)"
args="$*"
# shellcheck disable=SC2053
if [ -s "$D/gh-fail" ] && [[ "$args" == $(cat "$D/gh-fail") ]]; then
  printf '%s\n' "$args" >> "$D/gh.log"; echo "HTTP 502" >&2; exit 1
fi
filter="." fields="" file="" prev=""
for a in "$@"; do
  case "$prev" in --jq) filter="$a" ;; --json) fields="$a" ;; --body-file) file="$a" ;; esac
  prev="$a"
done
case "$args" in
  "pr comment 70 --repo acme/app --body-file "*)
    printf '%s\n' "$args" >> "$D/gh.log"
    [ "$(wc -m < "$file")" -le 65536 ] || { echo "Body is too long (maximum is 65536 characters)" >&2; exit 1; }
    jq --rawfile body "$file" '.comments += [{authorAssociation: "OWNER", body: $body}]' "$D/pr.json" > "$D/pr.new" \
      && mv "$D/pr.new" "$D/pr.json"
    echo "https://example.invalid/comment" ;;
  "pr view 70 "*|"issue view 7 "*)
    printf '%s\n' "$args" >> "$D/gh.log"
    source="$D/pr.json"; [ "$1" = pr ] || source="$D/issue.json"
    # As the real gh: only the fields that --json names.
    jq --arg f "$fields" 'with_entries(select(.key | IN($f | split(",")[])))' "$source" | jq -r "$filter" ;;
  *) exec bash "$D/bin/gh-rules" "$@" ;;
esac
