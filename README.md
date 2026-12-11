# Metamorphosis ins Folio-Kontextmenü einbinden

Der Folio-Menüeintrag **Mit Metamorphosis konvertieren** öffnet den Format-Ring für die ausgewählten Dateien. Für Drag-and-drop gibt es das Fenster **Drop Files Here**. Die Anleitung verwendet Folio 0.8.4 und Metamorphosis 1.3.0 auf Omarchy für x86‑64.

## Installation

Benötigt werden Folio, `curl` und `jq`. Das offizielle AppImage wird nach der SHA‑256-Prüfung entpackt und lokal gestartet. So braucht es keinen FUSE-Mount und keine Systeminstallation. Der Ablauf legt die Programmdateien unter `~/.local/opt/metamorphosis` ab.

```bash
bash <<'BASH'
set -euo pipefail

version=1.3.0
sha256=5281ceb3675054ae1a165f7fe0353a040ad83d52352795a191a3fcbe5252cfb5
image="Metamorphosis_${version}_amd64.AppImage"
app_dir="$HOME/.local/opt/metamorphosis"
data_dir="${XDG_DATA_HOME:-$HOME/.local/share}"
plugin_dir="$data_dir/folio/plugins/metamorphosis"

mkdir -p "$app_dir" "$plugin_dir" "$data_dir/applications"
if [[ ! -x "$app_dir/$version/AppRun" ]]
then
  staging=$(mktemp -d "$app_dir/.install.XXXXXXXX")
  trap 'rm -rf -- "$staging"' EXIT
  curl -fL "https://github.com/medbm5/morph/releases/download/v$version/$image" -o "$staging/$image"
  printf '%s  %s\n' "$sha256" "$staging/$image" | sha256sum --check
  chmod u+x "$staging/$image"
  (cd "$staging" && "./$image" --appimage-extract >/dev/null)
  mv -T -- "$staging/squashfs-root" "$app_dir/$version"
fi
ln -sfnT "$version" "$app_dir/current"

cat > "$app_dir/metamorphosis" <<'SH'
#!/bin/sh
set -eu
app_dir=$(dirname -- "$(readlink -f -- "$0")")
exec "$app_dir/current/AppRun" "$@"
SH
chmod u+x "$app_dir/metamorphosis"

jq -n --arg app "$app_dir/metamorphosis" '{
  folio: 1,
  requires: [$app],
  actions: [{
    id: "convert",
    label: "Mit Metamorphosis konvertieren",
    menu: "main",
    files: true,
    detach: true,
    command: [$app, "--ring", "convert"]
  }]
}' > "$plugin_dir/manifest.json"

cat > "$data_dir/applications/metamorphosis.desktop" <<DESKTOP
[Desktop Entry]
Type=Application
Name=Metamorphosis
Exec="$app_dir/metamorphosis"
Icon=$app_dir/current/usr/share/icons/hicolor/128x128/apps/metamorphosis.png
Terminal=false
Categories=Utility;
DESKTOP
BASH
```

Metamorphosis richtet beim ersten Start auch Kontextmenüs für andere Dateimanager ein. Wenn du nur die Folio-Aktion möchtest, setze davor den Versionsmarker. Beim Aktualisieren muss der Marker zur neuen Version passen.

```bash
config_dir="${XDG_CONFIG_HOME:-$HOME/.config}/morph"
mkdir -p "$config_dir"
printf '%s' '1.3.0' > "$config_dir/integration.version"
```

[Metamorphosis-Release v1.3.0](https://github.com/medbm5/morph/releases/tag/v1.3.0) · [Folio-Plugin-Doku](https://github.com/omacom/folio/blob/v0.8.4/docs/plugins.md#actions)

## Bedienung

- **Rechtsklick:** In Folio `F5` drücken und eine oder mehrere Dateien auswählen. **Mit Metamorphosis konvertieren** öffnet den Format-Ring. Die neue Datei erscheint neben dem Original.
- **Drop Dock:** Metamorphosis starten und bei Bedarf **Drop dock** im Tray-Menü öffnen. In Folio `Shift` + `Super` halten, eine Datei mit der linken Maustaste ins Fenster **Drop Files Here** ziehen und beim gewünschten Format loslassen. Der Ring öffnet sich beim Darüberziehen. Im Test lief das Dock als separates Fenster.

Auf Omarchy wurden Rechtsklick und Drag-and-drop in einer isolierten Wayland-Sitzung mit Sway getestet. Der Rechtsklick hat auch nach einem Folio-Neustart zwei markierte PNG-Dateien als JPEG gespeichert. In der laufenden Hyprland-Konfiguration blieb `Shift` + `Super` + Linksklick frei. `Super` + Linksklick verschiebt dort weiterhin Fenster.

## Drop Dock erneut öffnen und zurücksetzen

Läuft Metamorphosis bereits, öffnet ein erneuter App-Start die Einstellungen. Den Ring findest du im Tray-Menü unter **Drop dock**.

Bleibt der Ring nach einer Aktion leer, beende Metamorphosis im Tray-Menü über **Quit** und starte es erneut. So wird der Ring zurückgesetzt. Gespeicherte Einstellungen bleiben erhalten.

Unter Hyprland kann das normale Dock-Fenster beim Aufklappen zu klein bleiben. Eine Mindestgröße nur für das Drop Dock gibt dem Ring Platz. Beispiel für Hyprland 0.57 mit Lua:

```lua
hl.window_rule({
  match = { class = "^metamorphosis$", initial_title = "^Metamorphosis dock$" },
  float = true,
  size = { 600, 600 },
  min_size = { 560, 560 },
})
```

Die Regel kommt in `~/.config/hypr/hyprland.lua`. Lade die Konfiguration mit `hyprctl reload` neu und öffne das Dock erneut. [Hyprland-Fensterregeln](https://wiki.hypr.land/0.57.0/configuring/core/rules/window-rules/)

## Aktualisieren und entfernen

Zum Aktualisieren Metamorphosis über das Tray-Menü beenden. Im Installationsblock `version` und `sha256` durch die Angaben des neuen Releases ersetzen und den Block erneut ausführen. Folio verwendet weiterhin denselben Startpfad. Danach kann das alte Versionsverzeichnis entfernt werden.

Zum Entfernen Metamorphosis beenden, `folio/plugins/metamorphosis/manifest.json` und `applications/metamorphosis.desktop` unter `${XDG_DATA_HOME:-$HOME/.local/share}` löschen und `~/.local/opt/metamorphosis` entfernen. Mit `F5` lädt Folio seine Menüs neu. Die persönlichen Einstellungen unter `${XDG_CONFIG_HOME:-$HOME/.config}/morph` bleiben erhalten.
