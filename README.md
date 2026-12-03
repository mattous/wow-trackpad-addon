# TrackpadSteer

[![CI](https://github.com/mattous/wow-trackpad-addon/actions/workflows/ci.yml/badge.svg)](https://github.com/mattous/wow-trackpad-addon/actions/workflows/ci.yml)

A lightweight **World of Warcraft: Forever** (`1.60.1` / Interface `16001`) addon that makes steering your character and orbiting the camera with a laptop trackpad comfortable—without holding down a trackpad click.

> **Platform note:** This addon has only been tested on **macOS**. It uses standard WoW Lua APIs so it may also work on Windows, but it has not been verified there.

## Features

- **Hold-to-Steer (default: `Shift`)**: Hold `Shift` (configurable to Left/Right Shift, Option/Alt, Control, or any regular key via WoW's Keybindings menu) and glide your finger on the trackpad to turn your character and camera. Uses a subtle 6 px drag threshold so **`Shift+Right-Click` corpse looting** and `Shift+keybinds` continue working without cursor hijacking.
- **Hold-to-Move-Camera (default: `Control`)**: Hold `Control` (also configurable or bindable to any key) and glide on the trackpad to orbit the camera around your character without changing which way your character is facing. Automatically pauses while a mouse button is held so `Ctrl+Right-Click` looting stays steady.
- **Flip Camera 180° (default: `Option / Alt`)**: Supports both **Tap to Flip** (quick-tap toggles 180° while cancelling on clicks/long holds so `Alt+Right-Click` looting keeps working) and **Hold to Look Behind** (hold to look behind your character, release to snap back forward). Configurable via Options, `/ts flipmode [tap|hold]`, or a custom keybind.
- **Toggle Steering**: Tap a bound key (or run `/ts toggle`) to stay in trackpad steering mode hands-free.
- **Smart Auto-Pause (Toggle Mode)**: Automatically releases your cursor when you open menus, maps, bags, vendors, popups, or chat, and resumes steering as soon as you close them.
- **UI Click Preservation**: Automatically skips activating modifier steering/orbit when your cursor is hovering over UI elements (chat, bags, quest log, vendors, etc.), so `Shift+Click` links/stack-splitting and `Ctrl+Click` previews keep working normally.
- **Jump Passthrough & Optional Modifier Shortcut Blocking**: Keeps `Jump` (e.g. `Shift+Space`) working while holding modifiers, and includes an opt-in setting (`/ts traps`, off by default) to prevent default WoW shortcuts (`Ctrl+S` mute sound, `Ctrl+M` toggle music, `Ctrl+R` FPS, `Shift+M` zone minimap, `Alt+Z` hide UI) from misfiring—without permanently changing your WoW keybindings or overwriting custom binds.
- **Safety Recovery**: Automatically recovers if the OS swallows a key-up event (for example, `Cmd+Tab` while holding a modifier).

## Manual Installation

1. Download this repository (click **Code → Download ZIP** on GitHub and unzip it, or clone it).
2. Copy the `TrackpadSteer` folder directly into your WoW Forever `AddOns` directory:
   - **macOS:** `/Applications/World of Warcraft/_forever_/Interface/AddOns/`
   - **Windows:** `C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\`
3. Make sure the folder structure looks like this (not nested inside an extra folder):
   ```text
   _forever_/Interface/AddOns/TrackpadSteer/
   ├── Bindings.xml
   ├── Media/
   │   └── Icon.tga
   ├── TrackpadSteer.lua
   └── TrackpadSteer.toc
   ```
4. Restart World of Warcraft: Forever, click **AddOns** on the character select screen, and confirm **TrackpadSteer** is enabled.

## Usage

### Options Menu
Open **Options → AddOns → TrackpadSteer** (or run `/ts options`) to configure all settings via WoW's native settings UI—including steer/camera hold modifiers, camera orbit speed, axis inversion, jump passthrough, UI click preservation, auto-pause, and the toggle indicator.

### Keybindings
Open **Options → Keybindings → AddOns → TrackpadSteer** to bind:
- **Hold to Steer** — any regular key (useful if you'd rather not use a modifier key)
- **Toggle Steering** — tap to switch steering on/off
- **Hold to Move Camera** — any regular key to orbit the camera without turning your character
- **Flip Camera 180°** — any regular key to instantly flip the camera 180°

### Slash Commands
- `/ts` — Show current settings and command list
- `/ts options` — Open the **Options → AddOns → TrackpadSteer** settings panel (alias: `/ts config`)
- `/ts toggle` — Toggle steering on/off
- `/ts key <key>` — Change steer hold modifier (`shift`, `lshift`, `rshift`, `alt`, `lalt`, `ralt`, `ctrl`, `lctrl`, `rctrl`, `none`)
- `/ts threshold <0-20>` — Set cursor movement (in px) before modifier steering engages (`0` = instant, default: `6`; preserves `Shift+Right-Click` looting)
- `/ts camkey <key>` — Change camera orbit hold modifier (same options, default: `ctrl`)
- `/ts flipkey <key>` — Change 180° camera flip modifier (same options, default: `alt`)
- `/ts flipmode [tap|hold]` — Switch 180° flip between `tap` (toggle) and `hold` (look behind while held, flip back on release)
- `/ts flip` — Flip the camera 180° immediately
- `/ts camspeed <0.2-5.0>` — Adjust camera orbit sensitivity (default: `1.0`)
- `/ts caminvert [x|y]` — Invert camera orbit left/right (`x`) or up/down (`y`)
- `/ts jump` — Toggle allowing Jump while holding modifiers (default: on)
- `/ts traps` — Toggle blocking default WoW modifier shortcuts (`Ctrl+S`, `Ctrl+M`, `Ctrl+R`, `Shift+M`, `Alt+Z`) (default: off)
- `/ts uicheck` — Toggle preserving Shift/Ctrl-clicks when hovering UI elements (default: on)
- `/ts autopause` — Toggle auto-pausing Toggle Mode when menus/bags/chat open
- `/ts indicator` — Toggle the on-screen `STEER: ON` / `STEER: PAUSED` badge
- `/ts dot` — Toggle the subtle center dot while steering (default: off)
- `/ts startup` — Toggle the startup chat message on login/reload (default: on)
- `/ts reset` — Reset all settings back to defaults (also available as a button in **Options → AddOns → TrackpadSteer**)
- `/ts enable` / `/ts disable` — Enable or disable the addon

## Development & CI

GitHub Actions runs automatically on every push and pull request:
- **Luacheck** (`.luacheckrc`, Lua 5.1 + WoW globals)
- **XML & `.toc` validation** (`xmllint` + file existence checks)
- **Unit tests** (`lua5.1 tests/run_tests.lua` using a lightweight mocked WoW API)

Pushing a version tag (e.g. `git tag v0.2.0 && git push origin v0.2.0`) runs the full test suite and publishes a clean `TrackpadSteer-v0.2.0.zip` on GitHub Releases using the matching section of [CHANGELOG.md](CHANGELOG.md).

## License

Licensed under the [MIT License](LICENSE).
