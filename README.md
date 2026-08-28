# Light Pen

A minimal macOS screen-annotation pen: draw over any app, on any Space, while screen sharing. Menu-bar app, no Dock icon, no special permissions.

## Usage

For development:

```sh
swift build
.build/debug/LightPen
```

To install as a real app (needed for Spotlight/Dock launching, the app
icon, and the "Launch at Login" menu toggle, which requires a proper
`.app` bundle identity):

```sh
./scripts/build_app.sh
rm -rf "/Applications/Light Pen.app" && cp -R "build/Light Pen.app" /Applications/
open "/Applications/Light Pen.app"
```

The bundle is ad-hoc signed (no Apple Developer account needed) so its
identity — and therefore its login-item registration — stays stable across
rebuilds. Re-run the two steps above any time you rebuild.

A pencil icon appears in the menu bar. Toggle **Launch at Login** from that
menu to have Light Pen start automatically at boot (only works when running
from the installed `/Applications/Light Pen.app`, not from `swift run`).

- **⌃⌥⌘D** — toggle draw mode anywhere (system-wide hotkey)
- **Drag** — draw
- **Double right-click** — start typing at that spot (hand-written font); **Enter** commits it, **Delete** erases what you typed, **Esc** cancels it
- **1–8** — switch color (red, orange, yellow, green, blue, purple, white, black)
- **[ / ]** — decrease / increase pen size
- **Delete** — clear strokes and text, stay in draw mode
- **Esc** — exit draw mode and clear the screen

Color, size, and font can also be set from the menu-bar menu. Typed text uses the current pen color and a size that scales with the current pen size. Leaving draw mode always wipes the strokes and text, so nothing lingers on a shared screen.

When screen sharing, share the **screen** (not a single app window) — window sharing captures only that app's own surface, so no overlay tool can appear in it.

## Roadmap

- [x] Phase 1 — transparent click-through overlay, global hotkey, raw strokes
- [x] Colors and pen sizes
- [x] Multi-display support (one overlay per screen, hotplug-aware)
- [ ] Phase 2 — stroke smoothing: live One Euro filter + Catmull-Rom, then RDP simplification + Schneider cubic-Bézier fitting on release
- [ ] Phase 3 — tune smoothing against Canva pen reference recordings
- [ ] Phase 4 — undo, auto-fade strokes
