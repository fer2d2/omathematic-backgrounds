import QtQuick
import "modal.js" as Modal

// Everything about the figure that changes with time, worked out once for the
// whole shell.
//
// It used to be worked out per screen, and that was wrong twice over. The
// arithmetic was done three times for three identical answers; worse, a screen
// whose clock had been stopped -- by a fullscreen window over it -- restarted
// from where it had stopped while its neighbours had moved on, so the three
// monitors drifted permanently out of step and showed three different moments
// of the same figure. One clock cannot do that.
//
// What crosses into a shader is only ever a coefficient or a phase already
// wrapped into its own period, evaluated here in double precision. The shader
// never sees a large `t`, so nothing drifts however long the session runs.
Item {
  id: root
  visible: false

  property var settings: null
  property var spectrum: null

  // Advance only while something can actually be seen. Frozen, the last frame
  // stays on screen and costs exactly what a still image costs.
  property bool running: false

  function num(key, fallback) {
    return settings ? settings.num(key) : fallback
  }

  readonly property string motif: settings ? settings.motif : "waves"
  readonly property real seed: num("seed", 1.0)

  // Seconds of figure time, and deliberately not wrapped. The figures are
  // quasiperiodic on purpose -- no two of their rates are commensurate, which
  // is what stops any of them repeating -- so there is no value to wrap at that
  // is not a visible jump. Only `lines` hands the clock itself to a shader, and
  // a float32 still resolves it finer than a frame after three days of
  // uninterrupted animation; everything else crosses over as a coefficient or
  // as a phase already wrapped into its own period.
  property real clock: 0
  // Where the palette starts. Advancing it walks the whole gradient sideways,
  // so the colours travel across the field instead of sitting still.
  property real colorPhase: 0

  // waves: the twelve live coefficients, in three vectors.
  property vector4d modeA: Qt.vector4d(0, 0, 0, 0)
  property vector4d modeB: Qt.vector4d(0, 0, 0, 0)
  property vector4d modeC: Qt.vector4d(0, 0, 0, 0)

  // lines: how loud it is, which is all a tumbling figure has any use for.
  property real level: 0

  // tunnel: one whole ring, one whole rib, one whole wander of the axis.
  property real ringPhase: 0
  property real rollPhase: 0
  property real bendPhase: 0
  property vector4d band: Qt.vector4d(0, 0, 0, 0)

  // Emitted after every advance. The renderers pull from here on this signal
  // rather than binding, so a screen that is not being drawn simply stops
  // pulling and its shader is never handed a new frame to draw.
  signal frame()

  property var modes: Modal.build(seed)
  // One array, refilled in place: at thirty frames a second a fresh one per
  // frame is thirty avoidable allocations a second, forever.
  readonly property var coeffs: Modal.emptyCoefficients()

  onSeedChanged: { modes = Modal.build(seed); advance(0) }
  onMotifChanged: reset()

  // Where a figure begins, which is not always at nothing. A line figure with
  // `reveal` set draws itself on one segment at a time, so at t = 0 it is an
  // empty screen -- a useless thumbnail in the picker, and a strange thing for
  // a crossfade to land on. Started just short of the end of its first cycle it
  // is a finished figure that immediately begins drawing itself again, which is
  // the picture the setting is for.
  function startClock() {
    if (motif === "lines") {
      var reveal = num("reveal", 0)
      if (reveal > 0) return 0.95 / reveal
    }
    return 0
  }

  function reset() {
    clock = startClock()
    colorPhase = 0
    ringPhase = 0
    rollPhase = 0
    bendPhase = 0
    advance(0)
  }

  // One step of the figure. dt is real elapsed time, not the timer's nominal
  // interval: a late frame should leave the figure where the clock says it is,
  // not where the frames that did arrive would have put it. Long gaps -- the
  // machine suspended, the wallpaper unpaused after an hour -- are clamped, so
  // resuming picks the figure up rather than jumping it forward.
  function advance(dt) {
    if (!(dt >= 0)) dt = 0
    // A second is longer than the slowest frame anyone can ask for, and
    // shorter than any gap worth carrying: waking from suspend, or unpausing
    // after an hour, picks the figure up rather than jumping it forward.
    if (dt > 1.0) dt = 1.0

    clock += dt
    colorPhase = (colorPhase + dt * num("colorDrift", 0.006)) % 1.0

    var gain = num("audio", 2.2)
    var live = gain > 0 && spectrum
    var bands = live ? spectrum.bands : null
    var lvl = live ? spectrum.level : 0

    if (motif === "waves") {
      Modal.coefficients(coeffs, modes, clock,
                         num("tempo", 0.21), num("rest", 3.0), gain,
                         bands, live ? spectrum.pulse : null,
                         num("audioPunch", 0.8))
      modeA = Qt.vector4d(coeffs[0], coeffs[1], coeffs[2], coeffs[3])
      modeB = Qt.vector4d(coeffs[4], coeffs[5], coeffs[6], coeffs[7])
      modeC = Qt.vector4d(coeffs[8], coeffs[9], coeffs[10], coeffs[11])
    } else if (motif === "lines") {
      level = lvl
    } else if (motif === "tunnel") {
      advanceTunnel(dt, gain, bands, lvl)
    }

    frame()
  }

  function advanceTunnel(dt, gain, bands, lvl) {
    var rings = Math.max(0.2, num("rings", 2.5))
    var ribs = Math.max(2, Math.round(num("ribs", 16)))

    // Sound drives the flight rather than the shape: bass is a surge forward,
    // which is the one thing a tunnel can do that a surface cannot.
    var speed = num("speed", 0.24) * (1.0 + Math.min(1.0, 0.25 * gain * lvl))

    // A ring must never advance more than four tenths of its own spacing
    // between one frame and the next. Past half a spacing the eye pairs each
    // ring with the one behind it instead of the one in front, and the tunnel
    // appears to run backwards -- the wagon-wheel effect, the same one that
    // turns wagon wheels the wrong way in old films. There is no fixing it
    // after the fact, so the flight simply does not step that far. Raising
    // `fps` raises the ceiling, which is the honest trade: smoothness is what
    // buys speed here.
    if (dt > 0) {
      var ceiling = 0.4 / (dt * rings)
      if (speed > ceiling) speed = ceiling
    }

    // A helical rib screws past as you advance, so the travel drives the rib
    // phase too -- otherwise the spiral stands still in the air while the rings
    // stream out through it, which is not a thing a tunnel does.
    var twist = num("twist", 0.02)

    ringPhase = (ringPhase + dt * speed * rings) % 1.0
    rollPhase = (rollPhase + dt * ribs * (num("roll", 0.02) + speed * twist)) % 1.0
    // Wrapped where axis() in tunnel.frag comes round again exactly, so the
    // wander is seamless across the wrap.
    bendPhase = (bendPhase + dt * speed) % 65536.0

    if (bands && bands.length >= 8) {
      // Four low bands, paired up: the wall has no use for sixteen.
      band = Qt.vector4d(gain * 0.5 * (bands[0] + bands[1]),
                         gain * 0.5 * (bands[2] + bands[3]),
                         gain * 0.5 * (bands[4] + bands[5]),
                         gain * 0.5 * (bands[6] + bands[7]))
    } else if (band.x !== 0 || band.y !== 0 || band.z !== 0 || band.w !== 0) {
      band = Qt.vector4d(0, 0, 0, 0)
    }
  }

  property real lastMs: 0

  onRunningChanged: if (running) lastMs = Date.now()

  Timer {
    // The frame rate is a ceiling, not a promise: nothing here is redrawn
    // between ticks, so a lower one costs proportionally less of everything.
    interval: Math.max(4, Math.round(1000 / root.num("fps", 30)))
    running: root.running
    repeat: true
    onTriggered: {
      var now = Date.now()
      var dt = (now - root.lastMs) / 1000
      root.lastMs = now
      root.advance(dt)
    }
  }

  // A figure that has never advanced is a figure with every coefficient still
  // at zero -- a blank screen. Starting the shell with the wallpaper paused
  // used to show exactly that.
  Component.onCompleted: reset()
}
