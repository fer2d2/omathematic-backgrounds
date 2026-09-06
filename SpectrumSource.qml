import QtQuick
import Quickshell
import Quickshell.Io

// The audio spectrum, as sixteen bands from bass to treble.
//
// A machine has more than one output -- this one has four, and a headset that
// splits game audio from chat -- so listening to a single device misses
// whatever is playing on the others. In "all" mode every output that is
// actually carrying audio is captured at once and the bands are combined by
// taking the loudest, so the wallpaper answers to sound from anywhere.
//
// Idle outputs are left alone on purpose: opening a monitor stream keeps the
// device awake, and there is nothing to hear on a suspended sink.
//
// Nothing here runs unless a figure is being drawn. `enabled` is false while
// the wallpaper is paused, while every screen is covered, and while the
// selected background is an ordinary picture -- and with it false there is no
// cava, no capture and no timer left running.
//
// cava is optional. Without it the bands stay at zero and the wallpaper runs
// on its resting excitation alone:  omarchy pkg add cava
Item {
  id: root

  property bool enabled: false
  property string source: "all"   // "all" | "default" | a PipeWire node name
  property real decay: 0.22       // fast to rise, slow to fall; also the
                                  // needle's release

  readonly property int bandCount: 16
  property var bands: zeros()
  // How far each band is above its own recent normal, with the ballistics of a
  // needle: straight up on the transient, slow back down. `bands` says how loud
  // a band is; `pulse` says that it just got hit, which is the only one of the
  // two you can see on a figure that was already moving.
  property var pulse: zeros()
  property real level: 0

  // The recent normal each band is measured against, over about a second and a
  // half -- long enough that a sustained note settles into it and stops driving
  // the figure, short enough to follow a change of track.
  property var average: zeros()
  // Scratch, so the thirty times a second this runs allocate nothing.
  property var peak: zeros()

  // Every monitor the machine has, as { name, description, running }.
  property var available: []
  // The ones being captured right now.
  property var capturing: []

  readonly property string cacheDir:
    (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/omathematic"

  function zeros() {
    var a = []
    for (var i = 0; i < bandCount; ++i) a.push(0)
    return a
  }

  function reset() {
    for (var i = 0; i < bandCount; ++i) {
      bands[i] = 0
      pulse[i] = 0
      average[i] = 0
    }
    level = 0
  }

  function chooseSources() {
    if (!enabled) return []
    if (source === "default") return ["auto"]
    if (source !== "all") return [source]
    var out = []
    for (var i = 0; i < available.length; ++i)
      if (available[i].running) out.push(available[i].name)
    return out
  }

  function refresh() {
    if (!scan.running) scan.running = true
  }

  onEnabledChanged: { if (enabled) refresh(); else { capturing = []; reset() } }
  onSourceChanged: capturing = chooseSources()
  onAvailableChanged: capturing = chooseSources()

  // Combine the readers by taking the loudest band across them, then smooth.
  // Every array here is reused: the wallpaper reads these by hand on its own
  // tick rather than binding to them, so there is nothing to notify and no
  // reason to build a new one thirty times a second.
  function combine() {
    var i
    for (i = 0; i < bandCount; ++i) peak[i] = 0
    for (var r = 0; r < readers.count; ++r) {
      var b = readers.objectAt(r).bands
      if (!b || b.length < bandCount) continue
      for (i = 0; i < bandCount; ++i) if (b[i] > peak[i]) peak[i] = b[i]
    }

    var sum = 0
    for (var j = 0; j < bandCount; ++j) {
      var prev = bands[j]
      var s = peak[j] > prev ? peak[j] : prev + (peak[j] - prev) * decay
      bands[j] = s
      sum += s

      var av = average[j] + (s - average[j]) * 0.02
      average[j] = av

      // Scaled by the headroom the band has left above its own average, so a
      // quiet band and a loud one both reach the top of their travel.
      var p = Math.max(0, (s - av) / Math.max(1 - av, 0.2))
      // The needle falls back at the same rate the bands do -- `decay` already
      // means "how fast sound lets go", and one rate for both beats a second
      // magic number that would have to be discovered to be tuned.
      var was = pulse[j]
      pulse[j] = p > was ? p : was + (p - was) * decay
    }
    level = sum / bandCount
  }

  Instantiator {
    id: readers
    model: root.capturing
    delegate: CavaReader {
      required property string modelData
      source: modelData
      active: root.enabled
      bandCount: root.bandCount
      // One config per source, keyed by a sanitised node name.
      configPath: root.cacheDir + "/" + modelData.replace(/[^A-Za-z0-9_.-]/g, "_") + ".conf"
    }
  }

  // cava delivers at its own rate; sampling on a fixed tick keeps the combined
  // result steady whether one reader is running or four.
  Timer {
    interval: 33
    running: root.enabled && root.capturing.length > 0
    repeat: true
    onTriggered: root.combine()
  }

  // Which outputs exist, and which are carrying audio. `pactl list short
  // sources` ends every row with the state, and monitors are the sources whose
  // name ends in .monitor.
  Process {
    id: scan
    command: ["bash", "-c",
              "pactl list short sources 2>/dev/null | awk -F'\\t' '$2 ~ /\\.monitor$/ {n=split($0,f,\"\\t\"); print $2 \"\\t\" f[n]}'"]
    stdout: StdioCollector {
      onStreamFinished: {
        var out = []
        var lines = String(text || "").trim().split("\n")
        for (var i = 0; i < lines.length; ++i) {
          if (!lines[i]) continue
          var parts = lines[i].split("\t")
          if (parts.length < 2) continue
          var name = parts[0]
          out.push({
            "name": name,
            "description": name.replace(/^alsa_output\./, "").replace(/\.monitor$/, ""),
            "running": parts[1].trim() === "RUNNING"
          })
        }
        root.available = out
      }
    }
  }

  // Which outputs are playing changes when PipeWire says so, and not on a
  // clock. This used to be a scan every two seconds -- three processes spawned
  // eighteen hundred times an hour, all night, to be told nothing had changed.
  // One subscription sleeps on a socket instead and costs nothing until an
  // answer arrives, and the answer arrives sooner than the poll would have.
  Process {
    id: events
    running: root.enabled
    command: ["pactl", "subscribe"]
    stdout: SplitParser {
      onRead: function(line) {
        if (/ on (sink|source|server)/.test(line)) settle.restart()
      }
    }
    // pipewire-pulse can go away and come back; so must the subscription.
    onExited: if (root.enabled) revive.restart()
  }

  // Several events arrive together when a stream starts. Answer once, and only
  // after they have stopped coming.
  Timer {
    id: settle
    interval: 250
    repeat: false
    onTriggered: root.refresh()
  }

  Timer {
    id: revive
    interval: 2000
    repeat: false
    onTriggered: if (root.enabled && !events.running) events.running = true
  }

  // A safety net, not the mechanism: if a state change ever fails to raise an
  // event, the wallpaper still notices before the minute is out.
  Timer {
    interval: 60000
    running: root.enabled
    repeat: true
    triggeredOnStart: true
    onTriggered: root.refresh()
  }
}
