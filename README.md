# TrackpadSteer

A lightweight **World of Warcraft: Forever** (`1.60.1` / Interface `16001`) addon that makes steering your character with a laptop trackpad comfortable—without holding down a trackpad click.

## Features

- **Hold-to-Steer (default: `Shift`)**: Hold `Shift` (configurable to Left/Right Shift, Option/Alt, Control, or any regular key via WoW's Keybindings menu) and glide your finger on the trackpad to turn your character and camera.
- **Hold-to-Move-Camera (default: `Control`)**: Hold `Control` (also configurable or bindable to any key) and glide on the trackpad to orbit the camera around your character without changing which way your character is facing.
- **Toggle Steering**: Tap a bound key (or run `/ts toggle`) to stay in trackpad steering mode hands-free.
- **Smart Auto-Pause (Toggle Mode)**: Automatically releases your cursor when you open menus, maps, bags, vendors, popups, or chat, and resumes steering as soon as you close them.
- **Safety Recovery**: Automatically recovers if macOS swallows a key-up event (for example, `Cmd+Tab` while holding a modifier).

## Install

Run the install script to symlink the addon into your WoW Forever `AddOns` folder:

```bash
chmod +x install.sh
./install.sh
```

Then restart WoW Forever (the first time a new addon folder is added) and verify **TrackpadSteer** is checked in the character select AddOns list. After that, any edits take effect immediately with `/reload` in-game.

## Usage

### Keybindings
Open **Options → Keybindings → AddOns → TrackpadSteer** to bind:
- **Hold to Steer** — any regular key (useful if you'd rather not use a modifier key)
- **Toggle Steering** — tap to switch steering on/off
- **Hold to Move Camera** — any regular key to orbit the camera without turning your character

### Slash Commands
- `/ts` — Show current settings and command list
- `/ts toggle` — Toggle steering on/off
- `/ts key <key>` — Change steer hold modifier (`shift`, `lshift`, `rshift`, `alt`, `lalt`, `ralt`, `ctrl`, `lctrl`, `rctrl`, `none`)
- `/ts camkey <key>` — Change camera orbit hold modifier (same options, default: `ctrl`)
- `/ts camspeed <0.2-5.0>` — Adjust camera orbit sensitivity (default: `1.0`)
- `/ts caminvert [x|y]` — Invert camera orbit left/right (`x`) or up/down (`y`)
- `/ts jump` — Toggle allowing Jump while holding modifiers (default: on)
- `/ts autopause` — Toggle auto-pausing Toggle Mode when menus/bags/chat open
- `/ts indicator` — Toggle the on-screen `STEER: ON` / `STEER: PAUSED` badge
- `/ts enable` / `/ts disable` — Enable or disable the addon
