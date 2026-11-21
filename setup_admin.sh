#!/usr/bin/env bash
# System-wide CASSY Scope installer; normally invoked by install.sh.
set -euo pipefail

if [[ ${EUID} -ne 0 ]]; then
    echo "Run install.sh as your regular desktop user; it invokes this administrator step." >&2
    exit 1
fi

SOURCE_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
INSTALL_DIR=/opt/cassy
APP_DESKTOP=/usr/share/applications/cassy-scope.desktop
BIN_LINK=/usr/local/bin/cassy-scope

for path in cassy_gui.py scope2.py run_scope.sh test_scan_capture.py lib/LD.Api.dll lib/InTheHand.Net.Personal.dll; do
    if [[ ! -f "$SOURCE_DIR/$path" ]]; then
        echo "Missing required source file: $SOURCE_DIR/$path" >&2
        exit 1
    fi
done

echo "[1/7] Installing Ubuntu 26.04 dependencies..."
export DEBIAN_FRONTEND=noninteractive
apt-get update
# On Ubuntu 26.04, mono-runtime alone does not ship the embeddable
# libmonosgen-2.0.so required by pythonnet's clr_loader.get_mono().
# mono-devel supplies it and depends on mono-runtime + mono-libraries.
# Tkinter is from apt, not pip. Do not install libcanberra-gtk-module.
apt-get install -y mono-devel python3-venv python3-pip python3-tk desktop-file-utils

echo "[2/7] Copying application and vendor DLLs..."
# Always rebuild: stale Python 3.12/3.13 or pythonnet 3.0.5 venvs fail on Python 3.14.
rm -rf -- "$INSTALL_DIR"
install -d -m 0755 "$INSTALL_DIR/lib" "$INSTALL_DIR/udev"
install -m 0755 "$SOURCE_DIR/run_scope.sh" "$INSTALL_DIR/run_scope.sh"
install -m 0644 "$SOURCE_DIR/cassy_gui.py" "$SOURCE_DIR/scope2.py" "$SOURCE_DIR/test_scan_capture.py" "$INSTALL_DIR/"
install -m 0644 "$SOURCE_DIR/lib/"*.dll "$INSTALL_DIR/lib/"
if [[ -f "$SOURCE_DIR/icons/cassy-logo.png" ]]; then
    install -m 0644 "$SOURCE_DIR/icons/cassy-logo.png" "$INSTALL_DIR/cassy-logo.png"
    install -D -m 0644 "$SOURCE_DIR/icons/cassy-logo.png" /usr/share/icons/hicolor/256x256/apps/cassy-scope.png
fi

echo "[3/7] Creating a fresh isolated virtual environment..."
python3 -m venv "$INSTALL_DIR/.venv"
"$INSTALL_DIR/.venv/bin/python" -m pip install --upgrade pip
# 3.2.1 supports Ubuntu 26.04's Python 3.14.
"$INSTALL_DIR/.venv/bin/python" -m pip install 'pythonnet==3.2.1' numpy matplotlib scipy

echo "[4/7] Checking imports, Mono runtime, and vendor DLLs (no CASSY hardware needed)..."
MONO_PATH="$INSTALL_DIR/lib" "$INSTALL_DIR/.venv/bin/python" - <<'PYTHON'
import tkinter
import numpy
import matplotlib
import scipy
from pythonnet import set_runtime
from clr_loader import get_mono
set_runtime(get_mono())
import clr
from System.Reflection import Assembly
Assembly.LoadFrom("/opt/cassy/lib/InTheHand.Net.Personal.dll")
Assembly.LoadFrom("/opt/cassy/lib/LD.Api.dll")
from LD.Api import CASSYs
print("PASS: Tkinter, NumPy, Matplotlib, SciPy, pythonnet, Mono and LD.Api load correctly.")
PYTHON

echo "[5/7] Installing USB device rule..."
if [[ -f "$SOURCE_DIR/udev/48-ldusb.rules" ]]; then
    install -m 0644 "$SOURCE_DIR/udev/48-ldusb.rules" /etc/udev/rules.d/48-ldusb.rules
    udevadm control --reload-rules
fi

echo "[6/7] Adding desktop launcher and command..."
ICON_LINE='Icon=utilities-system-monitor'
if [[ -f "$INSTALL_DIR/cassy-logo.png" ]]; then
    ICON_LINE="Icon=$INSTALL_DIR/cassy-logo.png"
fi
cat > "$APP_DESKTOP" <<DESKTOP
[Desktop Entry]
Type=Application
Name=CASSY Scope
Comment=Sensor-CASSY 2 oscilloscope
Exec=/opt/cassy/run_scope.sh
$ICON_LINE
StartupWMClass=CASSY Scope
Terminal=false
Categories=Education;Science;
StartupNotify=true
DESKTOP
chmod 0644 "$APP_DESKTOP"
ln -sfn "$INSTALL_DIR/run_scope.sh" "$BIN_LINK"
update-desktop-database
if command -v gtk-update-icon-cache >/dev/null 2>&1; then
    gtk-update-icon-cache -f /usr/share/icons/hicolor >/dev/null 2>&1 || true
fi

echo "[7/7] Setting read/execute permissions..."
chmod -R a+rX "$INSTALL_DIR"
echo "CASSY Scope installed system-wide. Unplug/replug Sensor-CASSY 2 before use."
