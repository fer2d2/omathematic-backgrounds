#version 440

// Pass one of two, for figures made of straight lines.
//
// Every segment's two endpoints are the same for the whole screen, so they are
// worked out once here -- one column of texels per segment -- and lines.frag
// only reads them back. Nothing in this pass depends on the pixel being drawn.
//
// Four texels per segment:
//   row 0  the segment's bounding box, one byte per side. Coarse on purpose:
//          it is only used to reject, and it lets a pixel dismiss a segment
//          with a single fetch instead of four.
//   row 1  first endpoint, 16 bits each
//   row 2  second endpoint
//   row 3  depth and brightness
//
// The figures are closed form in t. Nothing integrates, nothing accumulates,
// so a trail is just the same figure evaluated at t - k.spacing, and the
// wallpaper can be paused and resumed without drift.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float formula;    // 0 mystify 1 lattice 2 tesseract
                      // 3 hyperboloid 4 stitch
    float clock;      // seconds
    float figures;
    float nodes;
    float trail;
    float spacing;    // seconds between the ghosts of the trail
    float spin;
    float persp;      // how much perspective
    float fade;       // how fast the trail dims
    float seed;
    float count;      // segments actually in use
    float figureScale;// how much of the screen a figure fills
    float reveal;     // cycles per second at which the lines draw themselves on
    float audioLevel;
    vec2  resolution;
};

const float PI  = 3.14159265359;
const float TAU = 6.28318530718;

float hash11(float n) {
    float x = fract((n + seed * 37.0) * 0.7548776662);
    x *= x + 33.33;
    x *= x + x;
    return fract(x);
}

// A point bouncing between two walls is a triangle wave: reflection needs no
// state, so a vertex's whole future is a closed-form function of the clock.
float bounce(float phase) {
    return abs(fract(phase) * 2.0 - 1.0);
}

// Rotate about the three axes; the rates are irrational multiples of each
// other so the figure never comes back to the same attitude.
vec3 turn(vec3 p, float t) {
    float a = t * 0.7, b = t * 0.5177, c = t * 0.3129;
    float sa = sin(a), ca = cos(a);
    float sb = sin(b), cb = cos(b);
    float sc = sin(c), cc = cos(c);
    p = vec3(p.x, p.y * ca - p.z * sa, p.y * sa + p.z * ca);
    p = vec3(p.x * cb + p.z * sb, p.y, -p.x * sb + p.z * cb);
    return vec3(p.x * cc - p.y * sc, p.x * sc + p.y * cc, p.z);
}

// A polygon corner tumbling inside a unit box.
vec3 mystifyNode(float fig, float node, float t) {
    float k = fig * 32.0 + node;
    vec3 p0 = vec3(hash11(k + 1.0), hash11(k + 11.0), hash11(k + 21.0));
    vec3 v  = vec3(hash11(k + 31.0), hash11(k + 41.0), hash11(k + 51.0)) * 0.6 + 0.25;
    return vec3(bounce(p0.x + v.x * t), bounce(p0.y + v.y * t), bounce(p0.z + v.z * t));
}

// One corner of a cubic grid, turning as a body.
vec3 latticeNode(float index, float side, float t) {
    float n  = max(side, 2.0);
    float ix = mod(index, n);
    float iy = mod(floor(index / n), n);
    float iz = floor(index / (n * n));
    vec3 p = (vec3(ix, iy, iz) / (n - 1.0) - 0.5) * 0.72;
    return turn(p, t) + 0.5;
}

float latticeSide() { return clamp(floor(nodes / 3.0) + 1.0, 2.0, 4.0); }
float ruledLines()  { return clamp(floor(nodes) * 4.0, 16.0, 96.0); }

