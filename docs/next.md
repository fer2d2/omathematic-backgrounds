# Next: two more ruled surfaces

Both belong in the `lines` motif, next to `hyperboloid` and `stitch`. Neither
needs a new renderer: a ruled surface is one straight segment per line, which
is exactly what `segments.frag` already emits. Each is one generator function
and one catalogue entry in four places.

## Möbius band

Ruled, and the reason it is worth drawing: follow the lines once round and
they come back upside down. It has one side and one edge.

    x = (R + v.w.cos(u/2)) . cos u
    y = (R + v.w.cos(u/2)) . sin u
    z =      v.w.sin(u/2)

Segment `i` is the line of constant `u = 2.PI.i/N`, with its endpoints at
`v = -1` and `v = +1`. The half-angle is the whole trick: `u` going once round
turns the strip by only half a turn, so the two ends meet reversed.

Sensible starting values: `R = 0.32`, `w = 0.14`, `N = nodes * 6`.

## Helicoid

Also ruled, and the minimal surface a soap film makes between two turns of a
helix. A spiral staircase whose every step is a straight rung.

    x = v . cos u
    y = v . sin u
    z = c . u                 u in [0, turns.2.PI],  v in [-r, r]

Segment `i` is the rung at `u_i = turns.2.PI.i/N`, endpoints at `v = -r` and
`v = +r`. `c` sets the pitch; `turns` around 2 reads best.

It is worth pairing with `reveal`: a helicoid drawing itself rung by rung is
the clearest picture of what a ruled surface is.

## Where each one has to be registered

    segments.frag     the generator, and a branch in `segment()`
    modal.js          LINE_FORMULAS index, and segmentCount()
    settings.js       PRESETS: how the formula sets its figure up
    bin/omathematic   one line: what to call it in a terminal
    catalogue.js      one line: what to call it in the panel

Only the first two are the figure. The last three are its name in three places
and carry no numbers between them: the preset lives once, in settings.js, and
both the panel and the command apply it from there.

Nothing has to be added to the still renderer: it draws whatever the wallpaper
draws. Check the new figure with

    omathematic formula <name>
    omathematic-render --out /tmp/check.png --size 1280x720

which will also tell you if it came out blank -- a `lines` figure with `reveal`
set is empty at t = 0, which is why a figure now starts just short of the end
of its first draw-on cycle rather than at nothing.

Rebuild the shader afterwards (`qsb` is in `qt6-shadertools`); the GLSL ES profiles are not optional:

    /usr/lib/qt6/bin/qsb --glsl "100es,300es,320es,120,150" --hlsl 50 --msl 12 \
      -o segments.frag.qsb segments.frag
