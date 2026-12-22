#!/bin/bash
# Guard: every plugin manifest version in this repo is identical, and every
# version location is wired into release-please extra-files so one release
# bumps them all (pipeline, pipeline-lite and pipeline-next share one version).
set -euo pipefail
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PASS=0; FAIL=0
assert() { if eval "$2"; then echo "  PASS: $1"; PASS=$((PASS+1)); else echo "  FAIL: $1"; FAIL=$((FAIL+1)); fi; }

PY_CHECK() {
  REPO_ROOT="$REPO_ROOT" python3 - "$1" <<'PY' 2>/dev/null
import json, os, re, sys
root = os.environ["REPO_ROOT"]
def load(p):
    with open(os.path.join(root, p)) as f:
        return json.load(f)
mode = sys.argv[1]
mk = load(".claude-plugin/marketplace.json")
def versions():
    v = {
        ".claude-plugin/plugin.json $.version": load(".claude-plugin/plugin.json").get("version"),
        "plugins/lite/.claude-plugin/plugin.json $.version": load("plugins/lite/.claude-plugin/plugin.json").get("version"),
        "plugins/next/.claude-plugin/plugin.json $.version": load("plugins/next/.claude-plugin/plugin.json").get("version"),
        "marketplace $.metadata.version": mk.get("metadata", {}).get("version"),
        ".release-please-manifest.json [.]": load(".release-please-manifest.json").get("."),
    }
    for i, p in enumerate(mk.get("plugins", [])):
        v["marketplace $.plugins[%d].version" % i] = p.get("version")
    return v
def extra():
    cfg = load("release-please-config.json")
    return cfg["packages"]["."].get("extra-files", [])
if mode == "present":
    sys.exit(0 if all(isinstance(x, str) and x for x in versions().values()) else 1)
if mode == "equal":
    sys.exit(0 if len(set(versions().values())) == 1 else 1)
if mode == "semver":
    v = load(".claude-plugin/plugin.json").get("version") or ""
    sys.exit(0 if re.match(r"^\d+\.\d+\.\d+(-[A-Za-z0-9.-]+)?$", v) else 1)
if mode == "lite-index":
    ps = mk.get("plugins", [])
    sys.exit(0 if len(ps) > 1 and ps[1].get("name") == "pipeline-lite" else 1)
if mode == "next-index":
    ps = mk.get("plugins", [])
    sys.exit(0 if len(ps) > 2 and ps[2].get("name") == "pipeline-next" else 1)
if mode == "marketplace-coverage":
    ef = extra()
    for i in range(len(mk.get("plugins", []))):
        want = "$.plugins[%d].version" % i
        if not any(e.get("path") == ".claude-plugin/marketplace.json" and e.get("jsonpath") == want for e in ef):
            sys.exit(1)
    sys.exit(0)
if mode == "lite-coverage":
    sys.exit(0 if any(e.get("path") == "plugins/lite/.claude-plugin/plugin.json" and e.get("jsonpath") == "$.version" for e in extra()) else 1)
if mode == "next-coverage":
    sys.exit(0 if any(e.get("path") == "plugins/next/.claude-plugin/plugin.json" and e.get("jsonpath") == "$.version" for e in extra()) else 1)
sys.exit(2)
PY
}

assert "every version location is present and non-empty" "PY_CHECK present"
assert "all version locations are identical" "PY_CHECK equal"
assert "root plugin.json version has semver shape" "PY_CHECK semver"
assert "marketplace plugins[1] is pipeline-lite (pins the jsonpath index)" "PY_CHECK lite-index"
assert "marketplace plugins[2] is pipeline-next (pins the jsonpath index)" "PY_CHECK next-index"
assert "release-please extra-files covers every marketplace plugins[i].version" "PY_CHECK marketplace-coverage"
assert "release-please extra-files covers plugins/lite/.claude-plugin/plugin.json \$.version" "PY_CHECK lite-coverage"
assert "release-please extra-files covers plugins/next/.claude-plugin/plugin.json \$.version" "PY_CHECK next-coverage"

echo "RESULT: $PASS passed, $FAIL failed"
[ "$FAIL" = "0" ]
