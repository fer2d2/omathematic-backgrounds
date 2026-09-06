# Omathematic — bar control

Picks the wallpaper's figure and tunes it, from the bar.

Play/pause, the motif, one of its formulas, that motif's own parameters, and
the settings shared by all of them: sound and colour.

It edits `~/.config/omarchy/omathematic-backgrounds.json` and nothing else. The background
service (`fernando.omathematic-backgrounds`) watches that file, so every change made here
lands on screen as it is made — no IPC between the two plugins, and the same
file is what `omathematic` writes from the terminal.

It also imports that plugin's `settings.js` directly, so the defaults, the
limits and the preset behind each formula are the ones the wallpaper itself
reads. This plugin needs the other one installed beside it; it always did, and
now it says so rather than carrying a copy of its numbers that could drift.
What lives here is the wording and how far each slider sweeps.

Switching formula also moves the camera to the angle that formula reads best
from; see the background plugin's README for why each field wants a different
one.

Left-click the wave glyph to open the panel, right-click to draw a new figure.

The panel is capped at about five hundred points and scrolls past that. Three
motifs, their formulas and fourteen sliders come to more than a screen is tall,
and a panel that long is unusable twice over: it covers the desktop it is there
to adjust, and everything below the cut cannot be reached at all.
