#version 440

// A tunnel you fly down.
//
// One pass, and no geometry at all. Every other motif here works out where
// something *is* and then asks which pixels it covers; a tunnel is the one
// figure where the question inverts cheaply. Given a pixel, the wall it looks
// at is found in closed form, so the whole thing costs a handful of
// instructions per pixel and never touches a vertex, a texture or a loop.
//
// The inversion is the old demoscene one. Put the eye at the origin looking
// down +z, and let the wall be the surface at distance `bore` from an axis.
// A point of the wall at depth z projects to a screen radius of bore/z, so
//
//     z = bore / r,        r = the pixel's distance from the vanishing point
//
// and the angle round the wall is just the pixel's angle. Two coordinates,
// one divide and one atan; the perspective is not approximated, it is exact.
// Flying is adding to z, and everything else is drawing a grid on (z, angle).
//
// The tunnel bends because its axis wanders. The axis at depth z projects to
// axis(z)/z, which vanishes as z grows, so one round of substitution places
// it closely enough: guess z with a straight axis, look up where the axis
// really is at that depth, and re-read the pixel from there.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float formula;     // 0 round, 1 square, 2 hex, 3 fluted
    float bore;        // apparent width of the mouth
    float rings;       // rings per unit of depth
    float ribs;        // ribs round the wall
    float twist;       // turns of the ribs per unit of depth
    float curve;       // how far the axis wanders
    float lineWidth;   // half-width in pixels
    float fog;         // how fast depth swallows the light
    float glowAmount;  // haze at the vanishing point
    float centerY;     // where the vanishing point sits, 0 = top, 1 = bottom
    float seed;
    // Phases, accumulated in QML in double precision and handed over already
    // wrapped, so the shader never sees a large time and nothing drifts however
    // long the session runs.
    float ringPhase;   // 0..1, one whole ring
    float rollPhase;   // 0..1, one whole rib
    float bendPhase;   // 0..65536, one whole wander of the axis
    vec4  band;        // four low bands of the spectrum
    vec2  resolution;
    float colorPhase;
    float colorSpan;
    vec4  bgColor;
    vec4  colorA;
    vec4  colorB;
    vec4  colorC;
    vec4  colorD;
};

const float TAU = 6.28318530718;

// The figure, laid on its background.
//
// On a dark theme it is light added on top, which is what it has always been.
// A light theme has no light left to add -- the background is already near the
// top of the range, and a white surface drawn on a white ground is a blank
// wallpaper, which is what these themes used to render. So above a mid
// luminance the figure is laid on as shadow instead: the same palette colour,
// darkened, mixed in by how much ink there is. Dark themes come out of this
// bit for bit unchanged.
vec3 compose(vec3 bg, vec3 tint, float amount) {
    if (dot(bg, vec3(0.299, 0.587, 0.114)) < 0.5)
        return bg + tint * amount;
    return mix(bg, tint * 0.55, clamp(amount, 0.0, 1.0));
}


// The same cyclic four-stop palette the other two renderers use: a triangular
// kernel that wraps, so the loop closes with no seam and the whole gradient can
// drift forever without running out of colours.
float stopWeight(float d) {
    return max(0.0, 1.0 - 4.0 * abs(fract(d + 0.5) - 0.5));
}

vec3 palette(float t) {
    return colorA.rgb * stopWeight(t)
         + colorB.rgb * stopWeight(t - 0.25)
         + colorC.rgb * stopWeight(t - 0.50)
         + colorD.rgb * stopWeight(t - 0.75);
}

// Where the tunnel's axis has got to, at distance s along it. Four sines per
// axis at prime multiples of one long base period, so the wander is seamless
// when the phase wraps at 65536 and yet does not come round again for the best
// part of a day's flying.
//
// The periods are 15, 12, 10 and 8 units, and that choice is the whole
// difference between a tunnel that bends and one that does not. Past about
// eight units of depth a wall is already down to a tenth of its near size, so
// an axis that takes forty units to wander is an axis you cannot see wander.
vec2 axis(float s) {
    float k = TAU / 65536.0;
    // Normalised to swing at most one unit, so `curve` below means the same
    // thing whatever the four sines happen to be doing.
    return vec2(sin(k * 4409.0 * s) + 0.62 * sin(k * 6547.0 * s),
                cos(k * 5449.0 * s) + 0.62 * sin(k * 7919.0 * s)) * 0.617;
}

// The bore's cross-section, as a distance from the axis. Which metric you pick
// is the whole difference between one tunnel and the next: the circle is a
// pipe, the square is a corridor, the hexagon is a honeycomb shaft.
float boreRadius(vec2 q, float ang) {
    if (formula < 0.5) return length(q);
    if (formula < 1.5) return max(abs(q.x), abs(q.y));
    if (formula < 2.5) { vec2 a = abs(q); return max(a.x * 0.8660254 + a.y * 0.5, a.y); }
    return length(q) * (1.0 - 0.22 * cos(6.0 * ang));
}

// One family of grid lines. `x` counts lines, `g` is how much of it a pixel
// spans, so `e / g` is the distance to the nearest line in pixels and the line
// keeps a constant width however far away it is.
//
// The second term is the important one: where the lines crowd closer together
// than a pixel they dissolve instead of aliasing into a solid sheet. That is
// what draws the haze at the vanishing point, and it costs nothing -- there is
// no fog term in it at all, only the refusal to draw what cannot be resolved.
float grid(float x, float g, float w) {
    float e   = abs(fract(x + 0.5) - 0.5);
    float dpx = e / max(g, 1e-9);
    float ink = 1.0 - smoothstep(w, w + 1.0, dpx);
    // Dissolved well before a line is a whole pixel wide. Held any later, the
    // crowded lines round the vanishing point beat against the pixel grid and
    // the middle of the tunnel crawls with moire that is not in the figure.
    return ink * (1.0 - smoothstep(0.22, 0.55, g));
}

