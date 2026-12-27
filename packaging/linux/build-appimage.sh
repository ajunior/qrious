#!/usr/bin/env bash
# build-appimage.sh — a self-contained QRious AppImage, from the build in
# ./build. Run from the project root with Qt's qmake on PATH.
#
# Adapted from qub's packaging/linux/build-appimage.sh. Screen capture still
# uses what the desktop provides (grim on wlroots compositors, the portal on
# GNOME and KDE, X11 directly), so none of it is bundled.
set -euo pipefail

VERSION=$(sed -n 's/^project(.* VERSION \([0-9][0-9.]*\).*/\1/p' CMakeLists.txt | head -1)
APPDIR="$(pwd)/AppDir"
DIST="$(pwd)/dist"
TOOLS="$(mktemp -d)"
mkdir -p "$DIST"

# ── Tools ─────────────────────────────────────────────────────────────────────
curl -fsSL -o "$TOOLS/linuxdeploy" \
    https://github.com/linuxdeploy/linuxdeploy/releases/download/continuous/linuxdeploy-x86_64.AppImage
curl -fsSL -o "$TOOLS/linuxdeploy-plugin-qt" \
    https://github.com/linuxdeploy/linuxdeploy-plugin-qt/releases/download/continuous/linuxdeploy-plugin-qt-x86_64.AppImage
chmod +x "$TOOLS"/linuxdeploy*
export PATH="$TOOLS:$PATH"
# linuxdeploy is an AppImage itself: run it unpacked, so the machine needs no
# FUSE (ubuntu-24.04 runners ship without libfuse2).
export APPIMAGE_EXTRACT_AND_RUN=1

# ── Stage ─────────────────────────────────────────────────────────────────────
rm -rf "$APPDIR"
install -Dm755 build/qrious "$APPDIR/usr/bin/qrious"
install -Dm644 qrious.desktop "$APPDIR/usr/share/applications/qrious.desktop"
install -Dm644 assets/icons/qrious.svg "$APPDIR/usr/share/icons/hicolor/scalable/apps/qrious.svg"

# ── QML modules ───────────────────────────────────────────────────────────────
# linuxdeploy's Qt plugin deploys QML modules only when QML_SOURCES_PATHS is
# set, and then silently none at all if it is wrong: the AppImage dies on its
# first import. FreesbeeUI's and Mahina's sources are scanned too, for the Qt
# modules they import and qml/ does not.
QML_PATHS="$(pwd)/qml"
for dir in "$(pwd)/build/_deps/freesbee-src/ui" "$(pwd)/build/_deps/mahina-src/qml"; do
    if [ -d "$dir" ]; then QML_PATHS="$QML_PATHS:$dir"; fi
done
export QML_SOURCES_PATHS="$QML_PATHS"
# The offscreen platform, for the check below; 60 KB.
export EXTRA_PLATFORM_PLUGINS="libqoffscreen.so"
# The SVG plugin draws the window and About icons.
export EXTRA_QT_MODULES="svg"

export QMAKE="$(command -v qmake)"
# The runner's strip may not read every library it copies (newer ELF sections).
export NO_STRIP=1
linuxdeploy --appdir "$APPDIR" --plugin qt

# The translations after the Qt step, which would otherwise try to link every
# .qm it finds into a usr/translations/ it never makes. QRious finds its own
# under share/qrious/, FreesbeeUI its under share/freesbee/, both relative to
# usr/bin.
install -Dm644 build/translations/qrious_pt_BR.qm "$APPDIR/usr/share/qrious/translations/qrious_pt_BR.qm"
install -Dm644 build/translations/freesbee_pt_BR.qm "$APPDIR/usr/share/freesbee/translations/freesbee_pt_BR.qm"

export OUTPUT="$DIST/qrious-${VERSION}-x86_64.AppImage"
linuxdeploy --appdir "$APPDIR" --output appimage

if ! find "$APPDIR" -name 'libqsvg.so' | grep -q .; then
    echo "error: the SVG image plugin is not in the AppImage" >&2
    exit 1
fi

# ── Start what was just built ─────────────────────────────────────────────────
# The AppImage, not the build tree, in an empty profile, saves a screenshot
# offscreen and quits: proof that every QML module it imports made it in.
# APPIMAGE_EXTRACT_AND_RUN avoids FUSE, which a container may not offer.
SMOKE="$(mktemp -d)"
mkdir -p "$SMOKE"/{data,config,cache,run,shot}
chmod 700 "$SMOKE/run"
if ! APPIMAGE_EXTRACT_AND_RUN=1 \
        XDG_DATA_HOME="$SMOKE/data" XDG_CONFIG_HOME="$SMOKE/config" \
        XDG_CACHE_HOME="$SMOKE/cache" XDG_RUNTIME_DIR="$SMOKE/run" \
        QT_QPA_PLATFORM=offscreen FREESBEE_SCREENSHOT="$SMOKE/shot" \
        timeout 60 "$OUTPUT" > "$SMOKE/log" 2>&1 \
        || ! ls "$SMOKE/shot"/*.png > /dev/null 2>&1; then
    echo "error: the AppImage did not start:" >&2
    cat "$SMOKE/log" >&2
    exit 1
fi
rm -rf "$SMOKE" "$TOOLS"
echo "AppImage created and started: $OUTPUT"
