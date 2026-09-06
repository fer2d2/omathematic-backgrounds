.pragma library

// Normal modes of a rectangular membrane, ordered by eigenfrequency.
// Index j -> (p, q); the shader's mode grouping depends on this exact order.
//   0:(1,0) 1:(1,1) 2:(2,0) 3:(2,1) 4:(2,2)  5:(3,0)
//   6:(3,1) 7:(3,2) 8:(4,0) 9:(4,1) 10:(5,0) 11:(6,0)
var P = [1, 1, 2, 2, 2, 3, 3, 3, 4, 4, 5, 6]
var Q = [0, 1, 0, 1, 2, 0, 1, 2, 0, 1, 0, 0]
var COUNT = 12

var PHI = 0.6180339887498949

// Small deterministic PRNG, so one seed always yields the same figure.
function mulberry32(a) {
  return function () {
    a |= 0; a = (a + 0x6D2B79F5) | 0
    var t = Math.imul(a ^ (a >>> 15), 1 | a)
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296
  }
}

// Everything about a figure that does not change frame to frame.
function build(seed) {
  var rnd = mulberry32(Math.floor(seed * 104729) >>> 0)
  var st = { omega: [], rest: [], gain: [], phase: [], bw: [], bp: [] }
  var total = 0

  for (var j = 0; j < COUNT; ++j) {
    var n2 = P[j] * P[j] + Q[j] * Q[j]

    // The membrane's own spectrum. These square roots are mutually irrational,
    // so the superposition is quasiperiodic: it never returns to a past state.
    st.omega.push(Math.sqrt(n2))

    // Resting excitation falls off with mode number, the way a struck surface
    // holds most of its energy in the low modes.
    var rest = Math.pow(n2, -0.75)
    st.rest.push(rest)
    total += rest

    // Sound is spread more evenly, so treble still shows as fine ripple.
    st.gain.push(Math.pow(n2, -0.35))

    st.phase.push(rnd() * 2 * Math.PI)
    // Breathing rates off a golden-ratio ladder: also mutually incommensurate.
    st.bw.push(0.05 + 0.09 * ((j * PHI) % 1))
    st.bp.push(rnd() * 2 * Math.PI)
  }

  for (var k = 0; k < COUNT; ++k) st.rest[k] /= total
  return st
}

function emptyCoefficients() {
  var a = []
  for (var i = 0; i < COUNT; ++i) a.push(0)
  return a
}

// Live coefficient of every mode: what it does on its own, plus what the sound
// does to it. Twelve numbers, written into `out` rather than into a fresh array:
// this runs on every frame of every session, and the garbage adds up.
//
// The two are added, not multiplied, and that is the whole difference between a
// figure that answers to music and one that merely gets bigger during it. The
// resting motion is an amplitude times the mode's own slow oscillation. If the
// sound went inside that amplitude -- as it used to -- then every beat would be
// gated by whatever phase the mode happened to be passing through, and a mode
// near its zero crossing would swallow the beat whole. Modes here oscillate
// with periods of five to thirty seconds, so that gate is shut about as often
// as it is open.
//
// Outside the carrier, each mode is a needle: its own standing pattern, its
// height following its own band. Twelve patterns, twelve needles.
//
// `punch` mixes what the sound is measured by. At 0 it is the band's level,
// which while music plays is nearly a constant and reads as a surface held
// permanently large. At 1 it is `pulse`, how far the band is above its own
// recent normal -- the attack, not the volume. A struck membrane answers to
// the strike, so this is also the more honest of the two.
function coefficients(out, st, t, tempo, restLevel, audioGain, bands, pulse, punch) {
  var mix = (typeof punch === "number") ? Math.max(0, Math.min(1, punch)) : 0
  for (var j = 0; j < COUNT; ++j) {
    var breath = 0.55 + 0.45 * Math.sin(st.bw[j] * t + st.bp[j])
    var amp = restLevel * st.rest[j] * breath
    var c = amp * Math.cos(st.omega[j] * tempo * t + st.phase[j])

    if (bands && bands.length > j) {
      var lvl = bands[j]
      var hit = (pulse && pulse.length > j) ? pulse[j] : lvl
      c += audioGain * st.gain[j] * (lvl + (hit - lvl) * mix)
    }
    out[j] = c
  }
  return out
}

// ---------------------------------------------------------------------------
// The fields on offer. Each one reads the same twelve coefficients but lays
// them out over a different geometry, and each wants the camera set up
// differently -- a rectangular sheet reads best seen almost edge-on, circular
// fields need a higher angle or the rings project to invisible slivers.
// ---------------------------------------------------------------------------
var FORMULAS = [
  { id: "membrane",     index: 0, label: "Membrane",     blurb: "Normal modes of a rectangular drum" },
  { id: "ripples",      index: 1, label: "Ripples",      blurb: "Circular waves from four points, interfering" },
  { id: "rose",         index: 2, label: "Rose",         blurb: "Circular drum: Bessel rings times angular petals" },
  { id: "quasicrystal", index: 3, label: "Quasicrystal", blurb: "Five plane waves; ordered everywhere, periodic nowhere" },
  { id: "zone",         index: 4, label: "Zone plate",   blurb: "A hologram of a single point: rings crowding outward" },
  { id: "saddle",       index: 5, label: "Saddle",       blurb: "The hyperbolic paraboloid, curved yet ruled" }
]

// Straight-segment figures, drawn by segments.frag and lines.frag.
var LINE_FORMULAS = [
  { id: "mystify",     index: 0 },
  { id: "lattice",     index: 1 },
  { id: "tesseract",   index: 2 },
  { id: "hyperboloid", index: 3 },
  { id: "stitch",      index: 4 }
]

// The tunnel's formulas pick the cross-section of the bore. `spiral` shares the
// round one and differs only in its preset -- a formula is a way of setting a
// motif up, and a heavily twisted pipe is a different figure from a straight
// one whatever its metric.
var TUNNEL_FORMULAS = [
  { id: "round",  index: 0 },
  { id: "square", index: 1 },
  { id: "hex",    index: 2 },
  { id: "fluted", index: 3 },
  { id: "spiral", index: 0 }
]

function tunnelFormulaIndex(id) {
  for (var i = 0; i < TUNNEL_FORMULAS.length; ++i)
    if (TUNNEL_FORMULAS[i].id === id) return TUNNEL_FORMULAS[i].index
  return 0
}

function lineFormulaIndex(id) {
  for (var i = 0; i < LINE_FORMULAS.length; ++i)
    if (LINE_FORMULAS[i].id === id) return LINE_FORMULAS[i].index
  return 0
}

// How many segments a figure needs. The shader walks exactly this many, and
// the endpoint texture is exactly this wide, so the two must agree.
function segmentCount(id, figures, nodes, trail) {
  var f = Math.max(1, Math.round(figures))
  var n = Math.max(3, Math.round(nodes))
  var t = Math.max(1, Math.round(trail))
  if (id === "lattice") {
    var side = Math.min(4, Math.max(2, Math.floor(n / 3) + 1))
    return 3 * (side - 1) * side * side
  }
  if (id === "tesseract") return Math.min(192, 32 * t)
  // A ruled surface is one segment per line; the surface is their envelope.
  if (id === "hyperboloid") return Math.min(192, Math.min(96, Math.max(16, n * 4)) * t)
  if (id === "stitch") return Math.min(192, 4 * Math.max(4, n * 2) * t)
  return Math.min(192, f * n * t)
}

function formulaIndex(id) {
  for (var i = 0; i < FORMULAS.length; ++i) if (FORMULAS[i].id === id) return FORMULAS[i].index
  return 0
}
