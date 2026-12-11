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
language_file = Path(os.environ.get("OMARCHY_LANGUAGE_FILE") or config_root / "omarchy/language")
try:
    with language_file.open(encoding="utf-8") as settings:
        language = settings.readline().strip().split("-", 1)[0].lower()
except (OSError, ValueError):
    language = "en"
if language not in {"en", "de", "fr"}:
    language = "en"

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
  --dock-ui-language: {language};
  --hud-line: {color("accent")};
  --hud-accent: {color("accent")} !important;
  --hud-text: {color("foreground")};
  --hud-muted: {color("light_foreground")};
  --dock-base-core-opacity: {opacity_percent("core", 78)}%;
  --dock-base-backdrop-opacity: {opacity_percent("backdrop", 74)}%;
  --hud-core: color-mix(in srgb, {color("lighter_background")} var(--dock-core-opacity, var(--dock-base-core-opacity)), transparent);
  --hud-backdrop: color-mix(in srgb, {color("background")} var(--dock-backdrop-opacity, var(--dock-base-backdrop-opacity)), transparent);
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
  pointer-events: none;
}}
#idle .dock-opacity {{
  position: absolute;
  z-index: 1;
  top: calc(50% + clamp(24px, 8vh, 58px));
  left: 50%;
  transform: translateX(-50%);
  width: min(126px, 72%);
  display: grid;
  grid-template-columns: 1fr auto;
  gap: 1px 5px;
  padding-top: 6px;
  border-top: 1px solid var(--hud-line-35);
  color: {color("bright_foreground")};
  font: 500 11px var(--font-readout);
  letter-spacing: 0;
  text-align: left;
}}
#idle .dock-opacity input {{
  grid-column: 1 / -1;
  width: 100%;
  height: 20px;
  margin: 0;
  cursor: pointer;
  accent-color: var(--hud-line);
}}
#idle .dock-opacity input:focus-visible {{
  outline: 1px solid var(--hud-line);
  outline-offset: 2px;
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
