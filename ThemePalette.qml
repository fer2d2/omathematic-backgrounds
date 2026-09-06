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

  readonly property var stops: Palette.derive(raw, dim, {
    "background": overrideBg, "left": overrideLeft, "right": overrideRight
  })

  function tint(c) { return Qt.rgba(c[0], c[1], c[2], 1) }

  readonly property color tintBase:  tint(stops.base)
  readonly property color tintLeft:  tint(stops.left)
  readonly property color tintRight: tint(stops.right)
  readonly property color tintFar:   tint(stops.far)
  readonly property color tintClose: tint(stops.close)

  FileView {
    path: root.themePath
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: root.raw = Palette.parse(text())
    onLoadFailed: root.raw = ({})
  }
}