// A ruled surface: every point of it lies on a straight line lying wholly
// within it, so the curved shape appears out of nothing but straight segments.
//
// Join point i of a circle to point i + skew of the circle below it. At skew 0
// the lines are a cylinder's sides; as the skew opens they sweep a hyperboloid
// of one sheet, pinching to a cone at half a turn and opening out again. The
// waist is never drawn -- it is the envelope of the lines, which is what makes
// the figure read as a solid surface.
vec3 hyperboloidNode(float i, float total, float end, float t) {
    float skew = PI * (0.5 + 0.5 * sin(t * 0.55));
    float a = TAU * i / total + (end > 0.5 ? skew : 0.0);
    float z = (end > 0.5 ? -1.0 : 1.0) * 0.40;
    vec3 p = vec3(cos(a) * 0.42, z, sin(a) * 0.42);
    return turn(p, t * 0.5) + 0.5;
}

// Curve stitching: join point j of one side of a square to point n-1-j of the
// next. No line is curved, yet the parabola they are all tangent to is plain
// to see. Four sides, four parabolas, and the square turning in space.
vec3 stitchNode(float side, float j, float n, float end, float t) {
    float u = (end > 0.5 ? (n - 1.0 - j) : j) / max(n - 1.0, 1.0);
    float s = mod(side + (end > 0.5 ? 1.0 : 0.0), 4.0);
    vec2 c;
    if (s < 0.5)      c = vec2(-0.5 + u, -0.5);
    else if (s < 1.5) c = vec2( 0.5, -0.5 + u);
    else if (s < 2.5) c = vec2( 0.5 - u,  0.5);
    else              c = vec2(-0.5,  0.5 - u);
    float depth = 0.22 * sin(t * 0.6 + s * 1.57);
    return turn(vec3(c.x * 0.92, c.y * 0.92, depth), t * 0.45) + 0.5;
}
// A tesseract: sixteen corners at every combination of +-1 in four axes,
// turned in two independent planes of 4-space at once. The shadow a rotating
// hypercube casts into three dimensions is the whole point of the figure --
// edges appear to pass through each other because in 4D they never meet.
vec3 tesseractNode(float v, float t) {
    vec4 q = vec4(mod(v, 2.0), mod(floor(v / 2.0), 2.0),
                  mod(floor(v / 4.0), 2.0), floor(v / 8.0)) * 2.0 - 1.0;

    float a = t * 0.55, b = t * 0.37;
    float sa = sin(a), ca = cos(a);
    float sb = sin(b), cb = cos(b);
    q = vec4(q.x * ca - q.w * sa, q.y, q.z, q.x * sa + q.w * ca);  // xw plane
    q = vec4(q.x, q.y * cb - q.z * sb, q.y * sb + q.z * cb, q.w);  // yz plane

    // 4D to 3D: the fourth axis becomes distance, so the inner cube is the
    // one further away along w.
    vec3 p = q.xyz / (2.6 - q.w);
    return turn(p * 0.52, t * 0.21) + 0.5;
}

