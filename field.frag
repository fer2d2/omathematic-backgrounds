#version 440

// Pass two of two: what you can see.
//
// wires.frag has already put every wire's position and slope into a texture,
// one texel per (screen column, wire). All this pass does is read them back,
// decide which wires are hidden, and draw the ones that are not -- so the
// field's formulas are evaluated once per column instead of once per pixel.
//
// Wires hide each other by the floating-horizon algorithm: walk them from
// nearest to farthest, keep the highest and lowest screen row drawn so far,
// and draw a wire only where it escapes both. It is the hidden-line method the
// old surface plotters used, and it is what makes a bare wireframe read as a
// solid rather than a heap of curves.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(binding = 1) uniform sampler2D wires;

layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float rows;        // number of wires
    float spread;      // screen height covered by the depth axis
    float relief;      // how tall the waves stand
    float focal;       // perspective strength; smaller = deeper
    float depthSpan;   // how far the field recedes
    float centerY;     // where the field sits on screen
    float lineWidth;   // wire half-width in pixels, at the near edge
    float roughness;   // seeded unevenness of the wire spacing
    float seed;        // changes the figure without changing its character
    float farDim;      // brightness of the farthest wire
    float glowAmount;  // haze around the field
    float crest;       // how much crests brighten over troughs
    float fadeFar;     // fraction of the far wires that dissolve into the air
    vec2  resolution;
    float colorPhase;  // where the palette starts, 0..1, advanced by QML
    float colorSpan;   // how much of the palette one screen width covers
    vec4  bgColor;
    vec4  colorA;
    vec4  colorB;
    vec4  colorC;
    vec4  colorD;
};

// A cyclic palette of four stops. The weights are a triangular kernel that
// wraps, so the two nearest stops always sum to one and the loop closes with
// no seam -- which is what lets the whole gradient drift sideways forever
// instead of running out of colours at the edge.
float stopWeight(float d) {
    return max(0.0, 1.0 - 4.0 * abs(fract(d + 0.5) - 0.5));
}

vec3 palette(float t) {
    return colorA.rgb * stopWeight(t)
         + colorB.rgb * stopWeight(t - 0.25)
         + colorC.rgb * stopWeight(t - 0.50)
         + colorD.rgb * stopWeight(t - 0.75);
}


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

const int MAX_ROWS = 96;

// A hash with no transcendentals in it. The wire loop runs once per pixel, so
// a single sin() in there costs more than everything else this pass does.
float hash11(float n) {
    float x = fract((n + seed * 37.0) * 0.7548776662);
    x *= x + 33.33;
    x *= x + x;
    return fract(x);
}

void main() {
    float px = qt_TexCoord0.x;
    float py = qt_TexCoord0.y;

    int   rowCount = int(rows);
    float invRows  = 1.0 / max(float(rowCount - 1), 1.0);

    // wires.frag left this column's exact top and bottom in the row past the
    // last wire. It is a far tighter bound than anything derivable from the
    // coefficients, so on a normal frame most of the screen skips the loop.
    float span = rows + 1.0;
    vec4  bb   = floor(texture(wires, vec2(px, (rows + 0.5) / span)) * 255.0 + 0.5);
    float lo   = ((bb.x * 256.0 + bb.y) / 65535.0) * 3.0 - 1.0;
    float hi   = ((bb.z * 256.0 + bb.w) / 65535.0) * 3.0 - 1.0;
    float m    = (lineWidth * 1.5 + 2.0) / resolution.y;

    float hiMin =  1e9;   // upper horizon: smallest y drawn so far
    float loMax = -1e9;   // lower horizon: largest y drawn so far
    float ink   = 0.0;

    if (py >= lo - m && py <= hi + m) {
    for (int i = 0; i < MAX_ROWS; ++i) {
        if (i >= rowCount) break;
        float fi = float(i);

        vec4  t = texture(wires, vec2(px, (fi + 0.5) / span));
        vec4  b = floor(t * 255.0 + 0.5);
        float y = ((b.x * 256.0 + b.y) / 65535.0) * 3.0 - 1.0;
        float s = ((b.z * 256.0 + b.w) / 65535.0) * 2.0 - 1.0;

        bool shown = (y < hiMin) || (y > loMax);
        hiMin = min(hiMin, y);
        loMax = max(loMax, y);
        if (!shown) continue;

        // s is sin(angle), so sqrt(1 - s*s) is the cosine the line test wants.
        float h  = hash11(fi);
        float v  = -1.0 + 2.0 * fi * invRows + (h - 0.5) * roughness * invRows * 2.0;
        float d  = (v + 1.0) * 0.5;
        float sc = focal / (focal + d * depthSpan);

        float hw   = lineWidth * sc;
        float dist = abs(py - y) * resolution.y * sqrt(max(1.0 - s * s, 0.0));
        float line = 1.0 - smoothstep(hw, hw + 0.9, dist);
        if (line <= 0.0) continue;

        // The height is recoverable from the wire's position, so the crest
        // highlight costs nothing beyond the arithmetic already done.
        float W    = (centerY - v * spread * sc - y) / max(relief * sc, 1e-4);
        float fog  = mix(1.0, farDim, d);
        float lift = 1.0 + crest * clamp(W, -1.0, 1.0);
        float vary = 0.88 + 0.24 * fract(h * 7.0 + 0.31);
        float edge = 1.0 - smoothstep(1.0 - fadeFar, 1.0, fi * invRows);
        ink = max(ink, line * fog * lift * vary * edge);
    }
    }

    // Haze hugging the field, so it sits in air rather than on a flat plate.
    float band = abs(py - centerY) / max(spread + relief * 1.4, 1e-3);
    float glow = exp(-band * band * 3.0) * glowAmount;

    vec3 tint = palette(px * colorSpan + colorPhase);

    vec3 c = compose(bgColor.rgb, tint, ink + glow);
    fragColor = vec4(c, 1.0) * qt_Opacity;
}
