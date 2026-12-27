#!/usr/bin/env bash
# package.sh — bundle QRious.app with Qt and make a DMG, signed and notarized
# when the signing variables are set (SIGNING.md, next to this script).
# Run from the project root after `cmake --build build`.
#
# Adapted from qub's packaging/macos/package.sh, without its SQL driver work:
# FreesbeeUI and Mahina are compiled into the binary, so macdeployqt has only
# Qt itself to bring in.
set -euo pipefail

VERSION=$(sed -n 's/^project(.* VERSION \([0-9][0-9.]*\).*/\1/p' CMakeLists.txt | head -1)
APP="build/qrious.app"
DIST="$(pwd)/dist"
DMG_NAME="qrious-${VERSION}-macos.dmg"
STAGE_DIR="$(mktemp -d)/qrious-dmg"

if [ ! -f "$APP/Contents/MacOS/qrious" ]; then
    echo "error: $APP not found; build first (cmake --build build)" >&2
    exit 1
fi
mkdir -p "$DIST" "$STAGE_DIR"

# ── Icon and translations ─────────────────────────────────────────────────────
# Both before signing: the signature seals everything in the bundle.
bash packaging/macos/make-icns.sh assets/icons/qrious-macos.png \
    "$APP/Contents/Resources/qrious.icns"
