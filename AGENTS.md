# Agent Guidelines — TrackpadSteer

## Project Overview

**TrackpadSteer** is a lightweight **World of Warcraft: Forever** (`1.60.1` / `## Interface: 16001`) addon written in **Lua 5.1** that makes playing with a laptop trackpad comfortable via modifier/keybind character steering, camera orbiting, and hands-free toggle mode.

- Primarily tested on **macOS** (keep macOS trackpad and modifier behaviors such as `Cmd+Tab` dropped key-ups in mind).
- Zero external addon library dependencies (`TrackpadSteer/` is self-contained).

## Repository Layout

- `TrackpadSteer/TrackpadSteer.toc` — Addon manifest (`## Interface: 16001`, `SavedVariables: TrackpadSteerDB`).
- `TrackpadSteer/Bindings.xml` — Custom bindings under **Options → Keybindings → AddOns → TrackpadSteer**.
- `TrackpadSteer/TrackpadSteer.lua` — Core addon logic, event/update loop, camera orbit, movement overrides, and `/ts` slash commands.
- `tests/wow_mock.lua` — Lightweight WoW 1.60.1 / Lua 5.1 API mock (enforces combat lockdown and forbidden-frame errors).
- `tests/run_tests.lua` — Unit test suite (`lua5.1 tests/run_tests.lua`).
- `.luacheckrc` — Luacheck config for Lua 5.1 + WoW/addon globals.
- `.github/workflows/ci.yml` — Runs Luacheck, `xmllint`, `.toc` integrity checks, and unit tests on push/PR.
- `.github/workflows/release.yml` — Runs checks/tests, extracts matching release notes from `CHANGELOG.md`, and publishes `TrackpadSteer-<tag>.zip` on GitHub Releases when a `v*` tag is pushed.
- `CHANGELOG.md` — Keep a Changelog release history.
- `LICENSE` — MIT License.
- `README.md` — User documentation and manual installation instructions.

## Required Checklist for Changes

Whenever you modify code or behavior:

1. **Update unit tests:** Add or update tests in `tests/run_tests.lua` (and `tests/wow_mock.lua` if new WoW APIs are used) covering every new feature, edge case, or bug fix.
2. **Update `CHANGELOG.md`:** Add concise entries under `## [Unreleased]` (`Added`, `Changed`, `Fixed`, `Removed`) for all user-visible changes.
3. **Update `README.md`:** Keep features, keybindings, and `/ts` slash commands in sync with `TrackpadSteer.lua`.
4. **Keep `.luacheckrc` accurate:** Register any newly referenced WoW API globals in `read_globals` (and `files["tests/*"].globals` if mocked) or writable addon globals in `globals`. Do not introduce Luacheck warnings.
5. **Verify checks pass:**
   - Local (if tools are installed): `luacheck TrackpadSteer tests`, `xmllint --noout TrackpadSteer/Bindings.xml`, `lua5.1 tests/run_tests.lua`.
   - Always confirm the GitHub Actions **CI** workflow passes after pushing.

## WoW Addon Constraints & Design Invariants

- **Lua 5.1 only:** WoW runs Lua 5.1. Do not use Lua 5.2+ features (no `goto`, bitwise operators, `table.unpack`, etc.).
- **`Bindings.xml` must NOT be listed in `TrackpadSteer.toc`:** WoW loads `Bindings.xml` automatically from the addon root; listing it in `.toc` causes load errors and fails CI.
- **Respect combat lockdown:** `SetOverrideBinding` and `ClearOverrideBindings` are protected during `InCombatLockdown()`. Always guard them, defer updates via `pendingBindingUpdate` + `PLAYER_REGEN_ENABLED`, and avoid `UPDATE_BINDINGS` recursion by tracking the applied override signature.
- **Never mutate saved WoW keybindings:** Do not call `SetBinding` or `SaveBindings`. Use session-only override bindings owned by `TrackpadSteerBindingFrame` so disabling/removing the addon leaves user bindings untouched.
- **Protected camera APIs:** `CameraOrSelectOrMoveStart`/`Stop` are protected and cannot be called from modifier handlers. Camera orbiting must use the unprotected `MoveViewLeft/Right/Up/DownStart/Stop` APIs. Note that `MoveViewLeftStart` orbits the camera counter-clockwise (panning the player's view to the right).
- **Forbidden frames:** Always check `frame.IsForbidden and frame:IsForbidden()` *before* calling `GetName()` or `GetParent()` on frames returned by `GetMouseFoci()` (e.g., instance nameplates).
- **Zero idle CPU:** Keep `OnUpdate` detached (`frame:SetScript("OnUpdate", nil)`) whenever steering, toggle mode, and camera orbit are all inactive.
- **No install scripts in git:** Keep `install.sh` gitignored. Public users should follow the manual installation instructions in `README.md`.
- **SavedVariables compatibility:** Provide defaults in `DEFAULTS` for any new setting and migrate/clean up renamed keys cleanly on `ADDON_LOADED`.

## Cutting a Release

1. Update `## Version:` in `TrackpadSteer/TrackpadSteer.toc` to match `X.Y.Z`.
2. Move entries from `## [Unreleased]` to `## [X.Y.Z] - YYYY-MM-DD` in `CHANGELOG.md` and update the compare/tag links at the bottom.
3. Commit and push to `main`, verify CI is green, then push an annotated tag:
   ```bash
   git tag -a vX.Y.Z -m "Release vX.Y.Z"
   git push origin vX.Y.Z
   ```
   The `Release` workflow will run all checks and publish `TrackpadSteer-vX.Y.Z.zip` automatically.
