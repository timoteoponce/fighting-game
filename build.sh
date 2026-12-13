#!/usr/bin/env bash
# Task runner for PJ's Clash — thin wrappers over the Godot invocations in
# AGENTS.md, so a fresh checkout can be imported, played and verified by name.
#
# Usage: ./build.sh <task> [args...]
#
#   import            build the class cache (REQUIRED after clone / after pulling scripts)
#   run               play the game (starts fullscreen; F11/Alt+Enter toggles)
#   test              headless gameplay tests; exit 0 pass / 1 fail
#   balance           test + ~60 CPU-vs-CPU matches per pairing (slow, no pass/fail)
#   demo              CPU vs CPU
#   screen NAME       jump straight to one screen: splash title select fight setup howto options
#   linux             export the Linux build (wraps build_linux.sh)
#   web               export the web build (wraps build_web.sh)
#   android           export the Android APK (wraps build_android.sh; needs a JDK + Android SDK)
#   install           export Linux and install it for this user under ~/.local (no sudo):
#                     app-menu entry, icon and a `pj-clash` command
#   uninstall         remove that install (settings and controller maps are kept)
#   clean             remove build/ and the .godot/ import cache
#
# Extra args are forwarded after `--` for run/test/balance/demo.
# Override the engine with GODOT=/path/to/godot ./build.sh <task>.
#
# run/demo/screen import on demand when the class cache is missing, so a fresh
# checkout plays with no separate step. test/balance import unconditionally,
# which also refreshes a cache left stale by a pull that added scripts.
set -euo pipefail
cd "$(dirname "$0")"

GODOT="${GODOT:-godot}"

# The class cache (.godot/global_script_class_cache.cfg) is gitignored and every
# cross-file type resolves through it, so a checkout that has never been
# imported dies on the first script with "Identifier not declared" parse errors.
# Play tasks build it on demand.
import_if_needed() {
    if [ ! -f .godot/global_script_class_cache.cfg ]; then
        echo "no .godot class cache — importing first (one-time per checkout)"
        "$GODOT" --headless --path . --import
    fi
}

usage() {
    echo "usage: ./build.sh <import|run|test|balance|demo|screen NAME|linux|web|android|install|uninstall|clean> [args...]"
}

# Per-user install: everything under ~/.local, so no sudo. The binary embeds its
# .pck (export preset `embed_pck=true`), so one file plus the icon is the whole
# game. The icon is a 432px PNG, not a hicolor size, so it lives beside the
# binary and the desktop entry names it by absolute path.
DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
APP_DIR="$DATA_HOME/pj-clash"
BIN_LINK="$HOME/.local/bin/pj-clash"
DESKTOP_FILE="$DATA_HOME/applications/pj-clash.desktop"

do_install() {
    ./build_linux.sh
    echo "installing for $USER into ~/.local ..."
    mkdir -p "$APP_DIR" "$(dirname "$BIN_LINK")" "$(dirname "$DESKTOP_FILE")"
    install -m 755 build/PJsClash/PJsClash.x86_64 "$APP_DIR/PJsClash.x86_64"
    install -m 644 art/icon.png "$APP_DIR/icon.png"
    ln -sf "$APP_DIR/PJsClash.x86_64" "$BIN_LINK"
    cat > "$DESKTOP_FILE" <<DESKTOP
[Desktop Entry]
Type=Application
Name=PJ's Clash
GenericName=Fighting Game
Comment=A 2D fighting game for kids
Exec=$APP_DIR/PJsClash.x86_64
Path=$APP_DIR
Icon=$APP_DIR/icon.png
Terminal=false
Categories=Game;ArcadeGame;
Keywords=fighting;fighter;versus;arcade;
DESKTOP
    if command -v update-desktop-database >/dev/null 2>&1; then
        update-desktop-database -q "$(dirname "$DESKTOP_FILE")" || true
    fi
    echo "installed: start it from the app menu (PJ's Clash) or run: pj-clash"
    echo "optional voice clips and music go in $APP_DIR/voices/ and $APP_DIR/music/"
    case ":$PATH:" in
        *":$HOME/.local/bin:"*) ;;
        *) echo "note: ~/.local/bin is not on your PATH; use the app menu or $APP_DIR/PJsClash.x86_64" ;;
    esac
}

do_uninstall() {
    rm -f "$BIN_LINK" "$DESKTOP_FILE" "$APP_DIR/PJsClash.x86_64" "$APP_DIR/icon.png"
    # Only goes if empty: voices/ and music/ dropped in by hand stay put.
    rmdir "$APP_DIR" 2>/dev/null || true
    echo "uninstalled (settings and controller maps in ~/.local/share/godot/app_userdata are kept)"
}

case "${1:-help}" in
    import)
        "$GODOT" --headless --path . --import
        ;;
    run)
        shift
        import_if_needed
        "$GODOT" --path . -- "$@"
        ;;
    test)
        shift
        "$GODOT" --headless --path . --import
        "$GODOT" --headless --path . -- --test "$@"
        ;;
    balance)
        shift
        "$GODOT" --headless --path . --import
        "$GODOT" --headless --path . -- --test --balance "$@"
        ;;
    demo)
        shift
        import_if_needed
        "$GODOT" --path . -- --demo "$@"
        ;;
    screen)
        import_if_needed
        "$GODOT" --path . -- --screen="${2:?usage: ./build.sh screen NAME}"
        ;;
    linux)
        ./build_linux.sh
        ;;
    web)
        ./build_web.sh
        ;;
    android)
        ./build_android.sh
        ;;
    install)
        do_install
        ;;
    uninstall)
        do_uninstall
        ;;
    clean)
        rm -rf build .godot
        echo "removed build/ and .godot/ — the next run or test re-imports"
        ;;
    *)
        usage
        exit 1
        ;;
esac