mkdir -p "$APP/Contents/Resources/translations"
cp build/translations/*.qm "$APP/Contents/Resources/translations/"

# ── macdeployqt ───────────────────────────────────────────────────────────────
# Each -qmldir is scanned for the Qt modules its QML imports: QRious's own
# and FreesbeeUI's and Mahina's sources, which import modules (QtQuick.Effects,
# QtQuick.Shapes, …) that qml/ does not.
QMLDIRS=(-qmldir=qml)
for dir in build/_deps/freesbee-src/ui build/_deps/mahina-src/qml; do
    if [ -d "$dir" ]; then QMLDIRS+=("-qmldir=$dir"); fi
done
macdeployqt "$APP" "${QMLDIRS[@]}" -no-strip

# The window and About icons are SVG: without the plugin they draw nothing.
if [ ! -f "$APP/Contents/PlugIns/imageformats/libqsvg.dylib" ]; then
    echo "error: macdeployqt did not deploy the SVG image plugin" >&2
    exit 1
fi

# ── Start what was just built ─────────────────────────────────────────────────
# The bundle, not the build tree, saves a screenshot offscreen and quits:
# proof that every QML module it imports made it in.
SHOT_DIR="$(mktemp -d)"
if ! QT_QPA_PLATFORM=offscreen FREESBEE_SCREENSHOT="$SHOT_DIR" \
        "$APP/Contents/MacOS/qrious" > "$SHOT_DIR/log" 2>&1 \
        || ! ls "$SHOT_DIR"/*.png > /dev/null 2>&1; then
    echo "error: the bundle did not start:" >&2
    cat "$SHOT_DIR/log" >&2
    exit 1
fi
rm -rf "$SHOT_DIR"
echo "  QRious.app starts from the bundle"

# ── Code-sign ─────────────────────────────────────────────────────────────────
# With DEVELOPER_ID: a Developer ID signature with the hardened runtime (which
# notarization requires) and a secure timestamp (which keeps the signature valid
# after the certificate expires). Without it: ad-hoc, enough to run on the Mac
# that built it and nowhere else.
#
# Signed inside out, not with --deep: a bundle's signature seals what is inside
# it, so each dylib and framework is signed before what contains it.
#
# The signature also matters to QRious in particular: macOS ties the Screen
# Recording permission to it, so an ad-hoc build loses the permission on every
# update and a Developer ID one keeps it.
if [ -n "${DEVELOPER_ID:-}" ]; then
    sign() { codesign --force --timestamp --options runtime --sign "$DEVELOPER_ID" "$@"; }

    echo "Signing with: $DEVELOPER_ID"
    while IFS= read -r -d '' f; do sign "$f"; done < <(
        find "$APP/Contents" -type f \( -name '*.dylib' -o -name '*.so' \) -print0)
    while IFS= read -r -d '' f; do sign "$f"; done < <(
        find "$APP/Contents/Frameworks" -maxdepth 1 -name '*.framework' -print0)
    sign --entitlements packaging/macos/entitlements.plist "$APP"

    codesign --verify --deep --strict --verbose=2 "$APP"
else
    echo "No DEVELOPER_ID: signing ad-hoc."
    codesign --deep --force --sign - "$APP"
fi

# ── DMG ───────────────────────────────────────────────────────────────────────
cp -R "$APP" "$STAGE_DIR/QRious.app"
ln -s /Applications "$STAGE_DIR/Applications"
hdiutil create -volname "QRious $VERSION" -srcfolder "$STAGE_DIR" \
    -ov -format UDZO "$DIST/$DMG_NAME"
rm -rf "$STAGE_DIR"
echo "DMG created: $DIST/$DMG_NAME"

# ── Sign, notarize and staple the DMG ─────────────────────────────────────────
# The DMG is a file of its own and needs its own signature. Notarization sends
# it to Apple, which scans it and issues a ticket; stapling writes the ticket
# into the DMG so a Mac that is offline can still verify it. Without all three
# Gatekeeper blocks the download on other Macs.
if [ -n "${DEVELOPER_ID:-}" ]; then
    codesign --force --timestamp --sign "$DEVELOPER_ID" "$DIST/$DMG_NAME"

    # A keychain profile on a developer's Mac (xcrun notarytool
    # store-credentials), an App Store Connect API key in CI.
    NOTARY_ARGS=()
    if [ -n "${NOTARY_PROFILE:-}" ]; then
        NOTARY_ARGS=(--keychain-profile "$NOTARY_PROFILE")
    elif [ -n "${NOTARY_KEY:-}" ]; then
        NOTARY_ARGS=(--key "$NOTARY_KEY" --key-id "$NOTARY_KEY_ID" --issuer "$NOTARY_ISSUER")
    fi

    if [ ${#NOTARY_ARGS[@]} -gt 0 ]; then
        # Upload once, then poll: `submit --wait` holds one connection open for
        # as long as Apple's queue takes (up to an hour), and a dropped
        # connection fails the job although the submission is still alive.
        SUBMISSION_ID="$(xcrun notarytool submit "$DIST/$DMG_NAME" \
                             "${NOTARY_ARGS[@]}" --no-wait \
                         | sed -n 's/^ *id: *//p' | head -1)"
        if [ -z "$SUBMISSION_ID" ]; then
            echo "error: notarytool accepted no submission." >&2
            exit 1
        fi
        echo "Notarization submission: $SUBMISSION_ID"

        # 120 × 30 s: one hour, inside the job's own timeout.
        NOTARY_STATUS=""
        for _ in $(seq 1 120); do
            sleep 30
            NOTARY_STATUS="$(xcrun notarytool info "$SUBMISSION_ID" \
                                 "${NOTARY_ARGS[@]}" 2>/dev/null \
                             | sed -n 's/^ *status: *//p' | head -1)"
            case "$NOTARY_STATUS" in
                Accepted)          echo "Notarization accepted."; break ;;
                Invalid|Rejected)  break ;;
                "")                echo "  (status unreadable, asking again)" ;;
                *)                 echo "  status: $NOTARY_STATUS" ;;
            esac
        done

        # On a rejection the log is what says which file Apple objected to.
        xcrun notarytool log "$SUBMISSION_ID" "${NOTARY_ARGS[@]}" || true

        if [ "$NOTARY_STATUS" != "Accepted" ]; then
            echo "error: notarization ended as '${NOTARY_STATUS:-unknown}'." >&2
            echo "       Resume with: xcrun notarytool info $SUBMISSION_ID …" >&2
            exit 1
        fi

        for attempt in 1 2 3; do
            if xcrun stapler staple "$DIST/$DMG_NAME"; then break; fi
            if [ "$attempt" = 3 ]; then
                echo "error: could not staple the ticket after three tries." >&2
                exit 1
            fi
            echo "stapler failed (attempt $attempt), trying again in 30 s" >&2
            sleep 30
        done
        xcrun stapler validate "$DIST/$DMG_NAME"
        echo "DMG signed, notarized and stapled."
    else
        echo "warning: signed but NOT notarized (no NOTARY_PROFILE or NOTARY_KEY)." >&2
        echo "         Gatekeeper blocks this DMG on other Macs." >&2
    fi
fi
