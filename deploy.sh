#!/usr/bin/env bash

set -e

PLUGIN_ID="pihole-widget-kde"
LOCAL_DIR="$HOME/.local/share/plasma/plasmoids/$PLUGIN_ID"
SYSTEM_DIR="/usr/share/plasma/plasmoids/$PLUGIN_ID"

echo "=== Installing $PLUGIN_ID ==="

# 1. Remove user-local install
if [ -d "$LOCAL_DIR" ]; then
    echo "Removing local install..."
    rm -rf "$LOCAL_DIR"
else
    echo "No local install found."
fi

# 2. Remove system-wide install (if any)
if [ -d "$SYSTEM_DIR" ]; then
    echo "Removing system-wide install (sudo required)..."
    sudo rm -rf "$SYSTEM_DIR"
else
    echo "No system-wide install found."
fi

# 3. Clear Plasma caches
echo "Clearing Plasma caches..."
rm -rf ~/.cache/plasma* || true
rm -rf ~/.cache/kioexec || true

# 4. Install fresh copy
echo "Installing plasmoid..."
kpackagetool6 --type Plasma/Applet --install .

# 5. Restart plasmashell
echo "Restarting plasmashell..."
kquitapp6 plasmashell || true
plasmashell --replace &>/dev/null &

echo "Creating deployable package..."
zip -r pihole-widget-kde.plasmoid metadata.json icon.png contents/

echo "=== Done ==="