# The rest of a `gh` stub that keeps state, so that a label change or a closed pull request
# shows in the next read. cases-intake.sh writes the first lines, which set DIR:
#   DIR/issues/<N>.json   {assoc, state, title, body, labels: [name], comments: [...]}
#   DIR/prs.json          the open pull requests, as `gh pr list --json` gives them
#   DIR/gh-fail           calls to fail: <bash pattern>|<message>, one per line. The file is
#                         emptied after a call whose message ends in ", once"
# Calls go to DIR/gh.log as the shared stub logs them.
args="$*"; printf '%s\n' "${args//$'\n'/ }" >> "$DIR/gh.log"
while IFS='|' read -r pattern message; do
  # shellcheck disable=SC2053
  [ -z "$pattern" ] || [[ "$args" != $pattern ]] || {
    [[ "$message" != *", once" ]] || : > "$DIR/gh-fail"
    echo "$message" >&2; exit 1
  }
done < "$DIR/gh-fail"

filter="." fields="" label="" add=() remove=() prev=""
for a in "$@"; do
  case "$prev" in
    --jq) filter="$a" ;; --json) fields="$a" ;; --label) label="$a" ;;
    --add-label) add+=("$a") ;; --remove-label) remove+=("$a") ;;
  esac
  prev="$a"
done
# answer: stdin as gh prints it, with the fields of --json and with --jq.
answer() {
  jq --arg fields "$fields" 'def cut: if type == "array" then map(cut) elif type == "object" and $fields != "" then with_entries(select(.key | IN($fields | split(",")[]))) else . end; cut' | jq -r "$filter"
}
issue="$DIR/issues/${3:-}.json"; [ "$1" != api ] || issue="$DIR/issues/${2##*/}.json"
[ "$1" = pr ] || [ "$2" = list ] || [ -f "$issue" ] || { echo "gh: Not Found (HTTP 404)" >&2; exit 1; }
as_view='{state, title, body, labels: [.labels[] | {name: .}], comments}'
case "$1 $2" in
  "api repos/o/r/issues/"*) jq '{author_association: .assoc, user: {login: "opener"}} + (if .pr then {pull_request: {}} else {} end)' "$issue" | answer ;;
  "issue view") jq "$as_view" "$issue" | answer ;;
  "issue list")
    for f in "$DIR"/issues/*.json; do
      jq --arg l "$label" --arg n "$(basename "$f" .json)" \
        'select(.state == "OPEN" and any(.labels[]; . == $l)) | {number: ($n | tonumber)}' "$f"
    done | jq -s . | answer ;;
  "issue edit")
    jq --argjson add "$(jq -cn '$ARGS.positional' --args "${add[@]}")" --argjson rm "$(jq -cn '$ARGS.positional' --args "${remove[@]}")" \
      '.labels = (.labels + $add - $rm | unique)' "$issue" > "$issue.new" && mv "$issue.new" "$issue" ;;
  "issue comment") ;;
  "pr list") answer < "$DIR/prs.json" ;;
  "pr close") jq --argjson p "$3" 'map(select(.number != $p))' "$DIR/prs.json" > "$DIR/prs.new" && mv "$DIR/prs.new" "$DIR/prs.json" ;;
  *) echo "gh stub: no answer for: $args" >&2; exit 1 ;;
esac
