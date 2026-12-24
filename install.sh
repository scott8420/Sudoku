#!/usr/bin/env bash
# Sudoku install script -- native (non-Flatpak) install.
#
# Usage:  ./install.sh            # user install into ~/.local (no root)
#   ./install.sh --release   the same: this always builds a release
#         ./install.sh --system   # system install into /usr/local (sudo)
#
# Builds a Release copy in ./build-release (your Debug ./build is left alone),
# installs the binary, .desktop launcher, app icon, and AppStream metainfo,
# then refreshes the icon cache and desktop database so the app grid sees it.
# Undo with ./uninstall.sh (same flag).
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

# This always builds a release; --release is accepted so every app's installer
# takes the same option.
rel_args=()
for a in "$@"; do if [ "$a" != --release ]; then rel_args+=("$a"); fi; done
set -- ${rel_args[@]+"${rel_args[@]}"}

# A build-release/ made in another folder (the project moved) makes CMake refuse.
# It is only a build folder: start it fresh.
if [ -f build-release/CMakeCache.txt ]; then
    was="$(sed -n 's/^CMAKE_HOME_DIRECTORY:INTERNAL=//p' build-release/CMakeCache.txt)"
    if [ "$(realpath -m "$was")" != "$(realpath .)" ]; then
        echo "build-release/ was made for $was -- starting it fresh"
        rm -rf build-release
    fi
fi

PREFIX="$HOME/.local"
SUDO=""
case "${1:-}" in
    "")        ;;
    --system)  PREFIX="/usr/local"; SUDO="sudo" ;;
    -h|--help) sed -n '2,11p' "$0"; exit 0 ;;
    *)         echo "Unknown option: $1 (try --help)" >&2; exit 1 ;;
esac

# App ID has one source: CMakeLists.txt.
APP_ID="$(sed -n 's/^set(SUDOKU_APP_ID "\(.*\)")/\1/p' CMakeLists.txt)"
[[ -n "$APP_ID" ]] || { echo "Could not read SUDOKU_APP_ID from CMakeLists.txt" >&2; exit 1; }

BUILD_DIR="build-release"
DATA="$PREFIX/share"
HICOLOR="$DATA/icons/hicolor"

echo "== Sudoku ($APP_ID) -> $PREFIX"

# ── Build ─────────────────────────────────────────────────────────────────────
cmake -B "$BUILD_DIR" -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX="$PREFIX"
cmake --build "$BUILD_DIR" -- -j"$(nproc)"

# ── Install ───────────────────────────────────────────────────────────────────
$SUDO cmake --install "$BUILD_DIR" --prefix "$PREFIX"
# The launcher runs the program by its full path: GNOME hides a launcher whose
# program isn't on the desktop's own PATH, and that often lacks ~/.local/bin.
$SUDO sed -i "s|^Exec=.*|Exec=$PREFIX/bin/sudoku|" "$DATA/applications/$APP_ID.desktop"

# ── Refresh caches ────────────────────────────────────────────────────────────
# A user hicolor dir usually has no index.theme; gtk4-update-icon-cache refuses
# to build a cache without one. Borrow the system copy if it's missing.
if [[ ! -f "$HICOLOR/index.theme" && -f /usr/share/icons/hicolor/index.theme ]]; then
    $SUDO cp /usr/share/icons/hicolor/index.theme "$HICOLOR/"
fi
if command -v gtk4-update-icon-cache &>/dev/null; then
    $SUDO gtk4-update-icon-cache -q -f -t "$HICOLOR" || true
elif command -v gtk-update-icon-cache &>/dev/null; then
    $SUDO gtk-update-icon-cache -q -f -t "$HICOLOR" || true
fi
if command -v update-desktop-database &>/dev/null; then
    $SUDO update-desktop-database -q "$DATA/applications" || true
fi

# ── Report ────────────────────────────────────────────────────────────────────
echo ""
echo "Installed:"
echo "  $PREFIX/bin/sudoku"
echo "  $DATA/applications/$APP_ID.desktop"
echo "  $HICOLOR/scalable/apps/$APP_ID.svg"
echo "  $DATA/metainfo/$APP_ID.metainfo.xml"

case ":$PATH:" in
    *":$PREFIX/bin:"*) ;;
    *) echo ""
       echo "Note: $PREFIX/bin is not on your PATH. The app grid works regardless;"
       echo "      add it in ~/.bashrc to type 'sudoku' in a terminal." ;;
esac
echo ""
echo "If the icon doesn't show in the app grid yet, log out and back in."
