#!/usr/bin/env bash
# Link the mevkh theme into this Ghost checkout for local development.
#
# The theme lives in the private sithamet/mevkh_com repo, at mevkh-theme/.
# Expected folder layout (the default when you clone mevkh_com):
#   mevkh_com/            ← private repo (docs, ops, theme)
#   mevkh_com/ghost/      ← this repo, sithamet/Ghost on branch mevkh
#   mevkh_com/mevkh-theme ← the theme
# Ghost loads themes from ghost/content/themes/, which git ignores, so a
# symlink there is enough. Run once after cloning; it is safe to re-run.
set -euo pipefail

GHOST_REPO=$(cd "$(dirname "$0")/../.." && pwd)
THEME_SRC=${1:-$(cd "$GHOST_REPO/.." && pwd)/mevkh-theme}
LINK="$GHOST_REPO/ghost/content/themes/mevkh-theme"

[ -f "$THEME_SRC/package.json" ] || { echo "No theme at $THEME_SRC (pass the path as the first argument)" >&2; exit 1; }
mkdir -p "$(dirname "$LINK")"
ln -sfn "$THEME_SRC" "$LINK"
echo "Linked $LINK -> $THEME_SRC"
