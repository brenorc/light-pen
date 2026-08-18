# Light Pen

A minimal macOS screen-annotation pen: draw over any app, on any Space, while screen sharing. Menu-bar app, no Dock icon, no special permissions.

## Usage

```sh
swift build
.build/debug/Pen
```

A pencil icon appears in the menu bar.

- **⌃⌥⌘D** — toggle draw mode anywhere (system-wide hotkey)
- **Drag** — draw
- **1–8** — switch color (red, orange, yellow, green, blue, purple, white, black)
- **[ / ]** — decrease / increase pen size
- **Delete** — clear strokes, stay in draw mode
- **Esc** — exit draw mode and clear the screen

Color and size can also be set from the menu-bar menu. Leaving draw mode always wipes the strokes, so nothing lingers on a shared screen.

When screen sharing, share the **screen** (not a single app window) — window sharing captures only that app's own surface, so no overlay tool can appear in it.

## Roadmap

- [x] Phase 1 — transparent click-through overlay, global hotkey, raw strokes
- [x] Colors and pen sizes
- [x] Multi-display support (one overlay per screen, hotplug-aware)
- [ ] Phase 2 — stroke smoothing: live One Euro filter + Catmull-Rom, then RDP simplification + Schneider cubic-Bézier fitting on release
- [ ] Phase 3 — tune smoothing against Canva pen reference recordings
- [ ] Phase 4 — undo, auto-fade strokes
