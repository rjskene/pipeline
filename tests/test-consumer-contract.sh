#!/usr/bin/env bash
# test-consumer-contract.sh — single-source + byte-equal guards for the
# consumer-repo contract (#1627).
#
# The contract's machine-readable sources live under shared/consumer-contract/:
#   labels.psv       — canonical label rows, read by scripts/doctor.sh
#   issue-body.md    — standalone issue body (byte-equal to create-issues heredoc)
#   tracker-body.md  — tracker issue body (byte-equal to create-issues heredoc)
# and the human-readable contract is docs/consumer-contract.md.
# This guard pins that each artifact has exactly ONE source of truth, so a
# future change cannot silently fork it.
#
# Hermetic: reads checked-in files only; no `gh` / network.
set -uo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CONTRACT_DIR="$REPO_ROOT/shared/consumer-contract"
LABELS="$CONTRACT_DIR/labels.psv"
DOCTOR="$REPO_ROOT/scripts/doctor.sh"
CREATE_SKILL="$REPO_ROOT/skills/create-issues/SKILL.md"

PASS=0; FAIL=0
pass_msg() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail_msg() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

# ---------------------------------------------------------------------------
# L1: labels.psv exists; every data row has exactly 4 `|` fields; 17 rows.
# ---------------------------------------------------------------------------
echo "L1: shared/consumer-contract/labels.psv shape"
if [ -f "$LABELS" ]; then
  pass_msg "L1: labels.psv present"
  rows=0; bad=0
  while IFS= read -r row; do
    case "$row" in ''|'#'*) continue ;; esac
    rows=$((rows + 1))
    nf="$(printf '%s' "$row" | awk -F'|' '{print NF}')"
    [ "$nf" = "4" ] || { bad=$((bad + 1)); echo "    bad row ($nf fields): $row"; }
  done < "$LABELS"
  [ "$bad" = "0" ] && pass_msg "L1: every row has 4 fields" \
    || fail_msg "L1: $bad row(s) without exactly 4 fields"
  [ "$rows" = "17" ] && pass_msg "L1: 17 label rows" \
    || fail_msg "L1: expected 17 label rows, got $rows"
else
  fail_msg "L1: labels.psv not found at $LABELS"
fi

# ---------------------------------------------------------------------------
# L2: doctor.sh carries no inline label rows and loads labels.psv.
# ---------------------------------------------------------------------------
echo "L2: doctor.sh reads the label table from labels.psv"
inline="$(grep -cE '^[[:space:]]*"[A-Za-z-]+\|[a-z-]+\|[0-9A-Fa-f]{6}\|' "$DOCTOR" || true)"
[ "$inline" = "0" ] && pass_msg "L2: no inline label rows in doctor.sh" \
  || fail_msg "L2: doctor.sh still has inline rows ($inline)"
grep -Fq 'shared/consumer-contract/labels.psv' "$DOCTOR" \
  && pass_msg "L2: doctor.sh references shared/consumer-contract/labels.psv" \
  || fail_msg "L2: doctor.sh does not reference shared/consumer-contract/labels.psv"

# ---------------------------------------------------------------------------
# T1/T2: create-issues heredoc bodies are byte-equal to the shared templates.
# extract_heredoc <anchor-ERE>: print the lines between the FIRST
# `gh issue create` line matching <anchor-ERE> (which opens `<<'EOF'`) and the
# next bare `EOF` line. Anchoring on the specific `gh issue create` line keeps
# the many other fences in SKILL.md out of the extraction.
# ---------------------------------------------------------------------------
extract_heredoc() {
  awk -v anchor="$1" '
    !done && !inbody && $0 ~ /^gh issue create / && $0 ~ anchor && index($0, "<<'"'"'EOF'"'"'") { inbody = 1; next }
    inbody && /^EOF$/ { inbody = 0; done = 1; next }
    inbody { print }
  ' "$CREATE_SKILL"
}

