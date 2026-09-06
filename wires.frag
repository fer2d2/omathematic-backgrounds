#version 440

// Pass one of two: where every wire sits.
//
// A wire's position on screen depends only on the column it crosses, never on
// the row -- so evaluating the field once per pixel means computing the same
// numbers 1440 times over. This pass computes them once, into a texture one
// texel wide per screen column and one row per wire, and field.frag reads them
// back. It is the same work as before divided by the height of the screen.
//
// `effect` picks which formula supplies the height, and every formula reads
// the same twelve live coefficients c_j, handed in from QML each frame: an
// amplitude driven by the matching audio band, times cos(w_j t + phase). The
// w_j are mutually irrational in every formula, so no field ever repeats.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float effect;      // 0 membrane, 1 ripples, 2 rose, 3 quasicrystal
    float rows;        // number of wires
    float spread;      // screen height covered by the depth axis
    float relief;      // how tall the waves stand
    float focal;       // perspective strength; smaller = deeper
    float depthSpan;   // how far the field recedes
    float centerY;     // where the field sits on screen
    float roughness;   // seeded unevenness of the wire spacing
    float seed;        // changes the figure without changing its character
    vec2  resolution;  // of the screen, not of this texture
    vec4  modeA;       // c0..c3
    vec4  modeB;       // c4..c7
    vec4  modeC;       // c8..c11
};

const float PI = 3.14159265359;
const int   MAX_ROWS = 96;

// Deterministic per-figure constants. Same seed, same figure, forever.
// A hash with no transcendentals in it. The wire loop runs once per pixel, so
// a single sin() in there costs more than everything else this pass does.
float hash11(float n) {
    float x = fract((n + seed * 37.0) * 0.7548776662);
    x *= x + 33.33;
    x *= x + x;
    return fract(x);
}

// ---------------------------------------------------------------------------
// 1. Membrane — the normal modes of a rectangular drum.
//
//        W = SUM_j c_j . sin(p_j.PI.u) . cos(q_j.PI.d)
//
//    (p,q) ordered by eigenfrequency sqrt(p^2+q^2):
//    (1,0)(1,1)(2,0)(2,1) | (2,2)(3,0)(3,1)(3,2) | (4,0)(4,1)(5,0)(6,0)
//    sin(p.PI.u) for p = 1..6 comes from one sincos by angle addition.
// ---------------------------------------------------------------------------
float hMembrane(float u, float d) {
    float a  = PI * u;
    float s1 = sin(a), c1 = cos(a);
    float s2 = s1 * c1 + c1 * s1,  c2 = c1 * c1 - s1 * s1;
    float s3 = s2 * c1 + c2 * s1,  c3 = c2 * c1 - s2 * s1;
    float s4 = s3 * c1 + c3 * s1,  c4 = c3 * c1 - s3 * s1;
    float s5 = s4 * c1 + c4 * s1,  c5 = c4 * c1 - s4 * s1;
    float s6 = s5 * c1 + c5 * s1;

    float k1 = cos(PI * d);
    float k2 = 2.0 * k1 * k1 - 1.0;

    float w0 = modeA.x * s1 + modeA.z * s2 + modeB.y * s3
             + modeC.x * s4 + modeC.z * s5 + modeC.w * s6;
    float w1 = modeA.y * s1 + modeA.w * s2 + modeB.z * s3 + modeC.y * s4;
    float w2 = modeB.x * s2 + modeB.w * s3;
    return w0 + k1 * w1 + k2 * w2;
}

// ---------------------------------------------------------------------------
// 2. Ripples — circular waves spreading from four seeded points.
//
//        W = SUM_i [ a_i.cos(k_i.r_i) + b_i.sin(k_i.r_i) ],   r_i = |P - P_i|
//
//    a_i and b_i are two coefficients oscillating at different eigenfrequen-
//    cies, so their resultant phase drifts and the rings travel outward.
// ---------------------------------------------------------------------------
float hRipples(vec2 p) {
    float w = 0.0;
    for (int i = 0; i < 4; ++i) {
        float fi = float(i);
        vec2  src = vec2(hash11(fi + 3.0) * 3.0 - 1.5, hash11(fi + 9.0) * 2.0 - 1.0);
        float k   = 9.0 + 13.0 * hash11(fi + 21.0);
        float r   = length(p - src);
        float a   = i == 0 ? modeA.x : (i == 1 ? modeA.y : (i == 2 ? modeA.z : modeA.w));
        float b   = i == 0 ? modeB.x : (i == 1 ? modeB.y : (i == 2 ? modeB.z : modeB.w));
        w += a * cos(k * r) + b * sin(k * r);
    }
    return w * 0.8;
}

