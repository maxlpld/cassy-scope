#!/usr/bin/env bash
# Run as the logged-in desktop user (without sudo).
set -euo pipefail

if [[ ${EUID} -eq 0 ]]; then
    echo "Run: bash install.sh (NOT sudo bash install.sh), so Dock pinning applies to your user." >&2
    exit 1
fi
SOURCE_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
sudo bash "$SOURCE_DIR/setup_admin.sh"

# GNOME favorites are per-user; never run gsettings as root.
if command -v gsettings >/dev/null 2>&1; then
    python3 - <<'PYTHON'
import ast
import os
import subprocess

desktop = "cassy-scope.desktop"
try:
    if not (os.environ.get("DISPLAY") or os.environ.get("WAYLAND_DISPLAY")):
        raise RuntimeError("not in a graphical desktop session")
    raw = subprocess.check_output(
        ["gsettings", "get", "org.gnome.shell", "favorite-apps"],
        text=True, stderr=subprocess.DEVNULL
    ).strip()
    favorites = ast.literal_eval(raw.removeprefix("@as "))
    if not isinstance(favorites, list):
        raise ValueError("Unexpected GNOME favorites format")
    MODE = "install"
    if MODE == "install" and desktop not in favorites:
        favorites.append(desktop)
    elif MODE == "uninstall":
        favorites = [item for item in favorites if item != desktop]
    subprocess.run(
        ["gsettings", "set", "org.gnome.shell", "favorite-apps", str(favorites)],
        check=True, stderr=subprocess.DEVNULL
    )
    print("GNOME Dock favorites updated for the current user.")
except (OSError, ValueError, SyntaxError, RuntimeError, subprocess.CalledProcessError) as error:
    print(f"Dock pinning skipped ({error}). The app remains available in Applications.")
PYTHON
fi

echo "Open CASSY Scope from Applications or run: cassy-scope"
