.pragma library

// Every knob of the wallpaper, and the rule for reading one.
//
// This lives apart from WaveSettings.qml because two very different programs
// need it. The shell reads the settings through a Quickshell FileView that
// watches the file; the still renderer runs under plain `qml`, where none of
// Quickshell exists, and is handed the same text on the command line. Both
// resolve a key through the functions here, so the frame in the picker is the
// frame the wallpaper draws and cannot drift from it again.
//
// The settings are in two layers, because a motif's parameters only mean
// something inside that motif: "rows" is a count of wires and says nothing
// about a figure made of straight segments. So each motif keeps its own
// section, and switching between them leaves the other's settings untouched.
//
//   shared   things true of the wallpaper whatever it is drawing:
//            paused, frame rate, sound, colour, theme behaviour
//   motif    one section per figure type, holding that type's parameters
//            and which of its formulas is selected

var SHARED = {
  // Which figure type is drawn: waves | lines | tunnel
  "motif":      "waves",

  // Stop the animation dead. Nothing is redrawn while this is true, so the
  // wallpaper costs exactly what a still image costs.
  "paused":     false,

  "fps":        30,     // redraw rate

  "audio":      2.2,    // how hard the spectrum drives the figure; 0 = off
  "audioDecay": 0.22,   // 0 = frozen, 1 = no smoothing
  // What the sound is measured by: 0 = the band's level, which while music
  // plays is nearly a constant; 1 = how far the band is above its own recent
  // normal, which is the beat. The needle of a VU meter measures the second.
  "audioPunch": 0.80,
  "audioSource": "all", // all | default | a PipeWire monitor node name

  "dim":        0.80,   // background darkening relative to the theme
  // The gradient is a loop through the theme's colours; colorDrift is how
  // fast it walks, colorSpan how much of it one screen width shows.
  "colorDrift": 0.006,
  "colorSpan":  0.75,

  // "theme" follows the active Omarchy theme. Otherwise give explicit hex
  // strings in background/left/right.
  "palette":    "theme",
  "background": "",
  "left":       "",
  "right":      "",

  // Re-select this wallpaper after a theme change, rendered in the new
  // theme's colours. Read by the theme-set hook, not by the shell.
  "keepOnThemeChange": true
}

var MOTIFS = {
  // A surface of wires, hidden against itself.
  "waves": {
    "formula":   "membrane",  // membrane | ripples | rose | quasicrystal | zone | saddle
    "rows":      36,    // number of wires
    "spread":    0.17,  // screen height covered by the depth axis
    "relief":    0.30,  // how tall the waves stand
    "focal":     0.90,  // perspective; smaller = deeper
    "depth":     1.10,  // how far the surface recedes
    "center":    0.52,  // where it sits, 0 = top, 1 = bottom
    "line":      0.80,  // wire half-width in pixels at the near edge
    "roughness": 0.25,  // seeded unevenness of the wire spacing
    "seed":      1.0,   // changes the figure, keeps its character
    "farDim":    0.25,  // brightness of the farthest wire
    "glow":      0.05,  // haze around the surface
    "crest":     0.45,  // how much crests outshine troughs
    "fadeFar":   0.30,  // fraction of far wires that dissolve into the air
    "tempo":     0.21,  // speed of the modal oscillation
    "rest":      3.0    // excitation when nothing is playing
  },

  // Straight segments drawing a figure in space.
  "lines": {
    "formula":   "mystify",   // mystify | lattice | tesseract
                              //   | hyperboloid | stitch
    "figures":   2,     // how many independent figures
    "nodes":     5,     // points per figure
    "scale":     0.86,  // how much of the screen a figure fills
    "trail":     9,     // how many past positions stay on screen
    "spacing":   0.11,  // seconds between the ghosts of the trail
    "line":      1.0,   // segment half-width in pixels
    "spin":      0.35,  // speed
    "depth":     0.55,  // how much perspective there is
    "seed":      1.0,
    "farDim":    0.30,  // brightness of the farthest segment
    "glow":      0.03,
    "fade":      0.65,  // how fast the trail dims behind the leading figure
    "reveal":    0.0    // cycles per second at which the lines draw on; 0 = all at once
  },

  // A tunnel flown down. No geometry: the wall a pixel looks at is found in
  // closed form, so this motif is the cheapest of the three.
  "tunnel": {
    "formula":   "round",  // round | square | hex | fluted | spiral
    "speed":     0.24,  // how fast the tunnel comes at you
    "bore":      0.35,  // apparent width of the mouth
    "rings":     2.50,  // rings per unit of depth
    "ribs":      16,    // ribs round the wall
    "twist":     0.02,  // turns of the ribs per unit of depth
    "roll":      0.02,  // turns per second of the whole tunnel
    "curve":     0.45,  // how far the axis wanders off straight
    "line":      1.00,  // line half-width in pixels
    "fog":       0.18,  // how fast depth swallows the light
    "glow":      0.08,  // light at the far end
    "center":    0.50,  // where the vanishing point sits, 0 = top, 1 = bottom
    "seed":      1.0
  }
}

