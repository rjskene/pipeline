#!/bin/bash
# test-lite-plugin-refs — every script/doc a pipeline-lite skill or doc references
# resolves INSIDE plugins/lite/ (#1628). In the plugin cache ${CLAUDE_PLUGIN_ROOT}
# is plugins/lite itself, so nothing may point outside it: no `../` escapes, and
# every ${CLAUDE_PLUGIN_ROOT}/<path> token must exist under the plugin root.
#
# Assembled files (listed in <root>/.assembled) are held to the executable-
# reference rules (${CLAUDE_PLUGIN_ROOT}/ tokens, `../`) over their full text.
# The backticked-path rule (hand-authored files) is scoped per transform:
# - `copy` entries are verbatim canonical docs that DESCRIBE the full pipeline
#   (e.g. `scripts/doctor.sh`), so they are exempt from it;
# - `include` entries are checked on their lite-authored skeleton lines only
#   (the lite-src template minus `<!-- lite:include ... -->` directives); the
#   included full-pipeline sections stay exempt.
# The include map (<dest>=<template>) comes from ASSEMBLY in
# scripts/build-lite-plugin.sh; an empty or partial parse fails the test, so a
# parse break cannot silently re-exempt a whole include file.
set -euo pipefail
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PASS=0; FAIL=0
assert() { if eval "$2"; then echo "  PASS: $1"; PASS=$((PASS+1)); else echo "  FAIL: $1"; FAIL=$((FAIL+1)); fi; }

# check_refs <plugin-root> [<dest>=<template> ...] — prints `DANGLING: <file>: <ref>`
# per unresolved reference, `include-checked=<dest>` per include entry checked,
# and `scanned=<n>`; returns 1 on any dangling reference.
check_refs() {
  python3 - "$@" <<'PY'
import os, re, sys
root = os.path.realpath(sys.argv[1])
ledger = set()
lp = os.path.join(root, ".assembled")
if os.path.isfile(lp):
    ledger = {l.strip() for l in open(lp) if l.strip()}
include = dict(a.split("=", 1) for a in sys.argv[2:])
DIRECTIVE = re.compile(r"^<!-- lite:include .* -->$")
files = []
for top in ("skills", "shared"):
    for dp, _, fns in os.walk(os.path.join(root, top)):
        files += [os.path.join(dp, f) for f in fns if f.endswith(".md")]
TOKEN = re.compile(r"\$\{CLAUDE_PLUGIN_ROOT\}/([A-Za-z0-9_./-]+)")
TICK = re.compile(r"`((?:scripts|shared|references)/[A-Za-z0-9_./-]*)")
def inside(path):
    real = os.path.realpath(path)
    return (real == root or real.startswith(root + os.sep)) and os.path.exists(real)
bad = 0
for f in sorted(files):
    rel = os.path.relpath(f, root)
    text = open(f, encoding="utf-8", errors="replace").read()
    refs = []
    if "../" in text:
        refs += [("../", False)]
    refs += [("${CLAUDE_PLUGIN_ROOT}/" + m, inside(os.path.join(root, m)) and ".." not in m.split("/"))
             for m in TOKEN.findall(text)]
    tick_text = None
    if rel not in ledger:
        tick_text = text
    elif rel in include:
        tmpl = include[rel]
        if os.path.isfile(tmpl):
            lines = open(tmpl, encoding="utf-8", errors="replace").read().splitlines()
            tick_text = "\n".join(l for l in lines if not DIRECTIVE.match(l))
        else:
            refs.append((f"{tmpl} (include template missing)", False))
    if tick_text is not None:
        for m in TICK.findall(tick_text):
            m2 = m.rstrip(".")
            ok = inside(os.path.join(root, m2)) or inside(os.path.join(os.path.dirname(f), m2))
            refs.append((m2, ok and ".." not in m2.split("/")))
    for ref, ok in refs:
        if not ok:
            print(f"DANGLING: {rel}: {ref}")
            bad = 1
    if rel in ledger and rel in include and tick_text is not None:
        print(f"include-checked={rel}")
print(f"scanned={len(files)}")
sys.exit(bad)
PY
}

