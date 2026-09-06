# Omathematic Backgrounds

A clone of Omarchy's `omarchy.background` service with one addition: any
wallpaper whose file name contains `omathematic` is not shown as a picture. It
is drawn live, as a mathematical figure that listens to whatever the machine is
playing and takes its colours from the active theme.

Three motifs, each with its own renderer, its own parameters and its own
formulas. A motif's parameters mean nothing outside it -- "rows" is a count of
wires and says nothing about a figure made of straight segments -- so each
keeps its own section of the settings and switching leaves the other alone.

    waves   a surface of wires, hidden against itself
            membrane, ripples, rose, quasicrystal, zone plate, saddle

    lines   straight segments drawing a figure in space
            mystify, lattice, tesseract, ruled surface, curve stitching

    tunnel  a corridor flown down, bending as it goes
            pipe, corridor, honeycomb, fluted, helix

Everything else about the background — the picker, the crossfade on theme
change, double-click to switch — is upstream's and untouched.

## The figure

The wallpaper is an infinite elastic sheet caught mid-vibration. A sheet's
motion is a sum of its normal modes, so that is exactly what is drawn:

    W(u, v) = SUM_j  c_j . sin(p_j.PI.u) . cos(q_j.PI.d),     d = (v + 1) / 2

`(p_j, q_j)` are the mode numbers of a rectangular membrane, twelve of them,
ordered by eigenfrequency:

    (1,0) (1,1) (2,0) (2,1) (2,2) (3,0) (3,1) (3,2) (4,0) (4,1) (5,0) (6,0)

Mode `j` oscillates at `sqrt(p^2 + q^2)`, which is the real eigenfrequency of a
drum. Those square roots are mutually irrational, so the superposition is
quasiperiodic: it drifts through configurations forever without repeating one.
That is the whole reason the wallpaper never looks looped.

Sound enters where physics puts it. Band `j` of the spectrum excites mode `j`,
so bass swells the long wavelengths and treble ripples the short ones — the
same correspondence Chladni found by bowing a sand-covered plate in 1787. With
nothing playing, each mode keeps a resting excitation that falls off as
`(p^2+q^2)^(-3/4)`, the way a struck surface holds most of its energy low.

**Ripples** — circular waves spreading from four seeded points:

    W = SUM_i [ a_i.cos(k_i.r_i) + b_i.sin(k_i.r_i) ],    r_i = |P - P_i|

`a_i` and `b_i` are two coefficients oscillating at different eigenfrequencies,
so their resultant phase drifts and the rings travel outward.

**Rose** — a circular drum, angular modes times a radial profile:

    W = J(k.r) . SUM_m c_m.cos(m.theta)  +  SUM_n c_n . J(n.k.r)

`J` is the asymptotic form of the Bessel function J_0 — a cosine falling as
1/sqrt(r) — which is the radial profile of a round membrane's modes, without
the Bessel machinery. The `cos(m.theta)` terms turn concentric rings into
petals.

**Quasicrystal** — five plane waves, evenly spread in direction:

    W = SUM_j c_j . cos(k.(P . n_j) + phi_j),    n_j at angle j.PI/5

Five-fold symmetry cannot tile the plane, so the interference is aperiodic:
ordered everywhere and periodic nowhere. It is the construction that projects
to a Penrose tiling.

Each field wants its own camera. A rectangular sheet reads best seen almost
edge-on; the circular fields need a higher angle or their rings project to
invisible slivers. Switching formula from the bar or the CLI moves the camera
with it.

`seed` fixes the modal phases. Change it and you get a different figure from
the same family; the same seed always draws the same one.

## Cost

Measured on this machine (three screens: 2560x1440 twice, 1920x1080), against
the same wallpaper held still:

    compositing three screens at 30 Hz   +2.5 % of a core   +13.4 W
    the field's own drawing               +0.3 % of a core   + 8.3 W

The first line is what *any* animated wallpaper costs here; it buys nothing to
optimise, only to draw fewer frames (`fps`). The second is this shader, after:

  - **Two passes.** A wire's position depends only on the column it crosses,
    never on the row, so evaluating the field per pixel computed the same
    numbers 1440 times over. wires.frag now does it once per column into a
    texture; field.frag reads it back. The formula runs 1440x less.
  - **A tight band.** wires.frag also writes each column's exact top and
    bottom. A bound derived from the coefficients has to assume every mode
    peaks at once, which covers nearly the whole screen; the exact one lets
    most pixels skip the wire loop. This halved the drawing cost.
  - **The rasteriser's own derivative.** `dFdx` gives a wire's slope for one
    instruction, replacing the two extra height evaluations a finite
    difference needs.
  - **No transcendentals in the inner loop.** The per-wire hash is an
    integer-free bit mixer; a single `sin()` in there cost more than
    everything else the pass does.

