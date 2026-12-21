#!/usr/bin/env bash
# setup-back-sync-key.sh — run ONCE by the owner, never by a session.
#
# Creates the write deploy key the back-sync workflow pushes to staging with, and
# stores its private half as the Actions secret BACK_SYNC_DEPLOY_KEY. The staging
# ruleset exempts deploy keys from its pull-request rule (docs/dev-structure.md,
# "Trunk rules on GitHub"). The key never touches the working tree and the local
# copy is deleted on exit.
#
# Usage: dev/scripts/setup-back-sync-key.sh        (needs gh with admin on the repo)
# To rotate: delete the old "back-sync-release" deploy key on GitHub, run it again.

set -euo pipefail

if [ -n "${CLAUDECODE:-}" ]; then
  echo "setup-back-sync-key: run this yourself in a terminal, not from a Claude session" >&2
  exit 1
fi
REPO="$(gh repo view --json nameWithOwner --jq .nameWithOwner)"
TITLE=back-sync-release
if [ -n "$(gh repo deploy-key list --repo "$REPO" --json title --jq ".[] | select(.title == \"$TITLE\") | .title")" ]; then
  echo "setup-back-sync-key: $REPO already has a \"$TITLE\" deploy key; delete it first to rotate" >&2
  exit 1
fi
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
ssh-keygen -q -t ed25519 -N '' -C "$TITLE" -f "$TMP/key"
gh repo deploy-key add "$TMP/key.pub" --repo "$REPO" --title "$TITLE" --allow-write
gh secret set BACK_SYNC_DEPLOY_KEY --repo "$REPO" < "$TMP/key"
echo "Done: deploy key \"$TITLE\" and secret BACK_SYNC_DEPLOY_KEY are set on $REPO."
