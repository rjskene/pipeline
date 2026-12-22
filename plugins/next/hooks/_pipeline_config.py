"""Minimal pipeline.config parser for plugin-registered hooks.

Parses ``$CLAUDE_PROJECT_DIR/pipeline.config`` at hook fire time so the
manifest-registered hooks don't need install-time envsubst substitution.

Supports the four key shapes present in pipeline.config today:
  KEY="value", KEY='value', KEY=value, plus comments / blank lines.
A quoted value may be followed by an inline comment (KEY="value"  # note).
Does NOT expand ``$(cmd)`` or ``${OTHER}`` interpolation — keys with
those values are returned literally.
"""
import os
import re
from pathlib import Path

_LINE_RE = re.compile(r'^\s*([A-Z_][A-Z0-9_]*)\s*=\s*(.*?)\s*$')


def _project_dir(project_dir=None) -> Path:
    if project_dir is not None:
        return Path(project_dir)
    return Path(os.environ.get("CLAUDE_PROJECT_DIR", os.getcwd()))


def read(key: str, default: str = "", project_dir=None) -> str:
    cfg = _project_dir(project_dir) / "pipeline.config"
    try:
        text = cfg.read_text()
    except OSError:
        return default
    for line in text.splitlines():
        stripped = line.lstrip()
        if not stripped or stripped.startswith("#"):
            continue
        m = _LINE_RE.match(line)
        if not m or m.group(1) != key:
            continue
        raw = m.group(2)
        quoted = re.match(r"""(["'])(.*?)\1\s*(?:#.*)?$""", raw)
        if quoted:
            return quoted.group(2)
        return raw
    return default


def headless() -> bool:
    """True unless PIPELINE_HEADLESS opts out: env first, then pipeline.config.

    On by default in a project that has a pipeline.config; an explicit "false"
    opts out. Without a pipeline.config only the environment can turn it on: an
    installed plugin's hooks run in every project, and one that never set up the
    pipeline has no knob to opt out with.

    ENV FIRST: the launchers inject the knob into the child environment, so it
    must win over whatever the config says.
    """
    raw = os.environ.get("PIPELINE_HEADLESS", "").strip()
    if not raw and (_project_dir() / "pipeline.config").is_file():
        raw = read("PIPELINE_HEADLESS").strip() or "true"
    return raw.lower() == "true"
