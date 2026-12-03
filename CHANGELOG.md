# Changelog

All notable changes to **TrackpadSteer** will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.2.0] - 2026-12-03

### Added
- **Steer Drag Threshold (default: `6 px`):** Modifier-hold steering now waits for slight trackpad movement (and ignores movement while a mouse button is held) before locking the cursor, so **`Shift+Right-Click` auto-looting corpses** and `Shift+keybinds` work naturally. Configurable via **Options → AddOns → TrackpadSteer → Steer Drag Threshold** or `/ts threshold <0-20>` (`0` for instant).
- **Flip Camera 180° (default: `Option / Alt`, with Tap or Hold modes):** Supports two modes via **Options → AddOns → TrackpadSteer → Flip Camera 180° Mode** or `/ts flipmode [tap|hold]`:
  - **Tap to Flip (default):** Quick-tap and release `Option`/`Alt` to toggle 180° (cancels on clicks or long holds `> 0.35s` so `Alt+Right-Click` looting works).
  - **Hold to Look Behind:** Hold `Option`/`Alt` (or the **Flip Camera 180°** keybind) to look behind your character and automatically snap back forward on release (with `Cmd+Tab` stuck-key recovery).
- **Click-Steady Camera Orbit:** Holding a mouse button while using `Control` camera orbit pauses orbit rotation so `Ctrl+Right-Click` corpse looting never wobbles the camera.
- **Ground-Targeted Spell Protection:** Checks `SpellIsTargeting()` so aiming AoE/ground-targeted abilities (e.g., Blizzard, Volley, grenades) pauses Toggle Mode and is never interrupted by modifier steering or camera actions.
- **Optional Center Dot (`/ts dot`):** Subtle center-screen dot shown only while steering is active (0% idle CPU; configurable in Options or via `/ts dot`, off by default).
- **Reset to Defaults (`/ts reset`):** One-command slash reset and a **Reset to Defaults** button directly inside **Options → AddOns → TrackpadSteer**.
- Custom Warcraft-style addon icon (`Media/Icon.tga`, `## IconTexture:` in `TrackpadSteer.toc`) for the in-game AddOn List.
- Native Blizzard Options panel under **Options → AddOns → TrackpadSteer** (and `/ts options` / `/ts config` shortcut) for configuring all settings with zero idle CPU overhead.
- Optional **Block Default Modifier Shortcuts** setting (`/ts traps` and Options checkbox, off by default) that redirects default WoW shortcuts (`Ctrl+S` mute sound, `Ctrl+M` toggle music, `Ctrl+R` FPS toggle, `Shift+M` zone minimap, and `Alt+Z` hide UI) to their base key action while holding active steer/camera modifiers, without overwriting custom keybinds.
- Option to disable the login/reload startup chat message (`/ts startup` and **Show Startup Chat Message** checkbox in Options).
- MIT `LICENSE` file.

### Changed
- Automated GitHub Releases now pull curated release notes from the matching version section in `CHANGELOG.md` (with automatic fallback to GitHub-generated notes if no section is found).

## [0.1.0] - 2026-12-03

### Added
- **Hold-to-Steer (default: `Shift`):** Hold a configurable modifier key (or bind any regular key under **Options → Keybindings → AddOns → TrackpadSteer**) to steer your character and camera smoothly with a trackpad.
- **Hold-to-Move-Camera (default: `Control`):** Hold a modifier or keybind to orbit the camera around your character without changing character facing, with configurable sensitivity (`/ts camspeed`) and independent horizontal/vertical inversion (`/ts caminvert [x|y]`).
- **Toggle Steering (`/ts toggle` or keybind):** Hands-free steering mode with automatic cursor release when menus, bags, maps, popups, or chat open (`/ts autopause`) and an optional subtle status pill (`/ts indicator`).
- **UI Click Preservation (`/ts uicheck`):** Avoids hijacking `Shift+Click` and `Ctrl+Click` when hovering over chat, bags, vendors, or other UI elements, while still allowing steering over world overlays and nameplates.
- **Jump & Movement Passthrough (`/ts jump`):** Session-only, combat-safe override bindings so jumping (`Shift+Space` / `Ctrl+Space`) and moving backward (`Ctrl+S`) continue working while holding steering/camera modifiers.
- **OS Key-Up Recovery:** Automatically detects and recovers from missed modifier key-up events (such as `Cmd+Tab` on macOS).
- **CI & Automated Releases:** GitHub Actions pipeline with Luacheck linting, XML/`.toc` validation, Lua 5.1 unit tests with a WoW API mock, and automated release zip packaging on version tags.

[Unreleased]: https://github.com/mattous/wow-trackpad-addon/compare/v0.2.0...HEAD
[0.2.0]: https://github.com/mattous/wow-trackpad-addon/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/mattous/wow-trackpad-addon/releases/tag/v0.1.0
