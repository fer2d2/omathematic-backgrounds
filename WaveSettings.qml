import QtQuick
import Quickshell
import Quickshell.Io
import "settings.js" as Config

// The settings file, watched. Every knob, every default and the rule for
// reading one live in settings.js; this is only the half that needs the
// Quickshell runtime -- finding the file and re-reading it the moment it
// changes, so a change from the bar or the CLI lands with no restart.
Item {
  id: root

  property string path: Quickshell.env("HOME") + "/.config/omarchy/omathematic-backgrounds.json"

  property var values: Config.defaults()

  readonly property string motif: Config.motifOf(values)

  function num(key)  { return Config.num(values, motif, key) }
  function str(key)  { return Config.str(values, motif, key) }
  function flag(key) { return Config.flag(values, motif, key) }

  FileView {
    path: root.path
    watchChanges: true
    printErrors: false
    // text() is stale inside onFileChanged, so both paths go through reload.
    onFileChanged: reload()
    onLoaded: root.values = Config.merge(text())
    onLoadFailed: root.values = Config.defaults()
  }
}
