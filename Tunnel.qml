import QtQuick
import "modal.js" as Modal

// A tunnel, one per screen.
//
// The only motif here that needs no geometry pass. A wall's position is
// recoverable from the pixel that looks at it -- depth is bore/radius, angle is
// the pixel's angle -- so tunnel.frag answers the whole question by itself and
// there is nothing to work out per frame except how far we have flown.
//
// That is done in FigureDriver rather than here, and in double precision,
// because these are accumulators and an accumulator in a float32 uniform loses
// its lower bits after an hour. Everything crossing into the shader is a phase
// already wrapped into its own period, so the tunnel is as steady on its ninth
// hour as its first.
Item {
  id: root

  property bool running: true
  property var driver: null
  property var settings: null
  property var palette: null

  function num(key, fallback) {
    return settings ? settings.num(key) : fallback
  }

  property real ringPhase: 0
  property real rollPhase: 0
  property real bendPhase: 0
  property real colorPhase: 0
  property vector4d band: Qt.vector4d(0, 0, 0, 0)

  function pull() {
    if (!driver) return
    ringPhase = driver.ringPhase
    rollPhase = driver.rollPhase
    bendPhase = driver.bendPhase
    colorPhase = driver.colorPhase
    band = driver.band
  }

  // Bound to the driver whatever this screen is doing, and gated inside the
  // handler: a conditional target is evaluated once while the object is still
  // being built, before the driver has been handed over, and never again.
  Connections {
    target: root.driver
    function onFrame() { if (root.running) root.pull() }
  }

  onDriverChanged: pull()
  onRunningChanged: if (running) pull()
  Component.onCompleted: pull()

  ShaderEffect {
    anchors.fill: parent
    fragmentShader: Qt.resolvedUrl("tunnel.frag.qsb")
    blending: false

    readonly property color bg: root.palette ? root.palette.tintBase : "#181824"
    readonly property color cl: root.palette ? root.palette.tintLeft : "#d7b2ec"
    readonly property color cm: root.palette ? root.palette.tintRight : "#b1c4f8"
    readonly property color cr: root.palette ? root.palette.tintFar : "#95cbf9"
    readonly property color cf: root.palette ? root.palette.tintClose : "#b6bff0"

    property real formula: Modal.tunnelFormulaIndex(root.settings ? root.settings.str("formula") : "round")
    property real bore: root.num("bore", 0.35)
    property real rings: root.num("rings", 2.5)
    property real ribs: Math.max(2, Math.round(root.num("ribs", 16)))
    property real twist: root.num("twist", 0.02)
    property real curve: root.num("curve", 0.45)
    property real lineWidth: root.num("line", 1.0)
    property real fog: root.num("fog", 0.18)
    property real glowAmount: root.num("glow", 0.08)
    property real centerY: root.num("center", 0.50)
    property real seed: root.num("seed", 1.0)

    property real ringPhase: root.ringPhase
    property real rollPhase: root.rollPhase
    property real bendPhase: root.bendPhase
    property vector4d band: root.band

    property vector2d resolution: Qt.vector2d(Math.max(width, 1), Math.max(height, 1))
    property real colorPhase: root.colorPhase
    property real colorSpan: root.num("colorSpan", 0.75)
    property vector4d bgColor: Qt.vector4d(bg.r, bg.g, bg.b, 1)
    property vector4d colorA: Qt.vector4d(cl.r, cl.g, cl.b, 1)
    property vector4d colorB: Qt.vector4d(cm.r, cm.g, cm.b, 1)
    property vector4d colorC: Qt.vector4d(cr.r, cr.g, cr.b, 1)
    property vector4d colorD: Qt.vector4d(cf.r, cf.g, cf.b, 1)
  }
}