// ---------------------------------------------------------------------------
// 3. Rose — a circular drum: angular modes times a radial profile.
//
//        W = s(k.r) . SUM_m c_m.cos(m.theta)  +  SUM_n c_n . s(n.k.r)
//
//    s(x) = sin(x)/x is the shape a round membrane's fundamental takes, and
//    stands in for J_0 without the Bessel machinery. The cos(m.theta) terms
//    are what turn concentric rings into petals.
// ---------------------------------------------------------------------------
// The asymptotic form of the Bessel function J_0, which is the radial profile
// of a circular drum's modes: a cosine whose amplitude falls as 1/sqrt(r).
float bessel0(float x) {
    return cos(x - 0.7853981634) * inversesqrt(max(x, 1.2));
}

float hRose(vec2 p) {
    float r  = length(p);
    float th = atan(p.y, p.x);
    float k  = 6.5;

    float petals = modeA.x * cos(th)
                 + modeA.y * cos(2.0 * th)
                 + modeA.z * cos(3.0 * th)
                 + modeA.w * cos(4.0 * th)
                 + modeB.x * cos(5.0 * th)
                 + modeB.y * cos(6.0 * th);

    float rings = modeB.z * bessel0(k * r)
                + modeB.w * bessel0(1.8 * k * r)
                + modeC.x * bessel0(2.6 * k * r)
                + modeC.y * bessel0(3.4 * k * r)
                + modeC.z * bessel0(4.2 * k * r)
                + modeC.w * bessel0(5.0 * k * r);

    return bessel0(k * r) * petals * 2.6 + rings * 1.8;
}

// ---------------------------------------------------------------------------
// 4. Quasicrystal — five plane waves, evenly spread in direction.
//
//        W = SUM_j c_j . cos(k.(P . n_j) + phi_j),   n_j at angle j.PI/5
//
//    Five-fold symmetry cannot tile the plane, so the interference is
//    aperiodic: the pattern is ordered everywhere and periodic nowhere. It is
//    the same construction that projects to a Penrose tiling.
// ---------------------------------------------------------------------------
float hQuasi(vec2 p) {
    float w = 0.0;
    for (int j = 0; j < 5; ++j) {
        float ang = float(j) * PI / 5.0;
        vec2  n   = vec2(cos(ang), sin(ang));
        float t   = dot(p, n);
        float a   = j == 0 ? modeA.x : (j == 1 ? modeA.y : (j == 2 ? modeA.z : (j == 3 ? modeA.w : modeB.x)));
        float b   = j == 0 ? modeB.y : (j == 1 ? modeB.z : (j == 2 ? modeB.w : (j == 3 ? modeC.x : modeC.y)));
        w += a * cos(11.0 * t) + b * cos(17.3 * t + 1.4);
    }
    return w * 0.75;
}

// ---------------------------------------------------------------------------
// 5. Zone plate -- rings whose spacing tightens with the square of the radius.
//
//        W = SUM_j c_j . cos(k_j . r^2)
//
//    It is the interference figure a point source makes with a flat reference
//    wave: a hologram of a single point, and the pattern etched into a Fresnel
//    lens. The quadratic phase is why the rings crowd towards the edge.
// ---------------------------------------------------------------------------
float hZone(vec2 p) {
    float r2 = dot(p, p);
    return (modeA.x * cos(3.1 * r2)
          + modeA.z * cos(5.7 * r2 + 1.1)
          + modeB.y * cos(9.3 * r2 + 2.3)
          + modeC.x * cos(14.6 * r2 + 0.7)) * 1.5;
}