// How a formula sets its figure up.
//
// A formula is a preset within a motif, so picking one moves the camera as well
// as the shape: a rectangular sheet reads best seen almost edge-on, the
// circular fields need a higher angle or their rings project to invisible
// slivers, and leaving the last formula's setup makes a new one look wrong.
//
// Applied by whatever switches formula -- the bar panel and the `omathematic`
// command both -- which is exactly why the numbers are here and not in either
// of them. They are the same numbers for both, and there is one place to
// change them.
var PRESETS = {
  "waves": {
    "membrane":     { "rows": 36, "spread": 0.17, "relief": 0.30, "focal": 0.90, "depth": 1.10, "center": 0.52 },
    "ripples":      { "rows": 50, "spread": 0.28, "relief": 0.20, "focal": 1.00, "depth": 1.00, "center": 0.50 },
    "rose":         { "rows": 50, "spread": 0.28, "relief": 0.20, "focal": 1.00, "depth": 1.00, "center": 0.50 },
    "quasicrystal": { "rows": 50, "spread": 0.28, "relief": 0.18, "focal": 1.00, "depth": 1.00, "center": 0.50 },
    "zone":         { "rows": 54, "spread": 0.30, "relief": 0.16, "focal": 1.00, "depth": 1.00, "center": 0.50 },
    "saddle":       { "rows": 50, "spread": 0.28, "relief": 0.20, "focal": 1.00, "depth": 1.00, "center": 0.50 }
  },
  "lines": {
    "mystify":     { "figures": 2, "nodes": 5,  "trail": 9, "spacing": 0.11, "spin": 0.35, "depth": 0.55 },
    "lattice":     { "figures": 1, "nodes": 9,  "trail": 1, "spin": 0.22, "depth": 0.75 },
    "tesseract":   { "figures": 1, "nodes": 4,  "trail": 1, "spin": 0.30, "depth": 0.55 },
    "hyperboloid": { "figures": 1, "nodes": 14, "trail": 1, "spin": 0.30, "depth": 0.55, "reveal": 0.09, "scale": 0.90 },
    "stitch":      { "figures": 1, "nodes": 11, "trail": 1, "spin": 0.28, "depth": 0.45, "reveal": 0.11, "scale": 0.95 }
  },
  "tunnel": {
    "round":  { "bore": 0.35, "rings": 2.5, "ribs": 16, "twist": 0.02, "roll": 0.02,  "curve": 0.45, "speed": 0.24 },
    "square": { "bore": 0.32, "rings": 2.5, "ribs": 8,  "twist": 0.0,  "roll": 0.0,   "curve": 0.40, "speed": 0.24 },
    "hex":    { "bore": 0.32, "rings": 2.5, "ribs": 12, "twist": 0.0,  "roll": 0.015, "curve": 0.40, "speed": 0.24 },
    "fluted": { "bore": 0.34, "rings": 2.2, "ribs": 18, "twist": 0.03, "roll": 0.03,  "curve": 0.40, "speed": 0.27 },
    "spiral": { "bore": 0.35, "rings": 2.0, "ribs": 14, "twist": 0.12, "roll": 0.04,  "curve": 0.35, "speed": 0.30 }
  }
}

// The motif a formula belongs to, so naming a formula is enough to switch to it.
function motifOfFormula(id) {
  for (var m in PRESETS)
    if (id in PRESETS[m]) return m
  return ""
}

