#!/usr/bin/env bash
set -euo pipefail

# Tkinter needs an X11 server (XWayland provides one on GNOME Wayland desktops).
# A terminal without DISPLAY (such as a plain SSH session) cannot open the GUI.
if [[ -z "${DISPLAY:-}" ]]; then
    echo "CASSY Scope requires a graphical desktop (no DISPLAY variable found)." >&2
    echo "Log into the Ubuntu desktop and launch CASSY Scope from Applications/Dock," >&2
    echo "or run cassy-scope from a terminal opened inside that desktop." >&2
    exit 1
fi

export MONO_PATH=/opt/cassy/lib
export MPLBACKEND=TkAgg
export MONO_MWF_USE_XIM=0
export MONO_WINFORMS_XIM_STYLE=disabled
exec /opt/cassy/.venv/bin/python -u /opt/cassy/cassy_gui.py