# mk runs in a command-substitution subshell, so sandboxes live under one
# TMPROOT the parent cleans up (a subshell cannot append to a parent array).
TMPROOT=$(mktemp -d)
trap 'rm -rf "$TMPROOT"' EXIT
mk() { local d; d=$(mktemp -d "$TMPROOT/sb.XXXXXX"); mkdir -p "$d/skills/setup/references" "$d/shared" "$d/scripts"; echo "$d"; }

# Dangling ${CLAUDE_PLUGIN_ROOT}/ token in a skill.
SB=$(mk); echo 'Run `bash ${CLAUDE_PLUGIN_ROOT}/scripts/missing.sh`.' > "$SB/skills/setup/SKILL.md"
assert "dangling \${CLAUDE_PLUGIN_ROOT}/ ref in a skill is detected" "! check_refs '$SB' >/dev/null"

# Dangling backticked scripts/ path in a hand-authored shared doc.
SB=$(mk); echo 'See `scripts/nope.sh`.' > "$SB/shared/guide.md"
assert "dangling backticked scripts/ path in shared/ is detected" "! check_refs '$SB' >/dev/null"

# Dangling backticked skill-local references/ path.
SB=$(mk); echo 'Read `references/gone.md`.' > "$SB/skills/setup/SKILL.md"
assert "dangling backticked references/ path is detected" "! check_refs '$SB' >/dev/null"

# ../ escape out of the plugin root.
SB=$(mk); echo 'See [x](../../docs/x.md).' > "$SB/skills/setup/SKILL.md"
assert "../ escape is detected" "! check_refs '$SB' >/dev/null"

# ${CLAUDE_PLUGIN_ROOT}/ token pointing outside the root via ..
SB=$(mk); echo 'bash ${CLAUDE_PLUGIN_ROOT}/../pipeline/scripts/doctor.sh' > "$SB/skills/setup/SKILL.md"
assert "\${CLAUDE_PLUGIN_ROOT}/../ escape is detected" "! check_refs '$SB' >/dev/null"

# Assembled (ledger) doc: a dangling ${CLAUDE_PLUGIN_ROOT}/ token still fails.
SB=$(mk); echo 'bash ${CLAUDE_PLUGIN_ROOT}/scripts/missing.sh' > "$SB/shared/contract.md"
echo 'shared/contract.md' > "$SB/.assembled"
assert "dangling \${CLAUDE_PLUGIN_ROOT}/ ref in an assembled doc is detected" "! check_refs '$SB' >/dev/null"

# The detector prints the offending reference.
SB=$(mk); echo 'Run `bash ${CLAUDE_PLUGIN_ROOT}/scripts/missing.sh`.' > "$SB/skills/setup/SKILL.md"
assert "detector prints DANGLING: <file>: <ref>" \
  "{ check_refs '$SB' 2>&1 || true; } | grep -qF 'DANGLING: skills/setup/SKILL.md: \${CLAUDE_PLUGIN_ROOT}/scripts/missing.sh'"

# Resolving fixture: plugin-root, shared/ and skill-local references/ all exist.
SB=$(mk)
echo 'echo ok' > "$SB/scripts/ok.sh"
echo '# a' > "$SB/shared/a.md"
echo '# r' > "$SB/skills/setup/references/r.md"
cat > "$SB/skills/setup/SKILL.md" <<'MD'
Run `bash ${CLAUDE_PLUGIN_ROOT}/scripts/ok.sh`, read `shared/a.md`,
then `references/r.md` and `${CLAUDE_PLUGIN_ROOT}/shared/a.md`.
MD
assert "resolving fixture passes" "check_refs '$SB' >/dev/null"

# Assembled doc describing full-pipeline scripts in prose passes.
SB=$(mk); echo 'Read by `scripts/doctor.sh` in the full pipeline.' > "$SB/shared/contract.md"
echo 'shared/contract.md' > "$SB/.assembled"
assert "assembled doc's descriptive backticked path is not a dangling ref" "check_refs '$SB' >/dev/null"

