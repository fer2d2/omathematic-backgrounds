#!/bin/bash
# Takes the animated wallpaper off this machine: puts an ordinary background
# back first, then removes the still frames, the theme hook and the two
# commands. Idempotent, and safe to run when the set-up never finished --
# every step below tolerates the thing it removes already being gone.
#
# The plugin itself is left in place on purpose: it is the checkout this
# script lives in, and `omarchy plugin remove` is what removes a plugin --
# and what gives Omarchy's own background service back. The panel shows
# "not set up" until then, with the button to set it up again.
set -euo pipefail

PLUGIN_ID="io.github.fer2d2.omathematic-backgrounds"
BIN="$HOME/.local/bin"
HOOK="$HOME/.config/omarchy/hooks/theme-set.d/10-omathematic-backgrounds"
CURRENT="$HOME/.local/state/omarchy/current/background"
THEME="$(cat "$HOME/.local/state/omarchy/current/theme.name" 2>/dev/null || true)"

if [ "$EUID" -eq 0 ]; then
  echo "Do not run this with sudo. Run it as yourself." >&2
  exit 1
fi

echo "==> Wallpaper"
# Before deleting anything: the desktop must never be left pointing at a
# still that is about to go. The first ordinary image of the current theme,
# from the user's own directory or the theme's, in the order
# omarchy-theme-bg-next lists them.
if [[ -L $CURRENT && $(readlink "$CURRENT") == *omathematic* ]]; then
  mapfile -d '' -t candidates < <(
    find -L "$HOME/.config/omarchy/backgrounds/$THEME/" \
            "$HOME/.local/state/omarchy/current/theme/backgrounds/" -maxdepth 1 -type f \
      \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.gif' \
         -o -iname '*.bmp' -o -iname '*.webp' \) ! -name '*omathematic*' \
      -print0 2>/dev/null | sort -z
  )
  if (( ${#candidates[@]} )); then
    if omarchy-theme-bg-set "${candidates[0]}" >/dev/null 2>&1; then
      echo "    background set to ${candidates[0]}"
    else
      echo "    omarchy-theme-bg-set failed; pick a background by hand afterwards" >&2
    fi
  else
    echo "    no other background found for theme '$THEME'; pick one afterwards" >&2
  fi
else
  echo "    the figure is not the current background; leaving it alone"
fi

echo "==> Still frames"
n=0
for f in "$HOME"/.config/omarchy/backgrounds/*/omathematic.png; do
  [[ -f $f ]] || continue
  rm -f "$f"
  rmdir --ignore-fail-on-non-empty "$(dirname "$f")" 2>/dev/null || true
  n=$((n + 1))
done
echo "    removed $n"

echo "==> Theme hook"
rm -f "$HOOK"
echo "    removed"

echo "==> Commands"
for c in omathematic omathematic-render; do
  [[ -L $BIN/$c ]] && rm -f "$BIN/$c"
done
echo "    removed"
echo "    cava is left installed (pacman -Rns cava removes it)"

echo "==> Settings"
echo "    ~/.config/omarchy/omathematic-backgrounds.json is kept, in case you set it up again"

echo
echo "Done. To remove the plugin itself -- the service and the bar widget --"
echo "which also gives Omarchy's own background service back:"
echo "  omarchy plugin remove $PLUGIN_ID"