void main() {
    // Square pixels, y running -0.5 to 0.5, the vanishing point at the origin.
    vec2 p = (qt_TexCoord0 * resolution - 0.5 * resolution) / resolution.y;
    p.y -= centerY - 0.5;

    // First reading, with the axis assumed straight.
    float r0 = max(boreRadius(p, atan(p.y, p.x)), 1e-4);
    float z0 = bore / r0;

    // Where the axis has got to by that depth, measured from where the eye
    // itself sits on it -- the camera flies down the axis, so what bends the
    // picture is the axis's displacement *relative to the eye*, never its
    // absolute position. Divided by the depth, because that is what projection
    // does. Near the eye the ratio tends to the axis's own slope, so the near
    // wall stays put and only the far end swings: the tunnel banks instead of
    // folding, which is what a second vanishing point would have meant.
    //
    // The lookup is held to the depth the fog still lets through. Past that the
    // axis would wander several whole times over within a pixel or two of the
    // vanishing point, and the map would fold there -- a second little eye, in
    // the middle of the first. Beyond zMax the far end simply holds still and
    // dims out, which is all it was ever going to do.
    float here = bendPhase + seed * 4096.0;
    float zMax = 3.0 / max(fog, 0.01);
    float zl   = z0 / (1.0 + z0 / zMax);
    //
    // Multiplied by `bore` as well as divided by the depth, which together are
    // just the pixel's own radius: the bend is a fraction of how far out the
    // pixel already is, which keeps `curve` meaning one thing at any bore.
    vec2  off  = (axis(here + zl) - axis(here)) * curve * bore / max(z0, 1e-3);

    // A pixel is never moved more than this fraction of the way in towards the
    // middle, whatever `curve` is set to. Without the limit a large enough
    // curve folds the tunnel through itself and grows a second vanishing point
    // inside the first; with it the knob goes all the way up and the worst that
    // can happen is a very bent tunnel.
    float lim = 0.45 * r0;
    off *= lim / max(lim, length(off));

    vec2  q    = p - off;

    float ang = atan(q.y, q.x);
    float r   = max(boreRadius(q, ang), 1e-4);

    // Sound pushes the wall in and out, one harmonic of the cross-section per
    // band, so bass swells the whole bore and the higher bands flute it.
    float flex = 1.0 + 0.22 * (band.x * cos(ang)
                             + band.y * cos(2.0 * ang)
                             + band.z * cos(3.0 * ang)
                             + band.w * cos(5.0 * ang));
    float z = bore * flex / r;

    // How fast each coordinate changes from one pixel to the next, analytically
    // rather than from dFdx. It is exact, it is cheaper, and it does not blow
    // up along the branch cut of atan the way a screen-space derivative does --
    // which would otherwise leave a black seam running out of the middle.
    float perPixel = 1.0 / resolution.y;
    float gz  = bore * perPixel / (r * r);
    float ga  = perPixel / r;

    // The rings sit at fixed depths in the world, so a ring is wherever
    //
    //     z + travelled  =  a whole number of ring spacings
    //
    // and the phase is *added*, not subtracted. Subtracting solves instead for
    // z = n/rings + travelled, which puts every ring further away the further
    // you go: the rings contract into the middle and the tunnel reads as
    // flying backwards out of itself.
    float ringCoord = z * rings + ringPhase;

    // Same argument for the ribs. A rib is a helix fixed in the world, so its
    // angle depends on the world depth z + travelled; rollPhase carries both
    // that screwing motion and the tunnel's own roll.
    float ribCoord  = ribs * (ang / TAU + z * twist) + rollPhase;

    float ink = max(grid(ringCoord, gz * rings, lineWidth),
                    grid(ribCoord, ribs * (ga / TAU + gz * twist), lineWidth));

    // Airlight. `haze` is the fraction of the way to the far end, so it is also
    // exactly how much of the tunnel's own glow lies between the eye and the
    // wall: the light dims by (1 - haze) and the haze adds itself back. The far
    // end therefore fills with light and closes over, instead of falling into a
    // black hole with the last few unresolvable lines still twitching in it.
    float haze = 1.0 - exp(-z * fog);
    ink *= 1.0 - haze;

    // The haze lights only the last stretch, not the whole picture. Raised to
    // the fourth power it is still nothing at the near wall and still full at
    // the far end, but it no longer lays a grey veil over the middle distance
    // -- which is what a plain airlight term does, and what would wash out the
    // black these themes are built on.
    float h2   = haze * haze;
    float glow = glowAmount * h2 * h2;

    // Colour by the logarithm of the depth, not the depth. Perspective is a
    // reciprocal, so equal bands of screen are equal bands of log z -- sampling
    // the palette linearly in z would spend the whole gradient on the last few
    // pixels round the vanishing point and leave the rest one flat colour.
    // Clamped at both ends: past the far end the depth runs to hundreds and the
    // palette would cycle through several whole turns inside the last few
    // pixels, leaving a speck of unrelated colour sitting in the middle.
    vec3 tint = palette(log2(clamp(z, 0.05, 60.0)) * colorSpan * 0.30 + colorPhase);
    fragColor = vec4(compose(bgColor.rgb, tint, ink + glow), 1.0) * qt_Opacity;
}
