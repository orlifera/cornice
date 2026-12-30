# Cornice for Windows

The Windows version, in beta. It needs Windows 11.

**What has been tested:** GitHub's Windows machine (Windows Server 2025, one display at 100%, connected by cable) builds it on every change, opens it and looks at the bar from outside. A maximised Notepad starts right below the bar, and gets the space back when Cornice quits. The clock changes with the minute, and follows a new time and another time zone. Processor and memory change, the title follows the window in use, and new, closed and switched desktops show in the bar. The bar leaves for a full screen program and comes back. The cards, dark mode, caffeine, the weather, the theme command and Tavolozza's colours work too. The pull requests are read from a stand-in for the GitHub CLI.

**What hasn't:** nobody has used it on a real PC. Several displays, scaling above 100%, a taskbar at the top, Wi-Fi, Bluetooth, the battery, brightness, volume, waking from sleep and the Arm build are untested.

## Install

1. Download [x64 or Arm64](https://github.com/orlifera/cornice/releases), from the newest release named *Cornice for Windows*, and unzip it where you want to keep it.
2. Open `Cornice.exe`. It isn't signed, so Windows may warn: **More info**, then **Run anyway**.
3. Right-click a pill for the theme, Settings and Quit. Opening the app again also shows Settings. There is no icon next to the clock.

To remove it, switch off *Open when I sign in*, quit it, and delete its folder, `%APPDATA%\Cornice` and, if it is there, `%LOCALAPPDATA%\Microsoft\Windows Terminal\Fragments\Cornice`.

## How it differs from the Mac app

| Mac | Windows |
|---|---|
| Takes the place of the menu bar | A bar at the top of every display. The taskbar stays, and other windows keep off the bar |
| Apple menu | Start |
| Spaces with their apps | Virtual desktops with their programs. The plus opens Task View |
| No window title | A pill with the title of the window in use |
| Temperature | Not there: Windows gives a normal user no reading to trust |
| Click on memory and processor: Activity Monitor | Task Manager |
| Click on the date: Calendar | The calendar of Windows |
| Colours for Ghostty, Warp, btop, fzf, lsd, atuin and powerlevel10k | A colour scheme named *Cornice* for Windows Terminal. Pick it once in Terminal's settings; it shows up after Terminal restarts |
| `theme great-wave` | `Cornice.exe theme great-wave`, with wallpapers from `Pictures\Wallpapers` |
| Time until the battery is full | Only that it is plugged in |

When the screen is too narrow for all the pills, some make room: first the title gets shorter, then pull requests and weather go.

Cornice switches desktops by pressing Ctrl + Win + an arrow for you. Windows doesn't let it do that while a program that runs as administrator is in front. Wi-Fi, Bluetooth, brightness and volume show only on a PC that has them and lets Cornice change them. Brightness works for built-in displays.

Settings are in `%APPDATA%\Cornice\state.json`, and problems are written to `log.txt` next to it. The weather comes from Open-Meteo, and the place from ipinfo.io unless you set one. Hide the weather pill, and Cornice asks neither. Pull requests come through the [GitHub CLI](https://cli.github.com), so run `gh auth login` first.

## Build it

Needs the .NET 10 SDK, on Windows, macOS or Linux.

    dotnet test windows/tests/Core.Tests
    scripts/build-windows.sh            # or: scripts/build-windows.sh win-arm64

`windows/src/Core` has the logic, `windows/src/App` the app, and `windows/src/Kit` what it shares with my other apps for Windows. `windows/tests/live/live.ps1` is the test on a real desktop. A tag like `windows-v0.1.0` makes a pre-release.