# Include entry: lite-authored skeleton lines are path-checked; included
# sections (rendered from the full pipeline) stay exempt.
SB=$(mk)
printf '%s\n' 'See `scripts/nope.sh`.' '<!-- lite:include x.md ## X -->' > "$SB/tmpl.md"
printf '%s\n' 'See `scripts/nope.sh`.' 'Included: `scripts/foo.sh`.' > "$SB/skills/setup/SKILL.md"
echo 'skills/setup/SKILL.md' > "$SB/.assembled"
INC_OUT=$(check_refs "$SB" "skills/setup/SKILL.md=$SB/tmpl.md" 2>&1; echo "rc=$?") || true
assert "include entry's lite-authored dangling path fails the scan" "! printf '%s' \"\$INC_OUT\" | grep -qx 'rc=0'"
assert "include entry's lite-authored dangling path is reported" \
  "printf '%s' \"\$INC_OUT\" | grep -qxF 'DANGLING: skills/setup/SKILL.md: scripts/nope.sh'"
assert "include entry's included-section path stays exempt" "! printf '%s' \"\$INC_OUT\" | grep -qF 'scripts/foo.sh'"
assert "include entry reports include-checked=<rel>" \
  "printf '%s' \"\$INC_OUT\" | grep -qx 'include-checked=skills/setup/SKILL.md'"

# Regression fixture (green on HEAD too): an include entry whose skeleton holds
# only directive lines and resolving refs passes.
SB=$(mk); echo '# a' > "$SB/shared/a.md"
printf '%s\n' 'Read `shared/a.md`.' '<!-- lite:include x.md ## X -->' > "$SB/tmpl.md"
printf '%s\n' 'Read `shared/a.md`.' 'Included: `scripts/foo.sh`.' > "$SB/skills/setup/SKILL.md"
echo 'skills/setup/SKILL.md' > "$SB/.assembled"
assert "include entry with directive-only + resolving skeleton passes" \
  "check_refs '$SB' 'skills/setup/SKILL.md=$SB/tmpl.md' >/dev/null"

# Include map for the live scan: <dest>=<template> from ASSEMBLY in the build.
INCLUDES=$(sed -nE 's/^  "([^|]+)\|([^|]+)\|include"$/\2=\1/p' "$REPO_ROOT/scripts/build-lite-plugin.sh")
assert "ASSEMBLY include map is non-empty" "[ -n \"\$INCLUDES\" ]"
assert "ASSEMBLY include entries all parsed" \
  "[ \"\$(printf '%s\n' \$INCLUDES | grep -c .)\" = \"\$(grep -c '|include\"\$' \"\$REPO_ROOT/scripts/build-lite-plugin.sh\")\" ]"
for p in $INCLUDES; do
  assert "include template ${p#*=} exists" "[ -f \"\$REPO_ROOT/${p#*=}\" ]"
done

# Live plugins/lite (0 skills today is a valid pass).
INC_ARGS=()
for p in $INCLUDES; do INC_ARGS+=("${p%%=*}=$REPO_ROOT/${p#*=}"); done
OUT=$(check_refs "$REPO_ROOT/plugins/lite" "${INC_ARGS[@]}" 2>&1; echo "rc=$?") || true
printf '%s\n' "$OUT" | grep -E '^(DANGLING|include-checked=|scanned=)' || true
assert "live plugins/lite references all resolve" "printf '%s' \"\$OUT\" | grep -qx 'rc=0'"
assert "live scan reports scanned=<n>" "printf '%s' \"\$OUT\" | grep -qE '^scanned=[0-9]+$'"
assert "live scan path-checks the create-issues include skeleton" "printf '%s' \"\$OUT\" | grep -qx 'include-checked=skills/create-issues/SKILL.md'"
assert "live scan path-checks the status include skeleton" "printf '%s' \"\$OUT\" | grep -qx 'include-checked=skills/status/SKILL.md'"

echo "RESULT: $PASS passed, $FAIL failed"
[ "$FAIL" = "0" ]