// Endpoints of segment `i`, plus its depth and how bright it should be.
void segment(float i, out vec2 a, out vec2 b, out float depth, out float bright) {
    float perFigure = max(1.0, floor(count / max(figures, 1.0)));
    float fig       = min(floor(i / perFigure), figures - 1.0);
    float local     = i - fig * perFigure;

    float edges = max(1.0, floor(perFigure / max(trail, 1.0)));
    float k     = min(floor(local / edges), trail - 1.0);   // which ghost
    float e     = local - k * edges;                        // which edge

    float t = clock * spin * (1.0 + 0.35 * audioLevel) - k * spacing;

    vec3 p, q;
    if (formula >= 0.5 && formula < 1.5) {
        // A grid's edges join neighbours along one axis. Walking the index as
        // (axis, position) is what makes it read as a body rather than a cloud
        // of unconnected points.
        float n    = latticeSide();
        float per  = (n - 1.0) * n * n;
        float axis = min(floor(e / max(per, 1.0)), 2.0);
        float r    = e - axis * per;

        float along = mod(r, n - 1.0);
        float rest  = floor(r / (n - 1.0));
        float u1    = mod(rest, n);
        float u2    = floor(rest / n);

        float ix, iy, iz, step;
        if (axis < 0.5)      { ix = along; iy = u1;    iz = u2;    step = 1.0; }
        else if (axis < 1.5) { iy = along; ix = u1;    iz = u2;    step = n;   }
        else                 { iz = along; ix = u1;    iy = u2;    step = n * n; }

        float start = ix + iy * n + iz * n * n;
        p = latticeNode(start, n, t);
        q = latticeNode(start + step, n, t);
    } else if (formula >= 1.5 && formula < 2.5) {
        // A tesseract's edges are the pairs of vertices differing in one bit,
        // eight per bit. Insert a zero at that bit and the pair falls out.
        float bit = floor(e / 8.0);
        float j   = mod(e, 8.0);
        float pw  = pow(2.0, bit);
        float v0  = mod(j, pw) + floor(j / pw) * pw * 2.0;
        p = tesseractNode(v0, t);
        q = tesseractNode(v0 + pw, t);
    } else if (formula >= 2.5 && formula < 3.5) {
        float total = ruledLines();
        p = hyperboloidNode(e, total, 0.0, t);
        q = hyperboloidNode(e, total, 1.0, t);
    } else if (formula >= 3.5) {
        float n    = max(4.0, floor(nodes) * 2.0);
        float side = floor(e / n);
        float j    = mod(e, n);
        p = stitchNode(side, j, n, 0.0, t);
        q = stitchNode(side, j, n, 1.0, t);
    } else {
        p = mystifyNode(fig, e, t);
        q = mystifyNode(fig, mod(e + 1.0, nodes), t);
    }

    // Perspective: nearer parts of the figure read larger. The figure is
    // fitted to the shorter side of the screen, so it stays the same shape and
    // stays on screen whether the monitor is landscape or portrait.
    float aspect = resolution.x / resolution.y;
    float fx = min(1.0, 1.0 / aspect);
    float fy = min(1.0, aspect);
    float sp = figureScale / (1.0 + persp * (p.z - 0.5));
    float sq = figureScale / (1.0 + persp * (q.z - 0.5));
    a = vec2(0.5 + (p.x - 0.5) * sp * fx, 0.5 + (p.y - 0.5) * sp * fy);
    b = vec2(0.5 + (q.x - 0.5) * sq * fx, 0.5 + (q.y - 0.5) * sq * fy);

    depth  = (p.z + q.z) * 0.5;
    // The leading figure is brightest; the ghosts behind it fall away.
    bright = pow(max(0.0, 1.0 - k / max(trail, 1.0)), 1.0 + fade * 3.0);

    // Draw the figure on one line at a time, then start over. The surface is
    // never more legible than while it is being built.
    if (reveal > 0.0) {
        float head = fract(clock * reveal) * (count * 1.18);
        bright *= clamp((head - i) * 0.16, 0.0, 1.0);
    }
}

float enc16(float v) { return floor(clamp(v, 0.0, 1.0) * 65535.0 + 0.5); }
vec4  bytes(float x, float y) {
    return vec4(floor(x / 256.0), x - floor(x / 256.0) * 256.0,
                floor(y / 256.0), y - floor(y / 256.0) * 256.0) / 255.0;
}
vec4 packPoint(vec2 p) {
    return bytes(enc16((p.x + 0.5) / 2.0), enc16((p.y + 0.5) / 2.0));
}

void main() {
    float i   = floor(qt_TexCoord0.x * count);
    float row = floor(qt_TexCoord0.y * 4.0);

    vec2 a, b;
    float depth, bright;
    segment(min(i, count - 1.0), a, b, depth, bright);

    if (row < 0.5) {
        vec2 lo = min(a, b), hi = max(a, b);
        fragColor = vec4(clamp((lo.x + 0.5) / 2.0, 0.0, 1.0),
                         clamp((lo.y + 0.5) / 2.0, 0.0, 1.0),
                         clamp((hi.x + 0.5) / 2.0, 0.0, 1.0),
                         clamp((hi.y + 0.5) / 2.0, 0.0, 1.0));
    } else if (row < 1.5) {
        fragColor = packPoint(a);
    } else if (row < 2.5) {
        fragColor = packPoint(b);
    } else {
        fragColor = vec4(clamp(depth, 0.0, 1.0), clamp(bright, 0.0, 1.0), 0.0, 1.0);
    }
}
