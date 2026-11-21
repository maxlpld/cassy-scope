#!/usr/bin/env bash
# Uninstall app system-wide without removing measured data or shared system packages.
set -euo pipefail

if [[ ${EUID} -eq 0 ]]; then
    echo "Run: bash uninstall.sh (NOT sudo bash uninstall.sh), so Dock unpinning applies to your user." >&2
    exit 1
fi

# GNOME Dock favorites are stored separately for every user.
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
    MODE = "uninstall"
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

echo "[1/3] Removing CASSY Scope application, CLI and launcher..."
sudo rm -rf -- /opt/cassy
sudo rm -f -- /usr/share/applications/cassy-scope.desktop /usr/local/bin/cassy-scope
sudo rm -f -- /usr/share/icons/hicolor/256x256/apps/cassy-scope.png
sudo update-desktop-database

echo "[2/3] Removing only the CASSY-specific udev rule..."
sudo rm -f -- /etc/udev/rules.d/48-ldusb.rules
sudo udevadm control --reload-rules

echo "[3/3] Refreshing icon cache..."
if command -v gtk-update-icon-cache >/dev/null 2>&1; then
    sudo gtk-update-icon-cache -f /usr/share/icons/hicolor >/dev/null 2>&1 || true
fi
echo "Uninstalled CASSY Scope. Your ~/CASSY data and shared apt packages were kept."
