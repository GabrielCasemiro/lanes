<div align="center">

# Lanes

**A keyboard-first window manager for ultrawide monitors and parallel AI coding agents.**

Native Swift · menu bar app · macOS 14+ · no config required · no SIP changes

<img src="docs/demos/overview.svg" alt="Animated demo: on an ultrawide split into four lanes, an editor moves and grows across lanes, a browser jumps to lane 4, three Claude Code terminals tile into a grid, and a saved workspace puts everything back in place" width="860">

</div>

---

Halves and quarters work on a laptop. On a 3440 × 1440 ultrawide, a half-screen window is 1720 px of mostly empty line length, and a maximized one is unreadable.

Lanes splits each display into vertical **lanes** (4 on an ultrawide, 2 on a regular screen). Windows move, grow and shrink one lane at a time, so you can lay out a terminal, an editor and a browser without dragging anything. It also tiles a set of AI coding agent terminals into a grid with one shortcut, and saves whole multi-app layouts that you can restore later.

## Features

### Move between lanes

<kbd>⌃</kbd><kbd>⌥</kbd><kbd>←</kbd> / <kbd>→</kbd> moves the focused window one lane and keeps its width. <kbd>⌃</kbd><kbd>⌥</kbd><kbd>1</kbd>–<kbd>6</kbd> jumps straight to a lane. At the screen edge the window moves on to your next display. With no display there, it narrows toward the edge, one lane per press.

<img src="docs/demos/move.svg" alt="Animated demo: an editor window steps from lane 1 to lane 4 with Control-Option-Right, then jumps back to lane 1" width="720">

### Grow and shrink

<kbd>⌃</kbd><kbd>⌥</kbd><kbd>⇧</kbd><kbd>→</kbd> widens a window by one lane; <kbd>⌃</kbd><kbd>⌥</kbd><kbd>⇧</kbd><kbd>←</kbd> takes one back. Any width from 860 px to the full 3440 px is a keystroke or two away.

<img src="docs/demos/grow.svg" alt="Animated demo: an editor in lane 2 grows to span lanes 2–4, then shrinks back to one lane" width="720">

### Stack two windows in a lane

<kbd>⌃</kbd><kbd>⌥</kbd><kbd>↑</kbd> / <kbd>↓</kbd> puts a window in the top or bottom half of its lane. Press the same key again for full height.

<img src="docs/demos/stack.svg" alt="Animated demo: a browser takes the top half of lane 4 and a terminal jumps into the bottom half" width="720">

### Center for reading

A maximized window on an ultrawide is unreadable. <kbd>⌃</kbd><kbd>⌥</kbd><kbd>C</kbd> centers it at 50% width; press again for 60%, then 40%. <kbd>⌃</kbd><kbd>⌥</kbd><kbd>↩</kbd> maximizes.

<img src="docs/demos/center.svg" alt="Animated demo: a full-width editor is centered at 50%, then 60%, then 40%, then maximized again" width="720">

### Agent grid

<kbd>⌃</kbd><kbd>⌥</kbd><kbd>A</kbd> tiles every window of the front app into a balanced grid. Five Claude Code, Codex or Gemini CLI terminals become a row of 3 and a row of 2. It works with the terminal you already use: Terminal, iTerm2, Ghostty, WezTerm and others. <kbd>⌃</kbd><kbd>⌥</kbd><kbd>⇧</kbd><kbd>A</kbd> tiles every window on the display.

<img src="docs/demos/agent-grid.svg" alt="Animated demo: five overlapping Claude Code terminals snap into a 3 plus 2 grid" width="720">

### Workspaces

Save the arrangement of every open window from the menu bar, then restore it with <kbd>⌃</kbd><kbd>⌥</kbd><kbd>⌘</kbd><kbd>1</kbd>–<kbd>9</kbd>. Apps that aren't running are launched, and each window returns to its nearest saved slot.

<img src="docs/demos/workspace.svg" alt="Animated demo: an arranged layout of terminals, editor and browser gets scrambled, then restored with Control-Option-Command-1" width="720">

### Drag to snap

Hold <kbd>⇧</kbd> while dragging a window to see the lanes, and release to snap into the one under the pointer. Add <kbd>⌘</kbd> to stretch across several lanes. Near the top or bottom edge, the target becomes a half-height cell.

<img src="docs/demos/drag.svg" alt="Animated demo: dragging a window with Shift shows the lanes and snaps it into lane 1; dragging again with Shift-Command spans lanes 1 and 2" width="720">

### Also included

