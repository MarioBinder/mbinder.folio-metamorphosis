# Metamorphosis for Folio on Omarchy

[Deutsch](README.de.md)

Open the Metamorphosis conversion ring from Folio's right-click menu, or drag files onto its Drop Dock. This setup targets Omarchy on x86-64 with Folio 0.8.4, Hyprland 0.57 and Metamorphosis 1.3.0.

## Install

You need Git, Bash, `curl`, `jq`, Python 3.11 or later, a C compiler available as `cc`, and the WebKitGTK 4.1 development files available through `pkg-config --cflags webkit2gtk-4.1`. The Terminal action uses Omarchy's `xdg-terminal-exec`.

```bash
git clone https://github.com/MarioBinder/mbinder.folio-metamorphosis.git
cd mbinder.folio-metamorphosis
bash install.sh
```

The installer downloads the official AppImage, checks its pinned SHA-256 checksum and extracts it to `~/.local/opt/metamorphosis`. It reuses that version if it is already installed. It compiles the Drop Dock support library locally and adds a Folio plugin and a launcher entry under `${XDG_DATA_HOME:-$HOME/.local/share}`. The installation runs in your home directory without FUSE or root. [Metamorphosis 1.3.0](https://github.com/medbm5/morph/releases/tag/v1.3.0) · [Folio plugin documentation](https://github.com/omacom/folio/blob/v0.8.4/docs/plugins.md#actions)

The installer creates `integration.version` and `omarchy-dock.toml` in the Metamorphosis configuration directory if the files are missing. The version marker skips the upstream setup for other file managers.

For the borderless Drop Dock and automatic placement next to Folio on Hyprland 0.57, add this line to `~/.config/hypr/hyprland.lua` after the Omarchy defaults are loaded. If you already added a Drop Dock rule inline, replace that rule with this line.

```lua
dofile(os.getenv("HOME") .. "/.local/opt/metamorphosis/hyprland.lua")
```

Run `hyprctl reload` and open Folio. [Hyprland window rules](https://wiki.hypr.land/0.57.0/configuring/core/rules/window-rules/)

## Use

- In Folio, press `F5` to refresh the context menu, then select one or more files. Right-click and choose **Convert with Metamorphosis**. Pick an output format. Converted files appear beside the originals.
- Opening a Folio window shows the dock 16 logical pixels to its right, centered vertically on the same workspace. The dock follows as you drag Folio by the title bar or with **Super + left mouse button**. At the screen edge it stays within the usable screen area. If you close the Folio window beside the dock, the dock moves to another open Folio window. Closing the last Folio window hides the dock.
- Open **Metamorphosis** from the app launcher, or choose **Drop dock** in its tray menu. Drag a file from Folio onto the dock. On the tested Omarchy configuration, you can hold **Shift + Super + left mouse button** while dragging. The ring opens as you drag over it. Hover over **Convert**, **Tools** or **Actions** to switch rings, then release on the operation you want.
- Hover over **More** to turn the page while dragging. You can also drop on **More** and then click an operation. **Terminal** opens Omarchy's default terminal in the file's folder.

If the ring stops responding, choose **Quit** in the tray menu and reopen Metamorphosis from the launcher.

## Dock appearance

Use the **Opacity** slider below **Drop Files Here** to adjust the fill live. You can also focus the slider and use the arrow keys. The new value is saved for the next launch. Text and outlines keep their full opacity. The slider label follows the Omarchy language at startup and is available in English, German and French. Other languages fall back to English.

The dock reads the current Omarchy palette when Metamorphosis starts. Quit from the tray and start it again to apply a new theme.

The starting values come from `~/.config/morph/omarchy-dock.toml`, or the corresponding path under `$XDG_CONFIG_HOME`. The slider takes precedence after you use it. Both settings are whole percentages from 0 to 100.

```toml
[opacity]
core = 78
backdrop = 74
```

`core` controls the background of the idle orb and the middle of the expanded ring. `backdrop` controls the disk behind the ring. Text and outlines keep their full opacity.

## Update

Quit Metamorphosis, then run these commands from the clone.

```bash
git pull --ff-only
bash install.sh
```

The launcher and Folio integration keep the same paths. The installer uses the Metamorphosis version and checksum pinned in the checkout.

## Uninstall

Quit Metamorphosis. If you added the `dofile` line to Hyprland, remove it and run `hyprctl reload`. Then remove these files for the default installation:

- `${XDG_DATA_HOME:-$HOME/.local/share}/folio/plugins/metamorphosis/` (plugin manifest and translations)
- `${XDG_DATA_HOME:-$HOME/.local/share}/applications/metamorphosis.desktop`
- `~/.local/opt/metamorphosis`, which holds the app and launcher

Press `F5` in Folio to refresh the context menu. Metamorphosis keeps its preferences under `${XDG_CONFIG_HOME:-$HOME/.config}/morph`.

The modified Dock script comes from Metamorphosis 1.3.0 and is distributed under its [MIT license](dock/LICENSE-MIT).
