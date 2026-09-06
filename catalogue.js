.pragma library

// What the panel calls things, and how far each slider goes.
//
// Nothing with a number the wallpaper reads lives here. The defaults, the hard
// limits and the preset a formula sets its figure up with are all in the
// background plugin's settings.js, which is the file the shell itself reads;
// Panel.qml imports it directly. What is left here is the two things that are
// genuinely the panel's own: wording written for a panel rather than a
// terminal, and the range a slider sweeps -- which is a matter of taste and is
// deliberately narrower than what the renderer would tolerate.
//
// The order of MOTIFS and of each formula list is the order they appear in.

var MOTIFS = [
  {
    id: "waves",
    label: "Wave field",
    blurb: "A surface of wires, hidden against itself",
    formulas: [
      { id: "membrane",     label: "Membrane",     blurb: "Normal modes of a rectangular drum" },
      { id: "ripples",      label: "Ripples",      blurb: "Circular waves from four points, interfering" },
      { id: "rose",         label: "Rose",         blurb: "Bessel rings times angular petals" },
      { id: "quasicrystal", label: "Quasicrystal", blurb: "Five plane waves: ordered, never periodic" },
      { id: "zone",         label: "Zone plate",   blurb: "A hologram of a point: rings crowding outward" },
      { id: "saddle",       label: "Saddle",       blurb: "The hyperbolic paraboloid, curved yet ruled" }
    ],
    params: [
      { key: "relief",    label: "Relief",      min: 0.0,  max: 0.8,  step: 0.01 },
      { key: "rows",      label: "Wires",       min: 8,    max: 90,   step: 1, integer: true },
      { key: "spread",    label: "Depth span",  min: 0.04, max: 0.45, step: 0.01 },
      { key: "center",    label: "Height",      min: 0.20, max: 0.80, step: 0.01 },
      { key: "depth",     label: "Recession",   min: 0.2,  max: 2.5,  step: 0.05 },
      { key: "focal",     label: "Perspective", min: 0.4,  max: 2.0,  step: 0.05 },
      { key: "line",      label: "Wire width",  min: 0.3,  max: 2.0,  step: 0.05 },
      { key: "roughness", label: "Unevenness",  min: 0.0,  max: 1.0,  step: 0.02 },
      { key: "crest",     label: "Crest light", min: 0.0,  max: 1.2,  step: 0.02 },
      { key: "farDim",    label: "Depth fade",  min: 0.0,  max: 1.0,  step: 0.02 },
      { key: "fadeFar",   label: "Far edge",    min: 0.0,  max: 0.8,  step: 0.02 },
      { key: "glow",      label: "Haze",        min: 0.0,  max: 0.25, step: 0.01 },
      { key: "tempo",     label: "Speed",       min: 0.02, max: 0.9,  step: 0.01 },
      { key: "rest",      label: "Idle energy", min: 0.0,  max: 8.0,  step: 0.1 }
    ]
  },
  {
    id: "lines",
    label: "Line figures",
    blurb: "Straight segments drawing a figure in space",
    formulas: [
      { id: "mystify",     label: "Mystify",         blurb: "Polygons tumbling in a box, trailing their past selves" },
      { id: "lattice",     label: "Lattice",         blurb: "A wireframe grid turning in space" },
      { id: "tesseract",   label: "Tesseract",       blurb: "A hypercube's four-dimensional shadow" },
      { id: "hyperboloid", label: "Ruled surface",   blurb: "Straight lines sweeping a curved surface out of nothing" },
      { id: "stitch",      label: "Curve stitching", blurb: "Chords of a square, all tangent to a parabola" }
    ],
    params: [
      { key: "figures",  label: "Figures",     min: 1,    max: 4,   step: 1, integer: true },
      { key: "nodes",    label: "Points",      min: 3,    max: 12,  step: 1, integer: true },
      { key: "trail",    label: "Trail",       min: 1,    max: 16,  step: 1, integer: true },
      { key: "spacing",  label: "Trail gap",   min: 0.02, max: 0.4, step: 0.01 },
      { key: "spin",     label: "Speed",       min: 0.05, max: 1.2, step: 0.01 },
      { key: "depth",    label: "Perspective", min: 0.0,  max: 1.2, step: 0.02 },
      { key: "line",     label: "Line width",  min: 0.4,  max: 2.5, step: 0.05 },
      { key: "fade",     label: "Trail fade",  min: 0.0,  max: 1.0, step: 0.02 },
      { key: "farDim",   label: "Depth fade",  min: 0.0,  max: 1.0, step: 0.02 },
      { key: "glow",     label: "Haze",        min: 0.0,  max: 0.2, step: 0.01 },
      { key: "scale",    label: "Size",        min: 0.3,  max: 1.4, step: 0.02 },
      { key: "reveal",   label: "Draw on",     min: 0.0,  max: 0.5, step: 0.005 }
    ]
  },
  {
    id: "tunnel",
    label: "Tunnel",
    blurb: "A corridor flown down, bending as it goes",
    formulas: [
      { id: "round",  label: "Pipe",      blurb: "A round bore, rings and ribs, banking as it runs" },
      { id: "square", label: "Corridor",  blurb: "A square section: the one that reads as architecture" },
      { id: "hex",    label: "Honeycomb", blurb: "A hexagonal shaft" },
      { id: "fluted", label: "Fluted",    blurb: "Six flutes down the wall, like a column bored through" },
      { id: "spiral", label: "Helix",     blurb: "The ribs wind as they recede, and the whole thing turns" }
    ],
    params: [
      { key: "speed",  label: "Speed",       min: 0.1,   max: 3.0,  step: 0.05 },
      { key: "bore",   label: "Width",       min: 0.15,  max: 0.80, step: 0.01 },
      { key: "rings",  label: "Rings",       min: 0.5,   max: 6.0,  step: 0.1 },
      { key: "ribs",   label: "Ribs",        min: 3,     max: 40,   step: 1, integer: true },
      { key: "curve",  label: "Bend",        min: 0.0,   max: 1.0,  step: 0.02 },
      { key: "twist",  label: "Twist",       min: -0.30, max: 0.30, step: 0.01 },
      { key: "roll",   label: "Roll",        min: -0.30, max: 0.30, step: 0.01 },
      { key: "line",   label: "Line width",  min: 0.4,   max: 2.5,  step: 0.05 },
      { key: "fog",    label: "Fog",         min: 0.02,  max: 0.40, step: 0.01 },
      { key: "glow",   label: "Far light",   min: 0.0,   max: 1.00, step: 0.02 },
      { key: "center", label: "Height",      min: 0.20,  max: 0.80, step: 0.01 }
    ]
  }
]

// True of the wallpaper whatever it is drawing.
var SHARED = [
  { key: "audio",      label: "Sound drive",  min: 0.0, max: 6.0,  step: 0.1 },
  { key: "audioPunch", label: "Punch",        min: 0.0, max: 1.0,  step: 0.05 },
  { key: "colorDrift", label: "Colour drift", min: 0.0, max: 0.04, step: 0.001 },
  { key: "colorSpan",  label: "Colour span",  min: 0.2, max: 2.0,  step: 0.05 },
  { key: "dim",        label: "Background",   min: 0.3, max: 1.2,  step: 0.02 },
  { key: "fps",        label: "Frame rate",   min: 10,  max: 60,   step: 1, integer: true }
]

function motif(id) {
  for (var i = 0; i < MOTIFS.length; ++i) if (MOTIFS[i].id === id) return MOTIFS[i]
  return MOTIFS[0]
}

function formula(motifId, id) {
  var m = motif(motifId)
  for (var i = 0; i < m.formulas.length; ++i) if (m.formulas[i].id === id) return m.formulas[i]
  return m.formulas[0]
}
