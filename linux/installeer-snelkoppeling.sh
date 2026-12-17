#!/bin/bash
# Zet Sucking Simone in het menu (en op het bureaublad) met het eigen icoon.
set -e
DIR="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
chmod +x "$DIR/start-sucking-simone.sh" "$DIR/suckingsimone.py" "$DIR/ss_core.py"

# Benodigde onderdelen (staan standaard op Linux Mint)
if ! python3 -c "import gi; gi.require_version('Gtk','3.0'); from gi.repository import Gtk; import cairo" 2>/dev/null; then
    echo "GTK voor Python ontbreekt / GTK for Python is missing: sudo apt install python3-gi python3-gi-cairo gir1.2-gtk-3.0"
    sudo apt-get install -y python3-gi python3-gi-cairo gir1.2-gtk-3.0
fi

APPS="$HOME/.local/share/applications"
mkdir -p "$APPS"
cat > "$APPS/suckingsimone.desktop" <<DESK
[Desktop Entry]
Type=Application
Name=Sucking Simone
Comment=Sucks away all your junk - a bloat-free system cleaner
Comment[nl]=Zuigt al je rommel weg - opschonen zonder poespas
Exec="$DIR/start-sucking-simone.sh"
Icon=$DIR/SuckingSimone.png
Terminal=false
Categories=System;Utility;
Keywords=opschonen;cleaner;cache;rommel;
StartupWMClass=suckingsimone
DESK
chmod +x "$APPS/suckingsimone.desktop"
update-desktop-database "$APPS" 2>/dev/null || true

DESKTOP="$(xdg-user-dir DESKTOP 2>/dev/null || echo "$HOME/Desktop")"
if [ -d "$DESKTOP" ] && [ "$DESKTOP" != "$HOME" ]; then
    cp "$APPS/suckingsimone.desktop" "$DESKTOP/"
    chmod +x "$DESKTOP/suckingsimone.desktop"
    gio set "$DESKTOP/suckingsimone.desktop" metadata::trusted true 2>/dev/null || true
fi
echo "Klaar! Sucking Simone staat nu in het menu en op je bureaublad."
echo "Done! Sucking Simone is now in your menu and on your desktop."