The rest of the cost is not in the shader at all, and this is the part worth
saying plainly: **a wallpaper's real expense is the work it does while nobody
is looking at it.** Everything below hangs off one question, asked once for the
whole shell -- is there a screen that can still see the figure?

  - **Nothing is drawn under a fullscreen window.** Hyprland publishes
    `hasFullscreen` per workspace, so each screen's figure freezes on its own,
    holding its last frame. Frozen, it costs what a still image costs: 0.08 %
    of a core, which is the same as `paused`.
  - **Nothing is *computed* when no screen is left.** One clock serves every
    screen, and it stops when the last one is covered or the wallpaper is
    paused.
  - **Nothing is *listened to* either.** cava, the capture and the audio timer
    all stop with it -- verified: pause the wallpaper with music playing and
    the cava process is gone. This used to keep four capture streams open on a
    figure nobody could see.
  - **Only the motif on screen exists.** The other two are not built, so they
    hold no shader, no texture and no memory.
  - **The audio outputs are watched, not polled.** Which outputs are playing
    used to be re-read every two seconds, forever: three processes spawned
    eighteen hundred times an hour to be told nothing had changed. One
    `pactl subscribe` sleeps on a socket instead. Counted over the same
    half-minute on the same desktop, the shell went from 90 process spawns to
    52 -- and the 52 are the rest of the machine, not this. It also answers
    sooner than the poll did: a track starting anywhere reaches the figure in
    about a quarter of a second rather than up to two.

None of that shows up in the figure of merit above, because that figure is
measured while the wallpaper is being looked at. It shows up in the fourteen
hours a day it is not.

The `tunnel` motif is cheaper still, and for a reason worth stating. Every
other figure here works out where something *is* and then asks which pixels it
covers, which is why they need a geometry pass and a loop. A tunnel is the one
figure where the question inverts in closed form: given a pixel, the wall it
looks at is at depth `bore / r` and at the angle of the pixel itself. So there
is no first pass, no texture, no loop over segments -- a divide, an `atan` and
a grid. It costs less than the wave field and much less than the line figures,
and its perspective is not an approximation of the real thing, it *is* the real
thing.

## Precision

Only the twelve coefficients `c_j` cross into the shader, and for the tunnel
only phases already wrapped into their own period. Both are evaluated in
double precision in `FigureDriver`, so the shader never sees a large `t` and
nothing drifts however long the session runs. The one figure that does hand a
shader the clock itself is `lines`, and a float32 still resolves it finer than
a frame after three days of uninterrupted animation. Inside the shader, `sin(p.PI.u)`
for `p = 1..6` comes from a single `sin`/`cos` by angle addition, so a wire
costs about three transcendentals however many modes it carries.

## Files

    tunnel.frag(.qsb)    the tunnel, in one pass and no geometry at all
    Tunnel.qml           one tunnel per screen
    field.frag(.qsb)     the wave renderer, pass two
    wires.frag(.qsb)     the wave formulas, pass one
    lines.frag(.qsb)     the segment renderer, pass two
    segments.frag(.qsb)  the segment figures, pass one
    LineField.qml        one line figure per screen
    Field.qml            one field per screen
    FigureDriver.qml     the clock, and everything that changes with it
    modal.js             the modes, their spectrum and their coefficients
    settings.js          every knob, its default and its hard limit
    palette.js           which of a theme's colours the figure is drawn in
    SpectrumSource.qml   picks the outputs to listen to, combines them
    CavaReader.qml       one cava instance, bound to one output
    ThemePalette.qml     watches the active theme, and reads palette.js
    WaveSettings.qml     watches the settings file, and reads settings.js
    Background.qml       upstream's service, plus the hook
    render/Still.qml.in  the picker's still frame, drawn by the above

The bar control lives in its own plugin, `fernando.omathematic-control`.

Rebuilding a shader after editing it:

    /usr/lib/qt6/bin/qsb --glsl "100es,300es,320es,120,150" --hlsl 50 --msl 12 \
      -o field.frag.qsb field.frag

The GLSL ES profiles are not optional: Qt runs on OpenGL ES here, and a package
without them loads silently as a blank surface.

## One clock, and one copy of everything else

Two things in here used to exist twice, and both went wrong in the same way.

Every screen used to keep its own clock. That was three sets of identical
arithmetic for one answer, and worse than wasteful: a screen stopped under a
fullscreen window restarted from where it had stopped while its neighbours had
moved on, so three monitors drifted permanently out of step and showed three
different moments of the same figure. `FigureDriver` is one clock for the whole
shell. The renderers pull from it on its frame signal instead of binding to it,
which is also what lets a covered screen stop pulling and freeze exactly where
it was.

The still frame in the picker used to be drawn by its own copy of the shader
wiring. Then the wave field moved to two passes and that copy went on rendering
with one, and every theme's thumbnail -- which is also the image a crossfade
lands on -- quietly became an empty gradient and stayed that way. It is now
drawn by instantiating the wallpaper's own `Field`, `LineField` or `Tunnel`, at
the figure's opening moment, with the settings and the theme handed in as text.
It holds no formula, no shader and no colour of its own, so there is nothing
left in it that can drift.