// A formula applied: the name, and the setup that goes with it.
function applyFormula(section, motif, id) {
  section["formula"] = id
  var preset = PRESETS[motif] ? PRESETS[motif][id] : null
  if (preset)
    for (var k in preset) section[k] = preset[k]
  return section
}

// Hard limits, not preferences. A value outside these does not make an ugly
// figure, it makes a broken one: the shaders carry fixed-size loops and a row
// count past MAX_ROWS would leave the field's own bounding box computed from
// the wires it managed to walk. The panel's slider ranges are narrower and are
// a matter of taste; these are the edge of what the renderer can honour.
var LIMITS = {
  "fps":        [1, 240],
  "rows":       [2, 96],     // MAX_ROWS in wires.frag and field.frag
  "figures":    [1, 16],
  "nodes":      [3, 64],
  "trail":      [1, 64],
  "ribs":       [2, 256],
  "rings":      [0.05, 64],
  "bore":       [0.01, 4],
  "fog":        [0.001, 4],
  "audio":      [0, 64],
  "audioDecay": [0.001, 1],
  "audioPunch": [0, 1],
  "dim":        [0, 4],
  "colorSpan":  [0.01, 64]
}

function clamp(key, v) {
  var lim = LIMITS[key]
  if (!lim) return v
  return v < lim[0] ? lim[0] : (v > lim[1] ? lim[1] : v)
}

// One object holding every default, shaped the way the file is.
function defaults() {
  var out = {}
  for (var k in SHARED) out[k] = SHARED[k]
  for (var m in MOTIFS) {
    var section = {}
    for (var d in MOTIFS[m]) section[d] = MOTIFS[m][d]
    out[m] = section
  }
  return out
}

// Files written before motifs existed are flat, with the formula under
// "effect". Read them into the new shape rather than resetting the user's
// settings; the next write from the panel or the CLI saves the new one.
function migrate(parsed) {
  if (parsed["motif"] || parsed["waves"]) return parsed
  var out = {}
  var waves = {}
  for (var k in parsed) {
    if (k === "effect") waves["formula"] = parsed[k]
    else if (k in SHARED) out[k] = parsed[k]
    else if (k in MOTIFS["waves"]) waves[k] = parsed[k]
  }
  out["motif"] = "waves"
  out["waves"] = waves
  return out
}

// Anything missing, unknown or malformed falls back to the default, so a
// partial or broken file still leaves a working wallpaper.
function merge(text) {
  var out = defaults()
  var parsed
  try {
    parsed = JSON.parse(text)
  } catch (e) {
    return out
  }
  if (!parsed || typeof parsed !== "object" || parsed instanceof Array) return out
  parsed = migrate(parsed)
  for (var j in parsed) {
    if (j in MOTIFS) {
      var section = parsed[j]
      if (section && typeof section === "object")
        for (var p in section) if (p in MOTIFS[j]) out[j][p] = section[p]
    } else if (j in SHARED) {
      out[j] = parsed[j]
    }
  }
  return out
}

function motifOf(values) {
  var m = values ? values["motif"] : null
  return (typeof m === "string" && MOTIFS[m]) ? m : "waves"
}

// A motif's own section wins; anything not in it comes from the shared layer.
function raw(values, motif, key) {
  if (!values) return undefined
  var section = values[motif]
  if (section && typeof section === "object" && key in section) return section[key]
  if (key in values) return values[key]
  return undefined
}

// A key belongs to exactly one motif, so the search can safely widen: the
// motif asked about first, then the others, then the shared layer. Switching
// motifs destroys one renderer and builds another, and the bindings of the one
// on its way out are re-evaluated once against the motif that replaced it --
// without the second step they would ask for keys it has never heard of and
// spend that last frame on undefined.
function fallback(motif, key) {
  var m = MOTIFS[motif]
  if (m && key in m) return m[key]
  for (var other in MOTIFS)
    if (key in MOTIFS[other]) return MOTIFS[other][key]
  return SHARED[key]
}

function num(values, motif, key) {
  var v = raw(values, motif, key)
  return clamp(key, (typeof v === "number" && isFinite(v)) ? v : fallback(motif, key))
}

function str(values, motif, key) {
  var v = raw(values, motif, key)
  return (typeof v === "string") ? v : fallback(motif, key)
}

function flag(values, motif, key) {
  var v = raw(values, motif, key)
  return (typeof v === "boolean") ? v : fallback(motif, key) === true
}
