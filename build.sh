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
#   install           export for Linux and install for this user into ~/.local:
#                     app-menu entry, icon and a `pjs-clash` command. No sudo.
#   uninstall         remove the user install (settings and controller maps are kept)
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

# Per-user install locations (XDG), the same layout PJ-Racing uses.
DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
APP_DIR="$DATA_HOME/pjs-clash"
BIN_LINK="$HOME/.local/bin/pjs-clash"
DESKTOP_FILE="$DATA_HOME/applications/pjs-clash.desktop"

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

# The Linux export embeds the .pck, so the install is one binary plus the
# launcher icon. The desktop entry points at the icon by absolute path, which
# needs no icon-theme cache.
install_user() {
    ./build_linux.sh
    echo "installing for $USER into ~/.local ..."
    mkdir -p "$APP_DIR" "$(dirname "$BIN_LINK")" "$(dirname "$DESKTOP_FILE")"
    install -m 755 build/PJsClash/PJsClash.x86_64 "$APP_DIR/PJsClash.x86_64"
    install -m 644 art/icon.png "$APP_DIR/icon.png"
    install -m 644 README.md "$APP_DIR/README.md"
    ln -sf "$APP_DIR/PJsClash.x86_64" "$BIN_LINK"
    cat > "$DESKTOP_FILE" <<DESKTOP
[Desktop Entry]
Type=Application
Name=PJ's Clash
GenericName=Fighting Game
Comment=Pick a kid and fight your way up the tower
Exec=$APP_DIR/PJsClash.x86_64
Icon=$APP_DIR/icon.png
Terminal=false
Categories=Game;ActionGame;
Keywords=fighting;arcade;versus;
DESKTOP
    command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database -q "$(dirname "$DESKTOP_FILE")" || true
    echo "installed: start it from the app menu (PJ's Clash) or run: pjs-clash"
    echo "optional voices/, music/ and gamecontrollerdb.txt go in $APP_DIR"
    case ":$PATH:" in
        *":$HOME/.local/bin:"*) ;;
        *) echo "note: ~/.local/bin is not on your PATH; use the app menu or $APP_DIR/PJsClash.x86_64" ;;
    esac
}

uninstall_user() {
    rm -f "$BIN_LINK" "$DESKTOP_FILE" "$APP_DIR/PJsClash.x86_64" "$APP_DIR/icon.png" "$APP_DIR/README.md"
    rmdir "$APP_DIR" 2>/dev/null || echo "kept $APP_DIR (it still holds your voices/, music/ or other files)"
    command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database -q "$(dirname "$DESKTOP_FILE")" || true
    echo "uninstalled (settings and controller mappings are kept)"
}

usage() {
    echo "usage: ./build.sh <import|run|test|balance|demo|screen NAME|linux|web|android|install|uninstall|clean> [args...]"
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
        install_user
        ;;
    uninstall)
        uninstall_user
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