For the same reason every number is written down once, in `settings.js`: the
defaults, the hard limits, and the preset each formula sets its figure up with.
The `omathematic` command reads them out of that file rather than keeping a
table, and so does the bar panel -- the two plugins cannot be modules of each
other, but they sit side by side in the same directory and are useless apart,
so the panel imports `../fernando.omathematic-backgrounds/settings.js` and is a
hard dependency in the open rather than a copy free to drift. What is left in
the panel's own `Settings.js` is the two things that are genuinely its own:
wording written for a panel rather than a terminal, and how far each slider
sweeps, which is a matter of taste and deliberately narrower than what the
renderer would tolerate.

The panel therefore resolves a setting through the same `num`/`str`/`flag` the
shell resolves it through, limits included, so a slider reads back the number
the wallpaper is actually drawing with rather than the number in the file.

## Themes it can be drawn on

The figure is light laid over the theme's background, which works until the
background is already light -- a white surface on a white ground is a blank
wallpaper, which is what the light themes used to render. Above a mid
luminance the figure is laid on as shadow instead: the same palette colour,
darkened, mixed in by how much ink there is. Every dark theme comes out of this
bit for bit unchanged, which was checked rather than assumed.

## Checking a change to a shader

`omathematic-render` will draw any settings, any theme and any size to any
file, which makes a shader change answerable rather than arguable:

    omathematic-render miasma --out /tmp/before.png --size 1280x720 \
      --settings /tmp/figure.json

Render before and after, and compare. Every shader change in this plugin's
history since has been held to the same standard: it is either pixel-identical
across all sixteen figures and a spread of seeds, or the difference is the
point of the change and is looked at.

## Settings

`~/.config/omarchy/omathematic-backgrounds.json`, re-read the instant it
changes — no restart. Shared settings sit at the top level; each motif's
parameters live in its own section.

    omathematic figures            # the motifs and their formulas
    omathematic formula tesseract  # switch figure, and set it up
    omathematic set relief 0.4     # applies immediately, to the right layer
    omathematic pause | play       # stop and start the animation
    omathematic seed               # a new figure
    omathematic outputs            # audio outputs, and which are playing
    omathematic render [theme]     # redraw the still frame the picker shows
    omathematic reset

A value that is out of range is refused rather than written: `set` holds a
number to what the renderer can actually honour and says so. The shell is as
forgiving as it ever was about the file itself -- a missing key, a wrong type
or a corrupt file leaves a working wallpaper -- but a person at a prompt is
told.

Or from the bar: the wave glyph opens a panel with the formulas, the audio
source and every slider. Right-clicking the glyph draws a new figure.

Colours follow the active theme by default: the gradient runs from the theme's
`magenta` to its `blue`, over its `background` darkened by `dim`. Set
`palette` to anything else and the explicit `background` / `left` / `right`
hex values are used instead.

Editing the QML itself still needs `omarchy restart shell` — the shell
hot-reloads plugin code but does not re-create running services.

## Sound

Requires cava (`omarchy pkg add cava`). Without it, or with `audio` set to 0,
the field runs on its resting excitation alone.

What the sound drives is a needle, not a level. Two things follow from that.

The sound is added to a mode, never multiplied into it. A mode's resting motion
is an amplitude times its own slow oscillation, five to thirty seconds a cycle;
put the sound inside that amplitude and every beat is gated by whatever phase
the mode is passing through, so about half of them land on a zero crossing and
do nothing at all. Outside the carrier, each mode is a needle: its own standing
pattern, its height following its own band.

And it is measured against the band's own recent normal rather than against
zero -- `audioPunch`, 0.8 by default. While music plays a band's level is
nearly a constant, and a constant push makes the surface large and leaves it
large; what you see is loudness, not rhythm. The excess over its own average is
the attack, which is also what a struck membrane actually answers to.
`audioDecay` is the release: at the default 0.22 a needle is back down within a
tenth of a second, so beats at 120 stay separate.

    omathematic spectrum        # what the sound is really doing to the figure

prints both, next to the resting excitation they compete with. If the ratio is
below about 1, the sound is a ripple on a surface already moving that much and
you will not see it however loud the music is -- lower `rest` rather than
raising `audio`, which only makes the loud parts overflow.

A machine has more than one output — this one has four, and a headset that
splits game audio from chat — so listening to a single device misses whatever
is playing on the others. In the default `all` mode every output that is
actually carrying audio is captured at once, one cava per output, and the bands
are combined by taking the loudest. The list is not polled: PipeWire says when
an output changes state, so a track starting anywhere reaches the wallpaper
within about a quarter of a second.

Idle outputs are left alone on purpose: opening a monitor stream keeps the
device awake, which matters for a wireless headset, and there is nothing to
hear on a suspended sink. Set `audioSource` to `default`, or to one node name
from `omathematic outputs`, to pin it to a single device instead.

And none of it runs unless a figure is being drawn. Pause the wallpaper, or
cover every screen with a fullscreen window, and the captures close with it.
