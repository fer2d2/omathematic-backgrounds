import QtQuick
import Quickshell.Io

// One cava instance, bound to one audio source. Its config is written next to
// it first, because cava takes the source from a file and not from argv; the
// same bash line writes it and then becomes cava, so there is no window in
// which a stale config could be read.
Item {
  id: root

  property string source: ""      // PipeWire node name, or "auto"
  property string configPath: ""
  property bool active: false
  property int bandCount: 16

  property var bands: []

  signal frame(var values)

  readonly property string config:
    "[general]\n" +
    "mode = normal\n" +
    "framerate = 30\n" +
    "bars = " + bandCount + "\n" +
    "autosens = 1\n" +
    "lower_cutoff_freq = 40\n" +
    "higher_cutoff_freq = 14000\n" +
    "\n[input]\n" +
    "method = pipewire\n" +
    "source = " + source + "\n" +
    "\n[output]\n" +
    "method = raw\n" +
    "raw_target = /dev/stdout\n" +
    "data_format = ascii\n" +
    "ascii_max_range = 1000\n" +
    "channels = mono\n" +
    "\n[smoothing]\n" +
    "noise_reduction = 45\n"

  function parse(line) {
    var parts = String(line).split(";")
    if (parts.length < bandCount) return
    var out = []
    for (var i = 0; i < bandCount; ++i) {
      var raw = parseFloat(parts[i])
      out.push(isNaN(raw) ? 0 : Math.max(0, Math.min(1, raw / 1000)))
    }
    bands = out
    frame(out)
  }

  Process {
    id: proc
    running: root.active && root.source !== "" && root.configPath !== ""
    command: ["bash", "-c",
              'mkdir -p "$(dirname "$1")" && printf %s "$2" > "$1" && exec cava -p "$1"',
              "_", root.configPath, root.config]
    stdout: SplitParser {
      onRead: function(data) { root.parse(data) }
    }
    onExited: root.bands = []
  }
}
