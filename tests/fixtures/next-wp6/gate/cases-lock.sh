# cases-lock.sh — the wrapper with the plugin's own next-lock.sh.
# Sourced by tests/test-next-gate.sh.

DESC="the wrapper runs the shipped next-lock.sh"
if [ -f "$NEXT/scripts/next-lock.sh" ]; then
  gate_project shipped
  cp "$NEXT/scripts/next-lock.sh" "$S/next-lock.sh"
  manifest="$(jq -cn --arg base "$(git -C "$P" rev-parse staging)" --arg head "$(git -C "$W" rev-parse HEAD)" \
    --arg blob "$(git -C "$W" rev-parse HEAD:file-7.txt)" \
    '{v: 1, issue: 7, base_sha: $base, acceptance_sha: $head,
      files: [{path: "file-7.txt", blob: $blob, kind: "acceptance"}],
      cases: [{id: "A1", mode: "fail-first", path: "file-7.txt", test: "t"}]}')"
  body="$(printf '%s\n' '## Acceptance tests' '' '```json' "$manifest" '```')"
  next_gh_rule "$D" 'issue view 7 *--json body,comments*' 0 "$(jq -cn --arg b "$body" \
    '{body: "", comments: [{body: $b, createdAt: "2026-12-01T00:00:00Z", author: {login: "o"}, authorAssociation: "OWNER"}]}')"
  gate; SEEN="$OUT"
  echo weaker > "$W/file-7.txt"
  gate; SEEN+=" $OUT"
  next_gh_rule "$D" 'issue view 7 *--json body,comments*' 1 'gh: no network'
  gate; SEEN+=" $OUT"
  next_check - "$DESC" '[ "$SEEN" = "green block-lock-mismatch block-lock-error" ] || { echo "    got $SEEN / $ERR"; false; }'
  cp "$FIX/next-lock-stub.sh" "$S/next-lock.sh"
else
  echo "  WAIT: $DESC (needs next-lock.sh, WP4)"
fi
