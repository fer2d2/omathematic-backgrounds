import QtQuick
import Quickshell
import Quickshell.Io
import "palette.js" as Palette

// The wallpaper's colours, taken straight from the active Omarchy theme's
// colors.toml and re-read whenever the theme changes. Which colours those are
// is decided in palette.js, which the still renderer uses too, so the frame in
// the picker cannot end up a different colour from the wallpaper it stands for.
Item {
  id: root

  property real dim: 0.8          // how far to darken the theme background
  property string overrideBg: ""  // non-empty hex wins over the theme
  property string overrideLeft: ""
  property string overrideRight: ""

  property string themePath:
    Quickshell.env("HOME") + "/.local/state/omarchy/current/theme/colors.toml"

  property var raw: ({})

  // The colours as text, from whoever has them first. omarchy-theme-set hands
  // the shell the new colors.toml over IPC before anything else, and
  // Background.qml passes it straight here, so a theme change lands on the
  // figure without waiting for -- or depending on -- the file below.
  function load(text) {
    var parsed = Palette.parse(text)
    if (Object.keys(parsed).length) root.raw = parsed
  }

  function reload() { file.reload() }

  readonly property var stops: Palette.derive(raw, dim, {
    "background": overrideBg, "left": overrideLeft, "right": overrideRight
  })

  function tint(c) { return Qt.rgba(c[0], c[1], c[2], 1) }

  readonly property color tintBase:  tint(stops.base)
  readonly property color tintLeft:  tint(stops.left)
  readonly property color tintRight: tint(stops.right)
  readonly property color tintFar:   tint(stops.far)
  readonly property color tintClose: tint(stops.close)

  // The file is a fallback and a first read, not the only source: a theme
  // change removes and re-creates current/theme, so the watch on the old
  // colors.toml fires once with the file gone and then never again. A failed
  // read therefore keeps the colours it has and tries again shortly, until
  // the new file is there; it never blanks the palette to the defaults.
  FileView {
    id: file
    path: root.themePath
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: root.load(text())
    onLoadFailed: retry.restart()
  }

  Timer {
    id: retry
    interval: 400
    repeat: false
    onTriggered: file.reload()
  }
}
