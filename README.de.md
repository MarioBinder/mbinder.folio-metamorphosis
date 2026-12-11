# Metamorphosis für Folio unter Omarchy

[English](README.md)

OpenShelf für macOS war der Anstoß, nach einem ähnlichen Ablauf unter Linux zu suchen. Dieses Projekt bindet Metamorphosis in Folio unter Omarchy und Hyprland ein. Öffne den Konvertierungsring über das Rechtsklickmenü oder ziehe Dateien aufs Drop Dock. [OpenShelf](https://github.com/Manan-Santoki/OpenShelf) · [Metamorphosis](https://github.com/medbm5/morph) · [Folio](https://github.com/omacom/folio) · [Omarchy](https://github.com/omacom/omarchy) · [Hyprland](https://github.com/hyprwm/Hyprland)

Die Anleitung gilt für Omarchy auf x86-64 mit Folio 0.8.4, Hyprland 0.57 und Metamorphosis 1.3.0.

## Installation

Du brauchst Git, Bash, `curl`, `jq`, Python ab 3.11, einen als `cc` verfügbaren C-Compiler und die Entwicklungsdateien für WebKitGTK 4.1. Die Header müssen über `pkg-config --cflags webkit2gtk-4.1` erreichbar sein. Die Terminal-Aktion nutzt Omarchys `xdg-terminal-exec`.

```bash
git clone https://github.com/MarioBinder/mbinder.folio-metamorphosis.git
cd mbinder.folio-metamorphosis
bash install.sh
```

Der Installer lädt das offizielle AppImage, prüft dessen fest hinterlegte SHA-256-Prüfsumme und entpackt es nach `~/.local/opt/metamorphosis`. Ist diese Version dort schon vorhanden, verwendet er sie weiter. Er kompiliert die Bibliothek fürs Drop Dock lokal und legt das Folio-Plugin sowie den Launcher-Eintrag unter `${XDG_DATA_HOME:-$HOME/.local/share}` ab. Die Installation läuft im eigenen Home-Verzeichnis ohne FUSE oder Root-Rechte. [Metamorphosis 1.3.0](https://github.com/medbm5/morph/releases/tag/v1.3.0) · [Folio-Plugin-Doku](https://github.com/omacom/folio/blob/v0.8.4/docs/plugins.md#actions)

Der Installer legt `integration.version` und `omarchy-dock.toml` im Konfigurationsordner von Metamorphosis an, falls die Dateien fehlen. Durch den Versionsmarker überspringt Metamorphosis die Einrichtung für andere Dateimanager.

Damit das rahmenlose Drop Dock unter Hyprland 0.57 automatisch neben Folio erscheint, füge die folgende Zeile nach den Omarchy-Vorgaben in `~/.config/hypr/hyprland.lua` ein. Wenn die alte Regel fürs Drop Dock direkt in der Datei steht, ersetze sie durch diese Zeile.

```lua
dofile(os.getenv("HOME") .. "/.local/opt/metamorphosis/hyprland.lua")
```

Lade die Konfiguration mit `hyprctl reload` neu und öffne Folio. [Hyprland-Fensterregeln](https://wiki.hypr.land/0.57.0/configuring/core/rules/window-rules/)

## Bedienung

- Drücke in Folio `F5`, um das Kontextmenü zu aktualisieren. Markiere eine oder mehrere Dateien und wähle im Rechtsklickmenü **Mit Metamorphosis konvertieren**. Auf Englisch heißt der Eintrag **Convert with Metamorphosis**. Die konvertierten Dateien landen neben den Originalen.
- Beim Öffnen eines Folio-Fensters erscheint der Orb auf derselben Arbeitsfläche an seiner gespeicherten Position. Standardmäßig sitzt er mit 16 logischen Pixeln Abstand rechts und vertikal mittig. Er zieht direkt mit, wenn du Folio an der Titelleiste oder mit **Super + linker Maustaste** verschiebst. Am Bildschirmrand bleibt der Orb im sichtbaren Bereich. Schließt du das Folio-Fenster neben dem Orb, zieht er zu einem anderen offenen Folio-Fenster. Beim Schließen des letzten Folio-Fensters verschwindet er.
- Öffne **Metamorphosis** im App-Launcher oder wähle im Tray-Menü **Drop dock**. Ziehe eine Datei mit der linken Maustaste aus Folio auf das Dock. Der Ring öffnet sich beim Darüberziehen. Halte den Zeiger über **Convert**, **Tools** oder **Actions**, um den Ring zu wechseln. Lass über der gewünschten Aktion los.
- Halte den Zeiger über **More**, um beim Ziehen weiterzublättern. Du kannst die Datei auch auf **More** ablegen und anschließend eine Aktion anklicken. **Terminal** öffnet Omarchys Standardterminal im Ordner der Datei.
- **Share** nutzt das erste erreichbare gekoppelte KDE-Connect-Gerät oder öffnet LocalSend mit der Dateiauswahl, sofern LocalSend installiert ist. Wähle in LocalSend ein Gerät zum Senden aus. [Metamorphosis-Quellcode zu Share](https://github.com/medbm5/morph/blob/v1.3.0/crates/morph-platform/src/actions.rs#L225-L255)

![Convert-Ring von Metamorphosis im Matrix-Theme](docs/images/matrix-convert.png)

*Der Convert-Ring zeigt die verfügbaren Ausgabeformate.*

![Zweite Seite des Tools-Rings von Metamorphosis im Matrix-Theme](docs/images/matrix-tools.png)

*Über More gelangst du zur nächsten Seite mit Werkzeugen.*

Reagiert der Ring nicht mehr, beende Metamorphosis im Tray-Menü über **Quit** und starte es erneut aus dem Launcher.

## Größe und Position des Orbs

- Ziehe den ruhenden Orb mit **Super + rechter Maustaste**, um seine Größe zu ändern. Er bleibt quadratisch und misst mindestens 320 × 320 logische Pixel. Der Konvertierungsring kann sich größer öffnen. Danach kehrt der Orb zu seiner Ruhegröße zurück.
- Ziehe den Orb mit **Super + linker Maustaste**, um seine Position relativ zu Folio zu ändern. Von dort aus folgt er dem Fenster weiter. Am Bildschirmrand passt sich die Position an den nutzbaren Bereich an.

Sobald du loslässt, speichert der Orb seine neue Größe oder Position. Beim nächsten Öffnen übernimmt er die gespeicherten Werte. Die Dateien liegen unter `${XDG_STATE_HOME:-$HOME/.local/state}/morph/`.

- `omarchy-dock-size` speichert die Ruhegröße als einzelne Ganzzahl.
- `omarchy-dock-position` speichert Seite, Abstand und vertikalen Versatz relativ zu Folio.

Zum Zurücksetzen schließe Folio und den Orb und lösche die Datei der jeweiligen Einstellung. Lade Hyprland mit `hyprctl reload` neu und öffne Folio wieder.

## Aussehen des Docks

Im Papercraft-Iconset übernimmt das Metamorphosis-Symbol beim Themewechsel automatisch die neuen Farben. Iconsets ohne Vorlage verwenden das Originalsymbol. [Omarchy-Icon-Renderer](https://github.com/omacom/omarchy/blob/v4.6.0/bin/omarchy-theme-set-icons)

Der Regler **Deckkraft** unter **Drop Files Here** ändert die Fläche sofort. Du kannst den Regler auch mit den Pfeiltasten bedienen. Der Wert bleibt beim nächsten Start erhalten. Schrift und Konturen behalten ihre Deckkraft. Beim Start übernimmt der Regler die Omarchy-Sprache. Englisch zeigt **Opacity**, Deutsch **Deckkraft** und Französisch **Opacité**. Für weitere Sprachen erscheint der englische Text.

Beim Start übernimmt das Dock die Farben des aktuellen Omarchy-Themes. Beende Metamorphosis über das Tray-Menü und starte es erneut, um ein anderes Theme zu übernehmen.

Die Startwerte stehen in `~/.config/morph/omarchy-dock.toml`. Falls du `$XDG_CONFIG_HOME` gesetzt hast, gilt der Pfad unter diesem Verzeichnis. Nach Benutzung des Reglers hat dessen Wert Vorrang. Erlaubt sind ganze Prozentwerte von 0 bis 100.

```toml
[opacity]
core = 78
backdrop = 74
```

`core` regelt den Hintergrund des ruhenden Orbs und die Mitte des geöffneten Rings. `backdrop` regelt die Fläche hinter dem Ring. Schrift und Konturen behalten ihre Deckkraft.

## Aktualisieren

Beende Metamorphosis und führe im geklonten Repository diese Befehle aus.

```bash
git pull --ff-only
bash install.sh
hyprctl reload
```

Launcher und Folio-Integration behalten ihre Pfade. Der Installer verwendet die im Repository hinterlegte Metamorphosis-Version samt Prüfsumme.

## Entfernen

Beende Metamorphosis. Falls du die `dofile`-Zeile in Hyprland ergänzt hast, entferne sie und lade die Konfiguration mit `hyprctl reload` neu. Entferne anschließend die Dateien der Standardinstallation.

- `${XDG_DATA_HOME:-$HOME/.local/share}/folio/plugins/metamorphosis/` mit Manifest und Übersetzungen
- `${XDG_DATA_HOME:-$HOME/.local/share}/applications/metamorphosis.desktop`
- `${XDG_DATA_HOME:-$HOME/.local/share}/icons/hicolor/128x128/apps/metamorphosis-omarchy.png`
- `~/.config/omarchy/icons/papercraft/metamorphosis-omarchy.svg.tpl`
- `~/.local/opt/metamorphosis` mit der Anwendung und dem Starter

Aktualisiere die App-Symbole mit `omarchy theme set icons`. Drücke in Folio `F5`, um das Kontextmenü zu aktualisieren. Die persönlichen Einstellungen von Metamorphosis liegen weiter unter `${XDG_CONFIG_HOME:-$HOME/.config}/morph`.

Das angepasste Dock-Skript stammt aus Metamorphosis 1.3.0 und steht unter dessen [MIT-Lizenz](dock/LICENSE-MIT).
