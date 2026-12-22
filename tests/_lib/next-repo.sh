# tests/_lib/next-repo.sh — a scratch project outside this repository. Source it.
#
#   next_repo <dir>   creates <dir>/origin.git (bare) and <dir>/project, a clone with
#                     one commit on `main` and `staging`, both pushed, `staging`
#                     checked out. No pipeline.config; the caller writes one.
#
# Commits use a local identity and ignore the user's git config. The caller
# removes <dir>.
next_repo() {
  local dir="$1" p="$1/project"
  export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null
  mkdir -p "$dir"
  git init -q --bare -b main "$dir/origin.git" \
    && git clone -q "$dir/origin.git" "$p" 2>/dev/null \
    && git -C "$p" config user.name next-test \
    && git -C "$p" config user.email next-test@example.invalid \
    && git -C "$p" checkout -q -B main \
    && echo scratch > "$p/README.txt" && git -C "$p" add README.txt \
    && git -C "$p" commit -qm "chore: start" \
    && git -C "$p" push -q -u origin main \
    && git -C "$p" checkout -q -b staging && git -C "$p" push -q -u origin staging
}
