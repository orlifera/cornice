# Cornice

[![Tests](https://raw.githubusercontent.com/orlifera/cornice/badges/tests.svg)](https://github.com/orlifera/cornice/actions/workflows/tests.yml) [![Core coverage](https://raw.githubusercontent.com/orlifera/cornice/badges/coverage.svg)](#tests) [![Version](https://raw.githubusercontent.com/orlifera/cornice/badges/version.svg)](https://github.com/orlifera/cornice/releases/latest)

**[cornice-app.netlify.app](https://cornice-app.netlify.app/)**

A bar for the top of the Mac's screen, made of Liquid Glass pills. A native Swift app for macOS 26 and later on Apple silicon, for use with the menu bar set to hide automatically. There is a [version for Windows 11](docs/windows.md) too, in beta. It is an alternative to SketchyBar for people who would rather not write a config.

![The bar over The Great Wave, with the controls open](docs/images/bar.png)

Left: the Apple menu, Spaces with their apps, wind and weather, open pull requests. Right: temperature, memory and processor, date, time, Wi-Fi, battery, controls (Wi-Fi, Bluetooth, dark mode, caffeine, brightness, volume).

## Install

Download `Cornice.zip` from the [latest release](https://github.com/orlifera/cornice/releases/latest); [the landing page](https://cornice-app.netlify.app/#install) has the steps. Or build it:

    brew install xcodegen
    ./scripts/install.sh         # build, sign with your own certificate if you have one, install

Then allow Cornice in System Settings > Privacy & Security > Accessibility. It is needed to open the Apple menu and to switch Spaces.

Turn on "Open at login" in Settings, or run `/Applications/Cornice.app/Contents/MacOS/Cornice login on`.

Right-click a pill for the theme, Settings and Quit. Opening the app again also shows Settings.

For Windows, see [Cornice for Windows](docs/windows.md).

## Settings

Everything personal is in `~/Library/Application Support/Cornice/state.json`, outside this repository.

- **GitHub organisation:** counts its open pull requests through the [GitHub CLI](https://cli.github.com), so run `gh auth login` first. Cornice never sees a token.
- **Weather location:** leave it empty to find it from your network address.
- **Failing checks:** a red pill appears when the default branch of one of your own repositories fails its checks, and lists them. It also asks through the GitHub CLI.
- **Claude Code sessions:** how many sessions ask you something, are working, or wait for you; click one to bring its terminal forward. It reads the session files that Grafite's hooks keep in `~/Library/Application Support/Grafite/Claude`, and shows nothing without them.

## Themes

Icons and the active Space take their colours from one of five palettes, chosen by the name of the wallpaper file or picked by hand. Cornice also writes the palette for Ghostty, Warp, btop, fzf, lsd, atuin and powerlevel10k (`Sources/Core/ThemeExport.swift` lists the files). **It overwrites those files**, including `~/.config/lsd/colors.yaml`.

*Follow Tavolozza* takes the colours from [Tavolozza](https://github.com/orlifera/tavolozza) instead, which makes a palette from any wallpaper. Without Tavolozza's file, it follows the name of the wallpaper.

The app is also a command:

    ln -s /Applications/Cornice.app/Contents/MacOS/Cornice ~/.local/bin/theme
    theme great-wave             # sets ~/Pictures/Wallpapers/great-wave.* on every Space
    theme catppuccin             # no wallpaper of that name: keeps this palette
    theme tavolozza              # follow Tavolozza
    theme auto                   # follow the wallpaper again

## Work on it

    xcodegen && open Cornice.xcodeproj
    xcodebuild -project Cornice.xcodeproj -scheme Cornice -derivedDataPath build -destination 'platform=macOS' test

Set `CORNICE_DATA=/some/folder` to run with other settings than your own. That copy also leaves the terminal colours alone.

Push a tag like `v1.0.1` and GitHub builds a release. `scripts/deploy-site.sh` then publishes `site/` with that release. A build from `install.sh` contains the name on your certificate, so don't share it.

- `Sources/Core`: settings, palettes, export, parsers. No interface code, covered by `Tests`.
- `Sources/Bar`: the glass panels, layout and popups.
- `Sources/Widgets`: each widget has a face and a click or a popup. Add a `WidgetInfo` to `Widgets.all` and it shows up in Settings.
- `Sources/Services`: system readings, Spaces, network, controls.

Spaces, dark mode, Bluetooth, brightness and the temperature sensors use private macOS interfaces, so a macOS update can break them.

Weather: Open-Meteo. Location: ipinfo.io.

## Tests

GitHub runs the tests on every push. Core coverage is the share of lines in `Sources/Core`, the app's logic, that they run. Windows and calls to macOS are left out of that number. The run fails if it drops below 100%.

GitHub also draws the main screens with invented data and compares them, pixel by pixel, with the pictures in `Tests/Screens`. After a change you want, let GitHub draw the new ones, take them with `swift -O scripts/screens.swift accept`, look at them and commit them.