// ---------------------------------------------------------------------------
// 6. Saddle -- the hyperbolic paraboloid, x^2 - y^2.
//
//        W = SUM_j c_j . cos(k_j . (x^2 - y^2))
//
//    Its level sets are hyperbolas, so the crests run out to the corners in
//    four arms and cross at right angles through the middle. Curved everywhere
//    yet ruled: straight lines lie flat on it in two directions.
// ---------------------------------------------------------------------------
float hSaddle(vec2 p) {
    float h = p.x * p.x - p.y * p.y;
    return (modeA.x * cos(2.4 * h)
          + modeA.w * cos(4.3 * h + 1.7)
          + modeB.z * cos(7.1 * h + 0.4)
          + modeC.y * cos(11.0 * h + 2.6)) * 1.4;
}

float heightAt(float u, float d) {
    if (effect < 0.5) return hMembrane(u, d);
    vec2 p = vec2((u - 0.5) * 3.0, d * 2.0 - 1.0);
    if (effect < 1.5) return hRipples(p);
    if (effect < 2.5) return hRose(p);
    if (effect < 3.5) return hQuasi(p);
    if (effect < 4.5) return hZone(p);
    return hSaddle(p);
}


// y is packed to 16 bits over [-1, 2] so wires above and below the screen keep
// occluding correctly, and the slope is stored as sin(angle) -- bounded, and
// exactly the factor the line test needs.
float enc16(float v) {
    return floor(clamp(v, 0.0, 1.0) * 65535.0 + 0.5);
}

vec4 bytes(float a, float b) {
    return vec4(floor(a / 256.0), a - floor(a / 256.0) * 256.0,
                floor(b / 256.0), b - floor(b / 256.0) * 256.0) / 255.0;
}

// This column's top and bottom, in the same [-1, 2] scale as a wire's y.
vec4 packBounds(float lo, float hi) {
    return bytes(enc16((lo + 1.0) / 3.0), enc16((hi + 1.0) / 3.0));
}

vec4 pack(float y, float s) {
    return bytes(enc16((y + 1.0) / 3.0), enc16(s * 0.5 + 0.5));
}

// One wire's position on screen, for a given column.
float wireY(float fi, float px, float invRows, out float sc) {
    float jitter = (hash11(fi) - 0.5) * roughness * invRows * 2.0;
    float v = -1.0 + 2.0 * fi * invRows + jitter;
    float d = (v + 1.0) * 0.5;
    sc = focal / (focal + d * depthSpan);
    float u = 0.5 + (px - 0.5) / sc;
    return centerY - v * spread * sc - relief * heightAt(u, d) * sc;
}

void main() {
    int   rowCount = int(rows);
    float invRows  = 1.0 / max(float(rowCount - 1), 1.0);

    float px  = qt_TexCoord0.x;
    float row = floor(qt_TexCoord0.y * (rows + 1.0));

    // The last row is not a wire: it is this column's exact top and bottom.
    // A bound taken from the coefficients has to assume every mode peaks at
    // once and ends up covering the whole screen; this one is tight, so most
    // pixels can skip the wire loop entirely.
    if (row >= rows) {
        float lo =  1e9, hi = -1e9, sc2;
        for (int i = 0; i < MAX_ROWS; ++i) {
            if (i >= rowCount) break;
            float yy = wireY(float(i), px, invRows, sc2);
            lo = min(lo, yy);
            hi = max(hi, yy);
        }
        fragColor = packBounds(lo, hi);
        return;
    }

    float fi = row;
    float jitter = (hash11(fi) - 0.5) * roughness * invRows * 2.0;
    float v = -1.0 + 2.0 * fi * invRows + jitter;
    float d = (v + 1.0) * 0.5;

    float sc = focal / (focal + d * depthSpan);
    float u  = 0.5 + (px - 0.5) / sc;

    float W = heightAt(u, d);
    float y = centerY - v * spread * sc - relief * W * sc;

    // This pass is exactly one texel per screen column, so the rasteriser's
    // derivative along x is the wire's slope between neighbouring columns.
    float slope = dFdx(y) * resolution.y;
    fragColor = pack(y, slope * inversesqrt(1.0 + slope * slope));
}