check_template() {
  local tag="$1" anchor="$2" shared="$3"
  if [ ! -f "$shared" ]; then
    fail_msg "$tag: shared template missing: ${shared#"$REPO_ROOT"/}"
    return
  fi
  local body
  body="$(extract_heredoc "$anchor")"
  if [ -z "$body" ]; then
    fail_msg "$tag: no heredoc body extracted from create-issues SKILL.md"
    return
  fi
  if diff <(printf '%s\n' "$body") "$shared" >/dev/null; then
    pass_msg "$tag: SKILL.md heredoc byte-equal to ${shared#"$REPO_ROOT"/}"
  else
    fail_msg "$tag: SKILL.md heredoc drifted from ${shared#"$REPO_ROOT"/}"
    diff <(printf '%s\n' "$body") "$shared" | sed 's/^/    /'
  fi
}

echo "T1: issue body template single-source"
check_template "T1" '--title "<title>"' "$CONTRACT_DIR/issue-body.md"
echo "T2: tracker body template single-source"
check_template "T2" '--label tracker' "$CONTRACT_DIR/tracker-body.md"

# ---------------------------------------------------------------------------
# T3: SKILL.md names both shared template paths (the pointer lines).
# ---------------------------------------------------------------------------
echo "T3: create-issues SKILL.md points at the shared templates"
for f in shared/consumer-contract/issue-body.md shared/consumer-contract/tracker-body.md; do
  grep -Fq "$f" "$CREATE_SKILL" \
    && pass_msg "T3: SKILL.md names $f" \
    || fail_msg "T3: pointer absent — SKILL.md does not name $f"
done

# ---------------------------------------------------------------------------
# D1-D4: the human-readable contract doc exists, covers the machine sources,
# and is linked from the entry-point docs.
# ---------------------------------------------------------------------------
DOC="$REPO_ROOT/docs/consumer-contract.md"
echo "D1: docs/consumer-contract.md exists"
if [ -f "$DOC" ]; then
  pass_msg "D1: contract doc present"

  echo "D2: every default label name in labels.psv appears in the doc"
  if [ -f "$LABELS" ]; then
    missing=0
    while IFS='|' read -r _key name _color _desc; do
      case "$_key" in ''|'#'*) continue ;; esac
      grep -Fq "\`$name\`" "$DOC" || { missing=$((missing + 1)); echo "    missing label: $name"; }
    done < "$LABELS"
    [ "$missing" = "0" ] && pass_msg "D2: all labels.psv names documented" \
      || fail_msg "D2: $missing label name(s) absent from the doc"
  else
    fail_msg "D2: labels.psv not found"
  fi

  echo "D3: the doc names the contract terms"
  for term in staging main feature/ next .claude/worktrees/ 'Conventional Commits' \
      'pipeline:path=D' 'pipeline:path-hint=' needs-debug 'blocked by #' \
      PIPELINE_REPO PIPELINE_BASE_BRANCH PIPELINE_WORKTREE_PREFIX \
      shared/consumer-contract/issue-body.md shared/consumer-contract/tracker-body.md \
      shared/consumer-contract/labels.psv; do
    grep -Fq -- "$term" "$DOC" \
      && pass_msg "D3: doc names '$term'" \
      || fail_msg "D3: doc missing '$term'"
  done
else
  fail_msg "D1: doc missing — docs/consumer-contract.md not found"
fi

echo "D4: entry-point docs link the contract"
for f in CLAUDE.md docs/getting-started.md docs/process-maps.md skills/init/SKILL.md; do
  grep -Fq 'consumer-contract.md' "$REPO_ROOT/$f" \
    && pass_msg "D4: $f links consumer-contract.md" \
    || fail_msg "D4: $f does not link consumer-contract.md"
done

echo ""
echo "================================"
echo "  test-consumer-contract: PASS=$PASS FAIL=$FAIL"
echo "================================"
[ "$FAIL" -eq 0 ] || exit 1
