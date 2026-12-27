# Cornice

A bar for the top of the Mac's screen, made of Liquid Glass pills. A native Swift app for macOS 26 and later on Apple silicon, for use with the menu bar set to hide automatically. It replaces a SketchyBar setup.

Left: the Apple menu, Spaces with their apps, wind and weather, open pull requests. Right: temperature, memory and processor, date, time, Wi-Fi, battery, controls (Wi-Fi, Bluetooth, dark mode, caffeine, brightness, volume).

## Install

    brew install xcodegen
    ./scripts/install.sh         # build, sign with your own certificate if you have one, install

Then allow Cornice in System Settings > Privacy & Security > Accessibility. It is needed to open the Apple menu and to switch Spaces, which uses the "Switch to Desktop" shortcuts in System Settings > Keyboard > Keyboard Shortcuts > Mission Control: turn those on.

Turn on "Open at login" in Settings, or run `/Applications/Cornice.app/Contents/MacOS/Cornice login on`.

Right-click a pill for the theme, Settings and Quit. Opening the app again also shows Settings.

## Settings

Everything personal is in `~/Library/Application Support/Cornice/state.json`, outside this repository.

- **GitHub organisation:** counts its open pull requests through the [GitHub CLI](https://cli.github.com), so run `gh auth login` first. Cornice never sees a token.
- **Weather location:** leave it empty to find it from your network address.

## Themes

Icons and the active Space take their colours from one of five palettes, chosen by the name of the wallpaper file or picked by hand. Cornice also writes the palette for Ghostty, Warp, btop, fzf, lsd, atuin and powerlevel10k (`Sources/Core/ThemeExport.swift` lists the files). **It overwrites those files**, including `~/.config/lsd/colors.yaml`.

The app is also a command:

    ln -s /Applications/Cornice.app/Contents/MacOS/Cornice ~/.local/bin/theme
    theme great-wave             # sets ~/Pictures/Wallpapers/great-wave.* on every Space
    theme catppuccin             # no wallpaper of that name: keeps this palette
    theme auto                   # follow the wallpaper again

## Work on it

    xcodegen && open Cornice.xcodeproj
    xcodebuild -project Cornice.xcodeproj -scheme Cornice -derivedDataPath build -destination 'platform=macOS' test

Set `CORNICE_DATA=/some/folder` to run with other settings than your own. That copy also leaves the terminal colours alone.

- `Sources/Core`: settings, palettes, export, parsers. No interface code, covered by `Tests`.
- `Sources/Bar`: the glass panels, layout and popups.
- `Sources/Widgets`: each widget has a face and a click or a popup. Add a `WidgetInfo` to `Widgets.all` and it shows up in Settings.
- `Sources/Services`: system readings, Spaces, network, controls.

Spaces, dark mode, Bluetooth, brightness and the temperature sensors use private macOS interfaces, so a macOS update can break them.

Weather: Open-Meteo. Location: ipinfo.io.
