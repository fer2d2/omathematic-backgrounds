# omathematic-backgrounds

An animated mathematical wallpaper for [Omarchy](https://omarchy.org). A figure —
a vibrating surface of wires, a wireframe turning in space, a corridor flown down — drawn live
on every screen, in the colours of whatever theme is active, moving to whatever the machine is
playing. It is one Omarchy shell plugin: the background service that draws it, and a bar widget
to pick a figure and tune it.

![A wave field in the ristretto theme](preview.png)

*The wave field, `membrane` formula, in the ristretto theme.*

It is not a video and it is not a loop. Every figure is a formula evaluated on the GPU at each
frame, and the formulas are chosen so that they never repeat: the wave field is a sum of a
drum's normal modes at mutually irrational frequencies, which drifts through configurations
forever without coming back to one. And it costs nothing while nobody is looking at it: under
a fullscreen window every screen freezes on its last frame, and when the last screen is covered
the clock, the shader and the sound capture all stop.

## Screenshots

![The wave glyph in the bar](docs/screenshots/bar.png)

*The glyph in the bar. Left-click opens the panel; right-click pauses and resumes the
animation without opening anything.*

![The panel: transport, the three motifs, the formulas, the figure's sliders and the sound and colour controls](docs/screenshots/panel.png)

*The top of the panel: play/pause, a new figure, the three motifs and the current motif's
formulas. It scrolls on to that motif's own sliders and to the sound and colour settings shared
by all of them.*

![The panel before the wallpaper is set up](docs/screenshots/not-set-up.png)

*What the panel shows right after `omarchy plugin add`: what is missing, and one button that
sets it all up.*

## The figures

Three motifs, each with its own renderer, its own parameters and its own formulas. A motif's
parameters mean nothing outside it — "wires" is a count of wires and says nothing about a figure
made of straight segments — so each keeps its own section of the settings, and switching leaves
the others alone.

**waves** — a surface of wires, hidden against itself, the way the classic plotter drawings
of the 1970s hid their lines.

| formula | what it is |
|---|---|
| `membrane` | the normal modes of a rectangular drum, twelve of them, at their real eigenfrequencies |
| `ripples` | circular waves from four points, interfering |
| `rose` | Bessel rings times angular petals: a round drum's modes |
| `quasicrystal` | five plane waves: ordered everywhere, periodic nowhere |
| `zone` | a hologram of a single point, rings crowding outward |
| `saddle` | the hyperbolic paraboloid, curved yet ruled |

**lines** — straight segments drawing a figure in space.

| formula | what it is |
|---|---|
| `mystify` | polygons tumbling in a box, trailing their past selves |
| `lattice` | a wireframe grid turning in space |
| `tesseract` | a hypercube's four-dimensional shadow |
| `hyperboloid` | a ruled surface: straight lines sweeping a curved shape |
| `stitch` | curve stitching: chords of a square, tangent to a parabola |

**tunnel** — a corridor flown down, bending as it goes.

| formula | what it is |
|---|---|
| `round` | a round bore, rings and ribs, banking as it runs |
| `square` | a square section: the one that reads as architecture |
| `hex` | a hexagonal shaft |
| `fluted` | six flutes down the wall, like a column bored through |
| `spiral` | the ribs wind as they recede, and the whole thing turns |

Each formula sets its figure up when you pick it — camera angle, density, speed — because each
one reads best from its own setup. The sliders take it from there. `seed` fixes the figure
within its family: a new seed is a new figure of the same kind, and the same seed always draws
the same one.

## How it works

The plugin is a copy of Omarchy's own background service with one addition: a wallpaper whose
file name contains `omathematic` is not shown as a picture. It is drawn live. Everything else
about the background — the picker, the crossfade on theme change, double-click to switch — is
upstream's and untouched, and any other image works exactly as before.

So the figure is *selectable* like any wallpaper. The set-up step renders one still frame,
`omathematic.png`, into each theme's background directory, in that theme's colours; that file
is what the picker shows as a thumbnail, what a theme change crossfades onto, and what the
service recognises and replaces with the live figure. A theme hook re-renders it whenever the
theme changes, so the still and the figure are always in the same colours.

While the plugin is enabled it stands in for `omarchy.background`, the way a plugin made with
`omarchy plugin clone` does; disabling or removing it gives the built-in service back. Nothing
in Omarchy is edited to make that happen.

The bar widget and the terminal command edit one file,
`~/.config/omarchy/omathematic-backgrounds.json`, and the service watches it, so every change
lands on screen as it is made. No restart, no IPC.

## Requirements

An Omarchy 4.x installation, whose shell (Quickshell on Qt 6) is what runs the plugin. Beyond
what Omarchy already has — Python 3, `jq`, the Qt `qml` runtime — it needs one package:

- **`cava`**, from the official repositories: the spectrum analyser that turns what the machine
  is playing into the motion of the figure. Without it the wallpaper still runs, on its resting
  motion alone.

`install.sh` installs it with `omarchy-pkg-add`, which is plain `pacman`; that is the only step
that asks for `sudo`, and it is skipped when the package is already there. Nothing comes from
the AUR and nothing is downloaded from anywhere else.

To edit a shader you also need `qt6-shadertools` (for `qsb`) and, to compare renders,
`imagemagick`, which Omarchy ships. Neither is needed to run the wallpaper.

## Install

This repository is an Omarchy shell plugin. Add it the way you add any other:

```
omarchy plugin add https://github.com/fer2d2/omathematic-backgrounds.git --enable
```

That clones it into `~/.config/omarchy/plugins/io.github.fer2d2.omathematic-backgrounds/`,
validates the manifest, puts the wave glyph in your bar and loads the background service. The
service is now drawing your backgrounds — but nothing has changed on screen, because no
background named `omathematic` exists yet. Open the panel behind the glyph: it says what is
missing and offers **Set up omathematic-backgrounds**. Press it, or run the same script by hand:

```
~/.config/omarchy/plugins/io.github.fer2d2.omathematic-backgrounds/install.sh
```

The button opens it in a floating terminal. Either way, if `cava` is missing it asks for a
`sudo` password once, at the start; everything after that — the commands, the hook, a still
frame for every installed theme, selecting the wallpaper — runs unattended and takes a few
seconds. If you want it to run with no terminal interaction at all, pre-authorise sudo first:

```
sudo -v && ~/.config/omarchy/plugins/io.github.fer2d2.omathematic-backgrounds/install.sh
```

**Do not run it with `sudo`.** Everything it writes goes under your own home directory, and
`install.sh` refuses outright if it detects `EUID == 0`. Run it as yourself.

When it finishes the figure is your background. Left-click the glyph to pick another one.

### Where it sits in the bar

`omarchy plugin add --enable` asks which section to put the glyph in; the manifest suggests
`right`. Move it later with `omarchy bar move io.github.fer2d2.omathematic-backgrounds --section left`.

### What the installer touches

Everything `install.sh` does, so you can judge it before pressing the button:

- runs the plugin's tests, and stops if they fail;
- installs `cava` with `omarchy-pkg-add` if it is missing — the one `sudo` prompt is for this;
- links `~/.local/bin/omathematic` and `~/.local/bin/omathematic-render` to the commands in
  the checkout (symlinks, not copies, so an update is live at once);
- links `~/.config/omarchy/hooks/theme-set.d/10-omathematic-backgrounds` to the theme hook
  in the checkout;
- renders `~/.config/omarchy/backgrounds/<theme>/omathematic.png` for every installed theme;
- selects that still as the current theme's background with `omarchy-theme-bg-set`, unless the
  figure is already showing.

Nothing is written outside your home directory except the package. It does not edit
`shell.json`, `hyprland.conf`, any theme, or any file it did not create. The settings file
`~/.config/omarchy/omathematic-backgrounds.json` is written the first time you change a
setting, and not before.

### Update

```
omarchy plugin update io.github.fer2d2.omathematic-backgrounds
omarchy restart shell
```

The first command fast-forwards the checkout and shows you the diff first. The commands and the
hook run from that checkout, so they are current the moment the update lands; the service and
the widget are not — the shell does not re-create a plugin that is already running — which is
what the restart is for. If the release notes say a shader or the still renderer changed, run
`omathematic render --all` afterwards so the thumbnails match.

### Developing on it

Clone it wherever you like and run `./install.sh` from there: the commands and the hook then
run from *that* checkout, and the script tells you so. The service and the widget only come
from a checkout in the plugin directory, which `omarchy plugin add file:///path/to/your/clone --enable`
will make for you. That gives you two checkouts, so keep them at the same commit.

Editing the QML needs `omarchy restart shell`: the shell hot-reloads plugin code but does not
re-create a running service or a widget already in the bar. Editing `settings.js` or the
settings file does not; both are re-read live.

`omathematic-render` will draw any settings, any theme and any size to any file, which makes a
shader change answerable rather than arguable:

```
omathematic-render nord --out /tmp/before.png --size 1280x720 --settings /tmp/figure.json
```

Render before and after, and compare with `magick compare`. Every shader change in this
plugin's history has been held to that standard: pixel-identical across all sixteen figures and
a spread of seeds, or the difference is the point of the change and is looked at.

Rebuilding a shader after editing it:

```
/usr/lib/qt6/bin/qsb --glsl "100es,300es,320es,120,150" --hlsl 50 --msl 12 \
  -o field.frag.qsb field.frag
```

The GLSL ES profiles are not optional: Qt runs on OpenGL ES on some machines, and a package
without them loads silently as a blank surface.

## The panel

Left-click the glyph. From the top:

- **Play / Pause**, **New figure** (a new seed), **Reset** (every default).
- **Figure**: the three motifs.
- **Formula**: the current motif's formulas. Picking one also sets the figure up for it.
- **Shape**: the current motif's own sliders — relief, wires, depth span, perspective, speed
  and idle energy for the wave field; figures, points, trail, size and draw-on for the line
  figures; width, rings, ribs, bend, twist and roll for the tunnel.
- **Sound & colour**: which outputs to listen to, sound drive and punch, colour drift and span,
  the background dim and the frame rate — the settings shared by every motif.

Right-click the glyph to pause or resume without opening anything. The bar glyph switches to a
pause mark while stopped.

The panel is capped at about five hundred points and scrolls past that. Three motifs, their
formulas and fourteen sliders come to more than a screen is tall, and a panel that long covers
the desktop it is there to adjust.

## Settings and the command

`~/.config/omarchy/omathematic-backgrounds.json`, re-read the instant it changes. Shared settings
sit at the top level; each motif's parameters live in its own section. Every default and every
limit lives once, in `settings.js`, and the command reads them from there rather than keeping
a table of its own.

```
omathematic figures            # the motifs and their formulas
omathematic formula tesseract  # switch figure, and set it up for that formula
omathematic set relief 0.4     # applies immediately, to the right section
omathematic pause | play       # stop and start the animation
omathematic seed               # a new figure
omathematic outputs            # audio outputs, and which are playing
omathematic spectrum           # what the sound is actually doing to the figure
omathematic render [theme]     # redraw the still frame the picker shows
omathematic select             # make the figure the current theme's background
omathematic status             # what install.sh has put in place, what is missing
omathematic reset
```

A value out of range is held to what the renderer can honour, and the command says so; a
value of the wrong type is refused and nothing is written. The shell is as forgiving as ever
about the file itself — a missing key, a wrong type or a corrupt file leaves a working
wallpaper — but a person at a prompt is told.

Colours follow the active theme by default: the gradient runs from the theme's `magenta` to its
`blue`, over its `background` darkened by `dim`. Set `palette` to anything else and the
explicit `background` / `left` / `right` hex values are used instead. On a light theme the
figure is laid on as shadow rather than light, so it does not vanish into a white ground.

## Sound

With `cava` installed and `audio` above zero, band `j` of the spectrum excites mode `j` of the
figure: bass swells the long wavelengths and treble ripples the short ones, which is the
correspondence Chladni found by bowing a sand-covered plate in 1787. With nothing playing, each
mode keeps a resting motion that falls off with its frequency, the way a struck surface holds
most of its energy low.

What the sound drives is a needle, not a level. It is added to a mode, never multiplied into
it, so a beat is never gated by whatever phase the mode happens to be passing through. And it
is measured against the band's own recent average (`audioPunch`) rather than against zero:
while music plays a band's level is nearly a constant, and a constant push makes the surface
large and leaves it large, which reads as loudness, not rhythm. The excess over its own
average is the attack, and `audioDecay` is the release.

```
omathematic spectrum        # the bands, next to the resting motion they compete with
```

If the sound seems to do nothing however loud the music, lower `rest` rather than raising
`audio`: the ratio it prints is what you can see.

A machine has more than one output — a headset that splits game audio from chat, a second card
— so in the default `all` mode every output that is actually playing is captured at once, one
`cava` per output, combined by taking the loudest. The list is not polled: PipeWire says when an
output changes state, so a track starting anywhere reaches the wallpaper within about a quarter
of a second. Idle outputs are left alone on purpose, since opening a monitor stream keeps a
wireless headset awake. Set `audioSource` to `default`, or to one node name from
`omathematic outputs`, to pin it to a single device.

None of it runs unless a figure is being drawn: pause the wallpaper, or cover every screen with
a fullscreen window, and the captures close with it.

## Cost

Measured on one machine with three screens (2560×1440 twice, 1920×1080), against the same
wallpaper held still:

```
compositing three screens at 30 Hz   +2.5 % of a core   +13.4 W
the figure's own drawing              +0.3 % of a core   + 8.3 W
```

The first line is what *any* animated wallpaper costs; the only way to lower it is to draw
fewer frames (`fps`). The second is the shader, after the work that keeps it small: the wave
field evaluates each column once into a texture and reads it back per pixel, the rasteriser's
own derivative gives a wire's slope, and the inner loop has no transcendentals in it. The
tunnel is cheaper still, because it is the one figure where the question inverts in closed
form: given a pixel, the wall it looks at is at depth `bore / r` and at the angle of the pixel
itself, so there is no geometry pass at all.

The rest of the cost is not in the shader, and this is the part worth saying plainly: **a
wallpaper's real expense is the work it does while nobody is looking at it.** So nothing is
drawn under a fullscreen window (each screen freezes on its last frame, which costs what a
still image costs), nothing is *computed* when the last screen is covered or the wallpaper is
paused (one clock serves every screen, and it stops), and nothing is *listened to* either —
`cava`, the capture and the audio timer stop with it. Only the motif on screen is built; the
other two hold no shader, no texture and no memory.

## Troubleshooting

**The wallpaper is a plain image, or a flat gradient.** Run `omathematic status`. It lists
each piece the set-up puts in place and what is missing; the panel shows the same and offers
to fix it. If everything is there and the still shows instead of the live figure, the plugin
may not be enabled: `omarchy plugin list`, then `omarchy plugin enable io.github.fer2d2.omathematic-backgrounds`.

**The picker's thumbnail is blank, or a theme change left the wrong colours.** The still
frame for that theme did not render or is stale: `omathematic render` (the current theme) or
`omathematic render --all`.

**The figure does not react to sound.** `omathematic outputs` shows which outputs are playing;
in `all` mode only outputs that are `RUNNING` are captured, so a silent machine reaches the
wallpaper as silence, by design. `omathematic spectrum` shows what the bands are doing against
the resting motion; if the ratio is below about 1, lower `rest`.

**`omathematic: command not found`.** `~/.local/bin` is not on your `PATH`. The panel and the
theme hook do not need it to be; a terminal does. Omarchy's default shell configuration puts it
there.

**The wallpaper is frozen.** Either it is paused (the bar glyph shows a pause mark;
right-click it), or a fullscreen window is open on that screen, which freezes the figure on
purpose.

## Uninstall

Two steps, in this order. First the set-up — from the panel's **Uninstall
omathematic-backgrounds** button, or by hand:

```
~/.config/omarchy/plugins/io.github.fer2d2.omathematic-backgrounds/uninstall.sh
```

The first thing it does, before removing a single file, is put an ordinary background of the
current theme back. Everything after that removes the still frames, the theme hook and the two
commands. Your settings at `~/.config/omarchy/omathematic-backgrounds.json` are left in place in
case you set it up again, and `cava` stays installed (`pacman -Rns cava` removes it).

Then the plugin:

```
omarchy plugin remove io.github.fer2d2.omathematic-backgrounds
```

which also gives Omarchy's own background service back. If you remove the plugin first, the
stills, the hook and the two dangling symlinks are left behind; finish with
`git clone https://github.com/fer2d2/omathematic-backgrounds.git /tmp/omathematic-backgrounds && /tmp/omathematic-backgrounds/uninstall.sh`.

## License and dependencies

omathematic-backgrounds is released under the MIT License (see `LICENSE`). It runs, but does
not bundle or link, two things with licenses of their own:

- [cava](https://github.com/karlstav/cava), the console audio visualiser (MIT), which it runs
  as a separate process to read the spectrum;
- the Omarchy shell, built on [Quickshell](https://quickshell.org) and Qt 6, which is what
  loads and draws it.

`Background.qml` began as a copy of Omarchy's `omarchy.background` service (MIT) and keeps its
picker, crossfade and theme handling.
