#version 440

// Pass two of two, for figures made of straight lines.
//
// segments.frag has already put every segment's endpoints, depth and
// brightness into a texture. All this pass does is find which segments come
// near the pixel and draw them.
//
// The first texel of each segment is its bounding box, so a pixel dismisses a
// segment it cannot possibly touch with one fetch instead of four. Almost
// every pixel dismisses almost every segment, which is what keeps a figure of
// two hundred segments about as cheap as a surface of forty wires.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(binding = 1) uniform sampler2D segs;

layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float count;       // segments in use
    float lineWidth;   // half-width in pixels
    float farDim;      // brightness of the farthest segment
    float glowAmount;  // haze around the lines
    float colorPhase;  // where the palette starts, 0..1
    float colorSpan;   // how much of the palette one screen width covers
    vec2  resolution;
    vec4  bgColor;
    vec4  colorA;
    vec4  colorB;
    vec4  colorC;
    vec4  colorD;
};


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

const int MAX_SEGMENTS = 192;

float stopWeight(float d) {
    return max(0.0, 1.0 - 4.0 * abs(fract(d + 0.5) - 0.5));
}

vec3 palette(float t) {
    return colorA.rgb * stopWeight(t)
         + colorB.rgb * stopWeight(t - 0.25)
         + colorC.rgb * stopWeight(t - 0.50)
         + colorD.rgb * stopWeight(t - 0.75);
}

vec2 unpackPoint(vec4 t) {
    vec4 b = floor(t * 255.0 + 0.5);
    return vec2((b.x * 256.0 + b.y) / 65535.0, (b.z * 256.0 + b.w) / 65535.0) * 2.0 - 0.5;
}

float segDistance(vec2 p, vec2 a, vec2 b) {
    vec2 ab = b - a;
    float len2 = dot(ab, ab);
    float h = len2 > 1e-6 ? clamp(dot(p - a, ab) / len2, 0.0, 1.0) : 0.0;
    return length(p - (a + ab * h));
}

void main() {
    vec2  uv = qt_TexCoord0;
    vec2  pPix = uv * resolution;

    int   segCount = int(count);
    float mx = (lineWidth + 11.0) / resolution.x;
    float my = (lineWidth + 11.0) / resolution.y;

    float ink  = 0.0;
    float haze = 0.0;

    // A segment is dismissed by its bounding box, and that box has a margin of
    // eleven pixels. The haze must therefore be nothing at all at eleven
    // pixels: left as a bare exponential it still stands at three tenths of its
    // height there, and every segment wore a faint rectangle around it where
    // its box ended. Subtracting the value at the cutoff is what closes it.
    const float HAZE_FALL = 0.11;
    const float HAZE_EDGE = 0.29820137;   // exp(-11 * HAZE_FALL)
    const float HAZE_NORM = 1.0 / (1.0 - HAZE_EDGE);

    for (int i = 0; i < MAX_SEGMENTS; ++i) {
        if (i >= segCount) break;
        float u = (float(i) + 0.5) / count;

        // One fetch to dismiss, four only for the few that survive.
        vec4 bb = texture(segs, vec2(u, 0.125));
        vec2 lo = bb.xy * 2.0 - 0.5;
        vec2 hi = bb.zw * 2.0 - 0.5;
        if (uv.x < lo.x - mx || uv.x > hi.x + mx ||
            uv.y < lo.y - my || uv.y > hi.y + my) continue;

        vec2  a  = unpackPoint(texture(segs, vec2(u, 0.375))) * resolution;
        vec2  b  = unpackPoint(texture(segs, vec2(u, 0.625))) * resolution;
        vec4  md = texture(segs, vec2(u, 0.875));

        float d      = segDistance(pPix, a, b);
        float shade  = mix(1.0, farDim, md.x) * md.y;
        float line   = (1.0 - smoothstep(lineWidth, lineWidth + 1.0, d)) * shade;

        ink  = max(ink, line);
        haze += max(0.0, exp(-d * HAZE_FALL) - HAZE_EDGE) * HAZE_NORM * shade;
    }

    vec3 tint = palette(uv.x * colorSpan + colorPhase);
    vec3 c = compose(bgColor.rgb, tint, ink + haze * glowAmount);
    fragColor = vec4(c, 1.0) * qt_Opacity;
}
