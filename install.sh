#!/usr/bin/env bash
set -euo pipefail

version=1.3.0
sha256=5281ceb3675054ae1a165f7fe0353a040ad83d52352795a191a3fcbe5252cfb5
appimage="Metamorphosis_${version}_amd64.AppImage"
source_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/dock" && pwd)"
app_dir="${MORPH_INSTALL_DIR:-$HOME/.local/opt/metamorphosis}"
config_dir="${XDG_CONFIG_HOME:-$HOME/.config}/morph"
state_dir="${XDG_STATE_HOME:-$HOME/.local/state}/morph"
data_dir="${XDG_DATA_HOME:-$HOME/.local/share}"
plugin_dir="$data_dir/folio/plugins/metamorphosis"
icon_name=metamorphosis-omarchy
icon_dir="$data_dir/icons/hicolor/128x128/apps"
icon_template_dir="$HOME/.config/omarchy/icons/papercraft"

if [[ $(uname -m) != x86_64 ]]; then
    printf '%s\n' 'This installer uses the x86-64 Metamorphosis AppImage.' >&2
    exit 1
fi

for dependency in cc pkg-config curl sha256sum jq python; do
    if ! command -v "$dependency" >/dev/null; then
        printf 'Missing dependency: %s\n' "$dependency" >&2
        exit 1
    fi
done
python -c 'import tomllib'
webkit_flags=$(pkg-config --cflags webkit2gtk-4.1)
read -r -a webkit_cflags <<< "$webkit_flags"

mkdir -p "$app_dir"
staging=$(mktemp -d "$app_dir/.install.XXXXXXXX")
desktop_staging=
cleanup() {
    rm -r -- "$staging"
    if [[ -f $desktop_staging ]]; then
        rm -- "$desktop_staging"
    fi
}
trap cleanup EXIT

cc -std=gnu17 -Wall -Wextra -Werror -fPIC -shared "${webkit_cflags[@]}" \
    -o "$staging/resize-dock.so" "$source_dir/resize-dock.c" -ldl

if [[ ! -x "$app_dir/$version/AppRun" ]]; then
    curl -fsSL "https://github.com/medbm5/morph/releases/download/v$version/$appimage" -o "$staging/$appimage"
    printf '%s  %s\n' "$sha256" "$staging/$appimage" | sha256sum --check
    chmod u+x "$staging/$appimage"
    (cd "$staging" && "./$appimage" --appimage-extract >/dev/null)
    mv -T -- "$staging/squashfs-root" "$app_dir/$version"
fi

mkdir -p "$app_dir/bin" "$config_dir" "$state_dir" "$plugin_dir/i18n" "$data_dir/applications" \
    "$icon_dir" "$icon_template_dir" "$app_dir/share-bin"
ln -sfnT "$version" "$app_dir/current"
install -m 644 "$source_dir/dock.js" "$source_dir/render-dock-theme.py" "$source_dir/hyprland.lua" \
    "$source_dir/resize-dock.c" "$source_dir/LICENSE-MIT" "$app_dir/"
install -m 755 "$source_dir/metamorphosis" "$staging/launcher"
install -m 755 "$source_dir/bin/x-terminal-emulator" "$app_dir/bin/x-terminal-emulator"
install -m 755 "$source_dir/bin/localsend" "$app_dir/share-bin/localsend"
mv -T -- "$staging/resize-dock.so" "$app_dir/resize-dock.so"
mv -T -- "$staging/launcher" "$app_dir/metamorphosis"

if [[ ! -e "$config_dir/integration.version" && ! -L "$config_dir/integration.version" ]]; then
    (set -o noclobber; printf '%s' "$version" > "$config_dir/integration.version")
fi
if [[ ! -e "$config_dir/omarchy-dock.toml" && ! -L "$config_dir/omarchy-dock.toml" ]]; then
    (set -o noclobber; cat "$source_dir/omarchy-dock.toml" > "$config_dir/omarchy-dock.toml")
fi

jq -n --arg app "$app_dir/metamorphosis" '{
  folio: 1,
  requires: [$app],
  actions: [{
    id: "convert",
    label: "Convert with Metamorphosis",
    menu: "main",
    files: true,
    detach: true,
    command: [$app, "--ring", "convert"]
  }]
}' > "$plugin_dir/manifest.json"
install -m 644 "$source_dir/folio-i18n/de.json" "$source_dir/folio-i18n/fr.json" "$plugin_dir/i18n/"

install -m 644 "$source_dir/$icon_name.svg.tpl" "$icon_template_dir/"
ln -sfnT "$app_dir/current/usr/share/icons/hicolor/128x128/apps/metamorphosis.png" "$icon_dir/$icon_name.png"

# Quickshell notices changes to the launcher directory when the entry is replaced.
desktop_staging=$(mktemp "$data_dir/applications/.metamorphosis.XXXXXXXX")
cat > "$desktop_staging" <<DESKTOP
[Desktop Entry]
Type=Application
Name=Metamorphosis
GenericName=File converter
GenericName[de]=Dateikonverter
Exec="$app_dir/metamorphosis" --drop-dock
Icon=$icon_name
Terminal=false
Categories=Utility;
Actions=Settings;

[Desktop Action Settings]
Name=Settings
Name[de]=Einstellungen
Exec="$app_dir/metamorphosis"
DESKTOP
chmod 644 "$desktop_staging"
mv -T -- "$desktop_staging" "$data_dir/applications/metamorphosis.desktop"

if command -v omarchy >/dev/null && ! omarchy theme set icons; then
    printf 'Could not refresh the Papercraft icon. Metamorphosis can use the original icon until the next theme switch.\n' >&2
fi

printf 'Installed Metamorphosis and the Folio action in %s\n' "$app_dir"
