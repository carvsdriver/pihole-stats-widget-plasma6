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

# 3. Clear Plasma and QML caches (including compiled QML bytecode)
echo "Clearing Plasma caches..."
rm -rf ~/.cache/plasma* || true
rm -rf ~/.cache/kioexec || true
rm -rf ~/.cache/qmlcache/ || true

# 4. Remove widget-specific configuration/state
echo "Clearing widget settings..."
rm -f ~/.config/pihole-widget-kde* || true
rm -rf ~/.local/share/kded5/pihole-widget-kde* || true

# 5. Install fresh copy
echo "Installing plasmoid..."
kpackagetool6 --type Plasma/Applet --install .

# 5a. Update icon cache so the bundled icon is found
kbuildsycoca6 --noincremental 2>/dev/null || true

# 6. Restart plasmashell
echo "Restarting plasmashell..."
kquitapp6 plasmashell || true
plasmashell --replace &>/dev/null &

VERSION=$(grep -oP '"Version":\s*"\K[^"]+' metadata.json)
echo "Creating deployable package (v${VERSION})..."
mkdir -p releases
PACKAGE="releases/pihole-widget-kde-${VERSION}.plasmoid"
rm -f "$PACKAGE"

if command -v zip >/dev/null 2>&1; then
    zip -r "$PACKAGE" metadata.json contents/
else
    # zip isn't always available (e.g. not installed by default on Arch); fall
    # back to Python's zipfile module, which produces an equivalent archive.
    echo "zip not found, falling back to Python's zipfile module..."
    python3 -c "
import zipfile, os, sys

package = sys.argv[1]
with zipfile.ZipFile(package, 'w', zipfile.ZIP_DEFLATED) as zf:
    zf.write('metadata.json')
    for root, dirs, files in os.walk('contents'):
        for f in files:
            zf.write(os.path.join(root, f))
" "$PACKAGE"
fi

# Published alongside the package so the in-widget updater (contents/code/Updater.js)
# can verify the download before installing it.
sha256sum "$PACKAGE" | cut -d' ' -f1 > "${PACKAGE}.sha256"

echo "=== Done ==="