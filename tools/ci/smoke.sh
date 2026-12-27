#!/bin/sh
# Smoke test: verify CLI decoding and start QRious offscreen with
# FREESBEE_SCREENSHOT, failing on QML errors or missing screenshots.
#
#   sh tools/ci/smoke.sh <build-dir> <screenshot-dir>
set -eu

build=${1:-build}
shots=${2:-shots}

# The macOS bundle first, and only a file: macOS ignores case, so
# "$build/qrious" also matches the QML module's "$build/Qrious/" folder.
if [ -f "$build/qrious.app/Contents/MacOS/qrious" ]; then
    bin="$build/qrious.app/Contents/MacOS/qrious"
elif [ -f "$build/qrious" ] && [ -x "$build/qrious" ]; then
    bin="$build/qrious"
else
    echo "FAIL: qrious executable not found in $build"
    exit 1
fi

export QT_QPA_PLATFORM=offscreen
if [ -z "${XDG_RUNTIME_DIR:-}" ]; then
    XDG_RUNTIME_DIR=$(mktemp -d)
    export XDG_RUNTIME_DIR
    chmod 700 "$XDG_RUNTIME_DIR"
fi

run_timed() {
    secs=$1; shift
    if command -v timeout >/dev/null 2>&1; then
        timeout "$secs" "$@"
    elif command -v gtimeout >/dev/null 2>&1; then
        gtimeout "$secs" "$@"
    else
        "$@"
    fi
}

# Lines that mean QML did not load or misbehaved.
errors='\.qml:[0-9]+|ReferenceError|TypeError|Binding loop|Cannot assign|is not a type|failed to load|module .* is not installed'

failed=0

# 1. Version flag
version_out=$(run_timed 15 "$bin" --version 2>&1 || true)
case "$version_out" in
    qrious\ *) echo "ok   version ($version_out)" ;;
    *) echo "FAIL version: unexpected output: $version_out"; failed=1 ;;
esac

# 2. Headless CLI decode against the test fixture
expected="https://github.com/ajunior/qrious"
decoded=$(run_timed 15 "$bin" --stdout tests/fixtures/link.png 2>/dev/null || true)
if [ "$decoded" = "$expected" ]; then
    echo "ok   cli-decode"
else
    echo "FAIL cli-decode: expected '$expected', got '$decoded'"
    failed=1
fi

# 3. Offscreen GUI boot + screenshot gate
run_gui() {
    name=$1; shift
    dir="$shots/$name"
    mkdir -p "$dir"
    log="$dir/output.log"
    # Through env, not "VAR=value run_timed": FreeBSD's sh does not pass an
    # assignment in front of a shell function on to the commands it runs, so
    # the app never saw FREESBEE_SCREENSHOT and ran until the timeout.
    if ! run_timed 60 env FREESBEE_SCREENSHOT="$dir" "$bin" "$@" >"$log" 2>&1; then
        echo "FAIL $name: exited with an error"; cat "$log"; failed=1; return
    fi
    if grep -Eq "$errors" "$log"; then
        echo "FAIL $name: QML errors"; grep -E "$errors" "$log"; failed=1; return
    fi
    if ! ls "$dir"/*.png >/dev/null 2>&1; then
        echo "FAIL $name: no screenshot"; cat "$log"; failed=1; return
    fi
    echo "ok   $name"
}

run_gui ready
run_gui decoded-link tests/fixtures/link.png

exit $failed
