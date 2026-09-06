.pragma library

// The wallpaper's colours, worked out from a theme's colors.toml.
//
// Kept apart from ThemePalette.qml for the same reason as settings.js: the
// still renderer runs without Quickshell and so without the FileView that
// watches the theme, but it must arrive at exactly the same five colours or
// the picker's thumbnail is a different picture from the wallpaper it stands
// for. One derivation, two callers.

// colors.toml is flat `key = "#rrggbb"`, so a full TOML parser is overkill.
function parse(text) {
  var out = {}
  var lines = String(text || "").split("\n")
  for (var i = 0; i < lines.length; ++i) {
    var m = lines[i].match(/^\s*([A-Za-z_][A-Za-z0-9_]*)\s*=\s*"(#[0-9A-Fa-f]{6})"/)
    if (m) out[m[1]] = m[2]
  }
  return out
}

function rgb(hex) {
  var h = String(hex || "").replace("#", "")
  if (h.length === 3) h = h[0] + h[0] + h[1] + h[1] + h[2] + h[2]
  if (h.length !== 6) return null
  var n = parseInt(h, 16)
  if (!isFinite(n)) return null
  return [((n >> 16) & 255) / 255, ((n >> 8) & 255) / 255, (n & 255) / 255]
}

function mix(a, b) {
  return [(a[0] + b[0]) / 2, (a[1] + b[1]) / 2, (a[2] + b[2]) / 2]
}

function shade(c, f) {
  return [Math.min(1, c[0] * f), Math.min(1, c[1] * f), Math.min(1, c[2] * f)]
}

function pick(raw, keys) {
  for (var i = 0; i < keys.length; ++i) {
    var c = rgb(raw[keys[i]])
    if (c) return c
  }
  return null
}

// The five stops the shaders take: a background, and a gradient that closes on
// itself. The gradient runs from the theme's magenta to its blue, which is what
// gives every theme its own version of the same figure; the last two stops let
// the palette be walked as a loop rather than a line, so the colours can drift
// across the field forever without running out.
//
// `overrides` is { background, left, right }; any non-empty hex there wins over
// the theme.
function derive(raw, dim, overrides) {
  raw = raw || {}
  overrides = overrides || {}
  var d = (typeof dim === "number" && isFinite(dim)) ? dim : 0.8

  var oBase  = rgb(overrides.background)
  var oLeft  = rgb(overrides.left)
  var oRight = rgb(overrides.right)

  var base = oBase || shade(pick(raw, ["background", "dark_background", "darker_background"])
                            || rgb("#181824"), d)
  var left = oLeft || pick(raw, ["magenta", "bright_magenta", "accent", "foreground"])
                   || rgb("#d7b2ec")
  var right = oRight || pick(raw, ["blue", "bright_blue", "cyan", "accent"])
                     || rgb("#95cbf9")

  var mid = mix(left, right)
  var far = pick(raw, ["cyan", "bright_cyan", "green", "bright_green"]) || mid

  return { base: base, left: left, right: right, far: far, close: mix(far, left) }
}
