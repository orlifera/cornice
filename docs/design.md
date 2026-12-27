# Cornice: design and plan

**Goal:** replace a SketchyBar setup with a native Swift bar made of Liquid Glass, laid out like its sister app Mensola.

**Constraints:** macOS 26 or later, Swift only, no secrets or personal settings in the source. Widgets, order, clicks and popups stay as they were. Now playing and tides are left out.

**Approaches considered:** adding the bar to Mensola (mixes two different bars), wrapping the Lua config (not all Swift), a separate native app (chosen).

**Decisions**
- One panel with an `NSGlassEffectView` per pill, so clicks between pills reach what is behind.
- Spaces come from SkyLight, a private framework. Switching sends the system's Control + number shortcuts, which needs Accessibility access. A shortcut that is off is turned on for a moment.
- The pills live in a Space of their own, so they stand still while the desktops slide.
- `gh` is the only external tool: it holds the GitHub login, so this app never sees a token.
- The theme exporter keeps the old file names (`sketchybar`, `SKETCHYBAR_THEME`), because the terminal configs refer to them. Tests pin its output to that of the original exporter.
- *Follow Tavolozza* reads that app's palette file and listens for its notification. Tavolozza does not know about Cornice. A file it cannot read counts as none.
- The `theme` command is the app's own binary, called through a link named `theme`.

**Order of work:** 1. Core and tests. 2. Services. 3. Bar, widgets, popups. 4. Settings and scripts. 5. Compare with the running bar. 6. Remove the old one.
