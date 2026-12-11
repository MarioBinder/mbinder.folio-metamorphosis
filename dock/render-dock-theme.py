from pathlib import Path
import os
import re
import sys
import tempfile
import tomllib

state_root = Path(os.environ.get("XDG_STATE_HOME") or Path.home() / ".local/state")
theme_file = state_root / "omarchy/current/theme/colors.toml"
with theme_file.open("rb") as theme:
    palette = tomllib.load(theme)


config_root = Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config")
settings_file = config_root / "morph/omarchy-dock.toml"
try:
    with settings_file.open("rb") as settings:
        opacity = tomllib.load(settings).get("opacity", {})
except FileNotFoundError:
    opacity = {}
except (OSError, ValueError) as error:
    print(f"Cannot read {settings_file}: {error}", file=sys.stderr)
    opacity = {}


def opacity_percent(name, default):
    value = opacity.get(name, default) if isinstance(opacity, dict) else default
    if type(value) is int and 0 <= value <= 100:
        return value
    print(f"Invalid opacity {name!r} in {settings_file}. Using {default}%.", file=sys.stderr)
    return default


def color(name):
    value = palette[name]
    if not isinstance(value, str) or re.fullmatch(r"#[\da-fA-F]{6}", value) is None:
        raise ValueError(f"Invalid Omarchy theme color: {name}")
    return value

css = f"""
:root {{
  --hud-line: {color("accent")};
  --hud-accent: {color("accent")} !important;
  --hud-text: {color("foreground")};
  --hud-muted: {color("light_foreground")};
  --hud-core: color-mix(in srgb, {color("lighter_background")} {opacity_percent("core", 78)}%, transparent);
  --hud-backdrop: color-mix(in srgb, {color("background")} {opacity_percent("backdrop", 74)}%, transparent);
  --hud-grid-bg: {color("background")};
  --hud-grid-line: color-mix(in srgb, var(--hud-line) 6%, transparent);
  --hud-danger: {color("red")};
  --hud-ok: {color("bright_green")};
  --hud-accent-28: {color("selection")};
  --hud-glow: drop-shadow(0 0 5px color-mix(in srgb, var(--hud-line) 40%, transparent));
  --font-label: var(--font-readout);
}}
#idle {{
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: 7px;
  color: {color("bright_foreground")};
  box-shadow: 0 0 10px var(--hud-line-35);
}}
#idle::after {{
  border-color: var(--hud-line-45);
}}
#host linearGradient[id^="hud-scan-"] stop {{
  stop-color: var(--hud-line);
}}
.hud-seg.is-hot .hud-label {{
  fill: {color("bright_foreground")};
}}
"""

target = Path(sys.argv[1])
with tempfile.NamedTemporaryFile(mode="w", encoding="utf-8", dir=target.parent, delete=False) as staged:
    staged.write(css.lstrip())
Path(staged.name).replace(target)
