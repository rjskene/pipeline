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
    """True when PIPELINE_HEADLESS is "true": env first, then pipeline.config.

    ENV FIRST: the launchers inject the knob into the child environment, and
    pipeline.config.example declares it COMMENTED, so a config-only read would
    return "" on every real headless run. The config fallback covers an
    operator who uncomments it.
    """
    raw = os.environ.get("PIPELINE_HEADLESS", "").strip()
    return (raw or read("PIPELINE_HEADLESS").strip()).lower() == "true"
