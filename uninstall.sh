#!/usr/bin/env bash
# Sudoku uninstall script -- removes what ./install.sh put in place.
#
# Usage:  ./uninstall.sh                  # remove the ~/.local install
#         ./uninstall.sh --system         # remove the /usr/local install (sudo)
#         ./uninstall.sh --purge          # also delete your stats, skins, logs
#                                         #   (~/.local/share/sudoku)
# Flags combine: ./uninstall.sh --system --purge
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

PREFIX="$HOME/.local"
SUDO=""
PURGE=0
for arg in "$@"; do
    case "$arg" in
        --system)  PREFIX="/usr/local"; SUDO="sudo" ;;
        --purge)   PURGE=1 ;;
        -h|--help) sed -n '2,8p' "$0"; exit 0 ;;
        *)         echo "Unknown option: $arg (try --help)" >&2; exit 1 ;;
    esac
done

APP_ID="$(sed -n 's/^set(SUDOKU_APP_ID "\(.*\)")/\1/p' CMakeLists.txt)"
[[ -n "$APP_ID" ]] || { echo "Could not read SUDOKU_APP_ID from CMakeLists.txt" >&2; exit 1; }

DATA="$PREFIX/share"
HICOLOR="$DATA/icons/hicolor"

FILES=(
    "$PREFIX/bin/sudoku"
    "$DATA/applications/$APP_ID.desktop"
    "$HICOLOR/scalable/apps/$APP_ID.svg"
    "$DATA/metainfo/$APP_ID.metainfo.xml"
)

echo "== Removing Sudoku ($APP_ID) from $PREFIX"
for f in "${FILES[@]}"; do
    if [[ -e "$f" ]]; then
        $SUDO rm -f "$f" && echo "  removed  $f"
    else
        echo "  absent   $f"
    fi
done

# ── Refresh caches ────────────────────────────────────────────────────────────
# index.theme is left in place: other user-installed apps may rely on it.
if [[ -d "$HICOLOR" ]]; then
    if command -v gtk4-update-icon-cache &>/dev/null; then
        $SUDO gtk4-update-icon-cache -q -f -t "$HICOLOR" || true
    elif command -v gtk-update-icon-cache &>/dev/null; then
        $SUDO gtk-update-icon-cache -q -f -t "$HICOLOR" || true
    fi
fi
if [[ -d "$DATA/applications" ]] && command -v update-desktop-database &>/dev/null; then
    $SUDO update-desktop-database -q "$DATA/applications" || true
fi

# ── User data (per-user, always under the invoking user's home) ──────────────
USER_DATA="${XDG_DATA_HOME:-$HOME/.local/share}/sudoku"
if (( PURGE )); then
    if [[ -d "$USER_DATA" ]]; then
        rm -rf "$USER_DATA" && echo "  purged   $USER_DATA"
    fi
elif [[ -d "$USER_DATA" ]]; then
    echo ""
    echo "Kept your stats/skins/logs in $USER_DATA (use --purge to remove)."
fi

echo ""
echo "Done. The Release build dir ./build-release is untouched; delete it if you like."