- **Undo:** <kbd>⌃</kbd><kbd>⌥</kbd><kbd>Z</kbd> returns the focused window to where it was before its last move.
- **Halves and thirds** when you want them (see [Shortcuts](#shortcuts)).
- **Runs in the background:** starts at login, restarts itself if it crashes, and stays out of the Dock.

## Install

Lanes needs to control other apps' windows through macOS's Accessibility API. Apple doesn't allow that for Mac App Store apps, so you build it from source.

**Requirements:** macOS 14 Sonoma or later, and Xcode or the Xcode Command Line Tools (Swift 5.9+).

```sh
git clone https://github.com/GabrielCasemiro/lanes.git
cd lanes
scripts/build-app.sh --install
```

This builds a release version, signs it, copies `Lanes.app` to `/Applications` and installs a launch agent that keeps it running. When macOS asks, allow Lanes under **System Settings → Privacy & Security → Accessibility**.

> **Signing:** the script signs with your *Apple Development* certificate if you have one, so Accessibility access survives rebuilds. Without one it uses ad-hoc signing, and you'll need to re-allow Lanes in Accessibility after each rebuild. To pick a specific certificate, set `LANES_SIGN_IDENTITY`.

To build without installing, run `scripts/build-app.sh`; the app lands in `build/Lanes.app`.

## Learn it in five minutes

Open [`docs/trainer.html`](docs/trainer.html) in a browser. It simulates an ultrawide screen with seven short lessons (move, grow, stack, center, agent grid, drag to snap, workspaces) and a key checker that shows which modifier keys your keyboard actually sends.

## Shortcuts

### Lanes

| Shortcut | Action |
|---|---|
| <kbd>⌃</kbd><kbd>⌥</kbd><kbd>←</kbd> / <kbd>→</kbd> | Move one lane left / right |
| <kbd>⌃</kbd><kbd>⌥</kbd><kbd>⇧</kbd><kbd>→</kbd> | Grow by one lane |
| <kbd>⌃</kbd><kbd>⌥</kbd><kbd>⇧</kbd><kbd>←</kbd> | Shrink by one lane |
| <kbd>⌃</kbd><kbd>⌥</kbd><kbd>↑</kbd> / <kbd>↓</kbd> | Top / bottom half; press again for full height |
| <kbd>⌃</kbd><kbd>⌥</kbd><kbd>1</kbd> … <kbd>6</kbd> | Jump to lane N |
| <kbd>⌃</kbd><kbd>⌥</kbd><kbd>↩</kbd> | Maximize |
| <kbd>⌃</kbd><kbd>⌥</kbd><kbd>C</kbd> | Center; press again to cycle widths |

### Halves and thirds

| Shortcut | Action |
|---|---|
| <kbd>⌃</kbd><kbd>⌥</kbd><kbd>[</kbd> / <kbd>]</kbd> | Left / right half |
| <kbd>⌃</kbd><kbd>⌥</kbd><kbd>D</kbd> <kbd>F</kbd> <kbd>G</kbd> | Left / center / right third |
| <kbd>⌃</kbd><kbd>⌥</kbd><kbd>E</kbd> / <kbd>T</kbd> | Left / right two thirds |

### Many windows

| Shortcut | Action |
|---|---|
| <kbd>⌃</kbd><kbd>⌥</kbd><kbd>A</kbd> | Agent grid: tile all windows of the front app |
| <kbd>⌃</kbd><kbd>⌥</kbd><kbd>⇧</kbd><kbd>A</kbd> | Tile every window on the display |
| <kbd>⌃</kbd><kbd>⌥</kbd><kbd>⌘</kbd><kbd>1</kbd> … <kbd>9</kbd> | Restore workspace N |
| <kbd>⌃</kbd><kbd>⌥</kbd><kbd>N</kbd> | Move to the next display |
| <kbd>⌃</kbd><kbd>⌥</kbd><kbd>Z</kbd> | Undo last move |

### Drag to snap

| While dragging a window | Result |
|---|---|
| Hold <kbd>⇧</kbd> | Show the lanes; release to snap into the one under the pointer |
| Hold <kbd>⇧</kbd> + <kbd>⌘</kbd> | Stretch from where you pressed <kbd>⌘</kbd> to the lane under the pointer |
| Pointer near the top or bottom edge | Snap to the top or bottom half |

## Workspaces for AI coding

A typical setup for working with agents:

1. Open your terminals (one Claude Code session per git worktree, say), your editor and your browser.
2. Press ⌃⌥A with a terminal focused to grid the agents, then place the editor and browser with the lane shortcuts.
3. Open the menu bar icon and choose **Save Current Layout as Workspace…**, then name it, for example *API – agents*.
4. Later, press ⌃⌥⌘1. Lanes launches any of those apps that are closed and puts every window back.

When an app has several windows, each slot gets the window nearest to it, so windows don't swap places on restore.

## Configuration

Common settings are in the menu bar under **Settings** (lanes per display, gaps, drag to snap). Everything else is in `~/.config/lanes/config.json`, which is created on first launch. The comments below are for explanation only; the real file is plain JSON.

```jsonc
{
  "lanes": 0,                        // 0 = auto: 4 on displays wider than 2.1:1, else 2
  "gap": 8,                          // points between windows and around screen edges
  "centerWidths": [0.5, 0.6, 0.4],   // widths cycled by ⌃⌥C
  "dragSnap": true,
  "dragModifier": "shift",           // hold while dragging to show lanes
  "spanModifier": "cmd",             // add to span multiple lanes
  "workspaceModifiers": "ctrl+alt+cmd",
  "hotkeys": {
    "moveLeft": "ctrl+alt+left",
    "agentGrid": "ctrl+alt+a",
    "leftHalf": ""                   // empty string disables a shortcut
  },
  "workspaces": [ /* saved from the menu */ ]
}
```

Hotkeys use `ctrl`, `alt`/`opt`, `shift`, `cmd` plus a key: a letter, a digit, `left` `right` `up` `down`, `return`, `space`, `tab`, `delete`, `escape`, `home`, `end`, `pageup`, `pagedown`, or one of `` - = [ ] ; ' , . / \ ` ``. Any command you leave out keeps its default. After editing the file, choose **Settings → Reload Config**.

<details>
<summary>All command names</summary>

`moveLeft` `moveRight` `grow` `shrink` `up` `down` `lane1`–`lane6` `maximize` `center` `leftHalf` `rightHalf` `leftThird` `centerThird` `rightThird` `leftTwoThirds` `rightTwoThirds` `agentGrid` `tileAll` `nextDisplay` `undo`

</details>

## Troubleshooting

**Shortcuts do nothing.** Check the menu bar icon. If it shows *Grant Accessibility Access…*, turn Lanes off and back on under System Settings → Privacy & Security → Accessibility; this can happen after a rebuild with a different signature. If it lists *Hotkey in use*, another app such as Rectangle, Magnet or Raycast already owns that shortcut, so quit that app or remap the shortcut in Lanes.

**A shortcut works on the MacBook keyboard but not an external one.** Windows-layout keyboards (Logitech and others) often send ⌘ where the label says Alt. Use the key checker in `docs/trainer.html` to see what each key sends, then swap keys for that keyboard only under System Settings → Keyboard → Keyboard Shortcuts → Modifier Keys.

**⌃⌥[ / ⌃⌥] don't work on my layout.** Shortcuts match the physical key position of a US keyboard, so `[` means the key right of P. On layouts like Brazilian ABNT2 or German, remap them to letters in the config.

**A terminal doesn't quite fill its lane.** Some terminals resize in whole character cells, which leaves a few pixels of slack. Lanes still treats the window as being in that lane.

**Stopping Lanes.** **Quit** in the menu keeps it closed until your next login. To remove auto-start completely:

```sh
launchctl bootout gui/$(id -u)/com.gabrielcasemiro.lanes
rm ~/Library/LaunchAgents/com.gabrielcasemiro.lanes.plist
```

## How it works

| File | Responsibility |
|---|---|
| `Sources/Lanes/Geometry.swift` | Lane math: fractional rects ↔ screen frames with even gaps, snapping a free frame to the nearest lanes |
| `Sources/Lanes/Commands.swift` | Every command, the agent-grid layout and the undo history |
| `Sources/Lanes/Window.swift` | Accessibility API wrapper: focused window, window under the pointer, reading and setting frames |
| `Sources/Lanes/Hotkeys.swift` | Global shortcuts via Carbon `RegisterEventHotKey` (no Input Monitoring permission needed) |
| `Sources/Lanes/DragSnap.swift` | Global mouse monitor and the click-through lane overlay |
| `Sources/Lanes/Workspaces.swift` | Saving and restoring layouts, launching apps, nearest-slot matching |
| `Sources/Lanes/Config.swift` | JSON config with defaults merged in |
| `Sources/Lanes/AppDelegate.swift` | Menu bar menu and settings |

Lanes only uses public APIs. It doesn't inject code into other apps, so you don't need to turn off System Integrity Protection. It doesn't use the network either. Its only file is your config at `~/.config/lanes/config.json`.

## Roadmap

- [ ] Auto-place new agent terminal windows into the grid and reflow it
- [ ] Highlight the agent waiting for input (Claude Code notification hook), plus a hotkey to jump to it
- [ ] Restore a workspace automatically when a display connects or the Mac wakes
- [ ] Per-app rules ("Chrome always opens in lane 4")
- [ ] Lane count and custom widths per display (e.g. 30 / 40 / 30)
- [ ] Settings window and a shortcut recorder

## Contributing

Issues and pull requests are welcome; see [CONTRIBUTING.md](CONTRIBUTING.md). For development, `swift build` compiles the app, `scripts/build-app.sh --install` reinstalls it and restarts the launch agent, and `python3 scripts/make-demos.py` regenerates the animations above. Please report security issues privately as described in [SECURITY.md](SECURITY.md).

## License

[MIT](LICENSE) © 2026 Gabriel Casemiro
