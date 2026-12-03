#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SOURCE_DIR="${SCRIPT_DIR}/TrackpadSteer"
WOW_ADDONS_DIR="${1:-/Applications/World of Warcraft/_forever_/Interface/AddOns}"
TARGET_LINK="${WOW_ADDONS_DIR}/TrackpadSteer"

if [[ ! -d "${WOW_ADDONS_DIR}" ]]; then
    echo "Error: WoW Forever AddOns directory not found at:"
    echo "  ${WOW_ADDONS_DIR}"
    echo "Pass your AddOns directory path as the first argument if WoW is installed elsewhere."
    exit 1
fi

if [[ -L "${TARGET_LINK}" ]]; then
    rm "${TARGET_LINK}"
elif [[ -e "${TARGET_LINK}" ]]; then
    echo "Error: ${TARGET_LINK} already exists and is not a symlink. Remove or move it first."
    exit 1
fi

ln -s "${SOURCE_DIR}" "${TARGET_LINK}"
echo "Linked TrackpadSteer into WoW Forever:"
echo "  ${TARGET_LINK} -> ${SOURCE_DIR}"
echo "Restart WoW (first time) or run /reload in-game to load changes."
