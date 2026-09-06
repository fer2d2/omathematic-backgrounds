#!/bin/bash
# Sets the animated wallpaper up on this machine: the one package it needs,
# the two commands on PATH, the theme hook, a still frame for every theme,
# and the wallpaper selected. Idempotent: it can be run again.
#
# The plugin itself -- the background service and the bar widget -- is not
# installed here. This repository IS the plugin, so both arrive with
# `omarchy plugin add`; this script is what the panel's "Set up" button
# runs, from the checkout that command made.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# Never leave __pycache__ in the checkout: when the checkout is the plugin
# directory, the shell reloads the plugin for every file that appears in it.
export PYTHONDONTWRITEBYTECODE=1
PLUGIN_ID="io.github.fer2d2.omathematic-backgrounds"
PLUGIN_DIR="$HOME/.config/omarchy/plugins/$PLUGIN_ID"
BIN="$HOME/.local/bin"
HOOK_DIR="$HOME/.config/omarchy/hooks/theme-set.d"
HOOK="10-omathematic-backgrounds"

if [ "$EUID" -eq 0 ]; then
  echo "Do not run this with sudo: everything here goes under your own home" >&2
  echo "directory. Run it as yourself; it asks for sudo itself if it needs it." >&2
  exit 1
fi

echo "==> Tests"
python3 -m unittest discover -s "$HERE/tests" -q \
  || { echo "    Tests fail. Nothing set up." >&2; exit 1; }

echo "==> Packages"
# cava is the one thing outside Omarchy's base set: it turns what the
# machine is playing into the spectrum that moves the figure. Installing a
# package is the only step here that needs sudo, and it is skipped entirely
# when the package is already there.
if pacman -Q cava >/dev/null 2>&1; then
  echo "    cava is already installed"
else
  if ! sudo -n true 2>/dev/null; then
    if [ ! -t 0 ]; then
      echo "    Installing cava needs one sudo authorisation and there is no terminal here." >&2
      echo "    Run:  sudo -v && $HERE/install.sh" >&2
      exit 1
    fi
    echo "    Installing cava needs sudo, once:"
  fi
  omarchy-pkg-add cava \
    || { echo "    cava did not install. Nothing else has been changed." >&2; exit 1; }
fi

echo "==> Commands"
# Symlinks, not copies: the commands run from this checkout, so an
# `omarchy plugin update` (or a git pull) is live at once, and there is no
# second copy to go stale.
install -d "$BIN"
ln -sfn "$HERE/bin/omathematic" "$BIN/omathematic"
ln -sfn "$HERE/bin/omathematic-render" "$BIN/omathematic-render"
echo "    $BIN/omathematic -> $HERE/bin/omathematic"
echo "    $BIN/omathematic-render -> $HERE/bin/omathematic-render"
case ":$PATH:" in
  *":$BIN:"*) ;;
  *) echo "    ($BIN is not on your PATH. The panel and the hook do not need it to be.)" ;;
esac

echo "==> Theme hook"
# Re-renders the still frame in the new theme's colours when the theme
# changes, and keeps the wallpaper selected. A symlink, for the same reason.
install -d "$HOOK_DIR"
ln -sfn "$HERE/hooks/$HOOK" "$HOOK_DIR/$HOOK"
echo "    $HOOK_DIR/$HOOK"

echo "==> Still frames"
# One per installed theme: the picker only offers files that exist under
# ~/.config/omarchy/backgrounds/<theme>/, and the frame is also what a theme
# change crossfades onto. Each takes a second or two.
"$HERE/bin/omathematic-render" --all \
  || echo "    (some themes did not render; run 'omathematic render --all' later)" >&2

echo "==> Wallpaper"
if "$HERE/bin/omathematic" status --json \
    | python3 -c 'import json, sys; sys.exit(0 if json.load(sys.stdin)["selected"] else 1)'; then
  echo "    already showing"
else
  "$HERE/bin/omathematic" select \
    || echo "    could not select it; pick 'omathematic' with omarchy-theme-bg-switcher" >&2
fi

echo "==> Plugin"
if [ "$HERE" = "$PLUGIN_DIR" ]; then
  echo "    this checkout is the plugin directory: the service and the widget are already the shell's"
elif [ -d "$PLUGIN_DIR" ]; then
  echo "    the plugin is installed at $PLUGIN_DIR from another checkout;"
  echo "    the commands and the hook now run from $HERE. Keep the two at the same commit."
else
  echo "    the service and the widget are not installed. Put them in place with:"
  echo "      omarchy plugin add file://$HERE --enable"
fi

echo
echo "Done. Left-click the wave glyph in the bar to pick a figure; right-click pauses it."
