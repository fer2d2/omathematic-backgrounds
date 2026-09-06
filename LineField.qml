import QtQuick
import "modal.js" as Modal

// Figures made of straight segments, one per screen.
//
// Same two-pass shape as the wave field, for the same reason: a segment's
// endpoints are the same for every pixel on the screen, so segments.frag works
// them out once -- four texels per segment -- and lines.frag only reads them
// back and draws. The first of those texels is a bounding box, so a pixel
// dismisses a segment it cannot touch with a single fetch.
//
// The figures are closed form in the clock: nothing integrates and nothing
// accumulates, so a trail is the same figure evaluated a moment earlier, and
// pausing and resuming leaves no drift.
Item {
  id: root

  property bool running: true
  property var driver: null
  property var settings: null
  property var palette: null

  function num(key, fallback) {
    return settings ? settings.num(key) : fallback
  }

  readonly property string formula: settings ? settings.str("formula") : "mystify"
  readonly property int segments: Modal.segmentCount(formula,
                                                     num("figures", 2),
                                                     num("nodes", 5),
                                                     num("trail", 9))

  property real clock: 0
  property real colorPhase: 0
  property real level: 0

  function pull() {
    if (!driver) return
    clock = driver.clock
    colorPhase = driver.colorPhase
    level = driver.level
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

  // Pass one: where every segment is.
  Item {
    id: segStrip
    width: Math.max(1, root.segments)
    height: 4

    ShaderEffect {
      anchors.fill: parent
      fragmentShader: Qt.resolvedUrl("segments.frag.qsb")
      blending: false

      property real formula: Modal.lineFormulaIndex(root.formula)
      property real clock: root.clock
      property real figures: Math.max(1, Math.round(root.num("figures", 2)))
      property real nodes: Math.max(3, Math.round(root.num("nodes", 5)))
      property real trail: Math.max(1, Math.round(root.num("trail", 9)))
      property real spacing: root.num("spacing", 0.11)
      property real spin: root.num("spin", 0.35)
      property real persp: root.num("depth", 0.55)
      property real fade: root.num("fade", 0.65)
      property real seed: root.num("seed", 1.0)
      property real count: root.segments
      property real figureScale: root.num("scale", 0.86)
      property real reveal: root.num("reveal", 0.0)
      property real audioLevel: root.level
      property vector2d resolution: Qt.vector2d(Math.max(root.width, 1), Math.max(root.height, 1))
    }
  }

  ShaderEffectSource {
    id: segTexture
    sourceItem: segStrip
    hideSource: true
    live: true
    smooth: false
    textureSize: Qt.size(segStrip.width, segStrip.height)
  }

  // Pass two: draw the ones that come near.
  ShaderEffect {
    anchors.fill: parent
    fragmentShader: Qt.resolvedUrl("lines.frag.qsb")
    blending: false

    readonly property color bg: root.palette ? root.palette.tintBase : "#181824"
    readonly property color cl: root.palette ? root.palette.tintLeft : "#d7b2ec"
    readonly property color cm: root.palette ? root.palette.tintRight : "#b1c4f8"
    readonly property color cr: root.palette ? root.palette.tintFar : "#95cbf9"
    readonly property color cf: root.palette ? root.palette.tintClose : "#b6bff0"

    property variant segs: segTexture
    property real count: root.segments
    property real lineWidth: root.num("line", 1.0)
    property real farDim: root.num("farDim", 0.30)
    property real glowAmount: root.num("glow", 0.03)
    property real colorPhase: root.colorPhase
    property real colorSpan: root.num("colorSpan", 0.75)
    property vector2d resolution: Qt.vector2d(Math.max(width, 1), Math.max(height, 1))
    property vector4d bgColor: Qt.vector4d(bg.r, bg.g, bg.b, 1)
    property vector4d colorA: Qt.vector4d(cl.r, cl.g, cl.b, 1)
    property vector4d colorB: Qt.vector4d(cm.r, cm.g, cm.b, 1)
    property vector4d colorC: Qt.vector4d(cr.r, cr.g, cr.b, 1)
    property vector4d colorD: Qt.vector4d(cf.r, cf.g, cf.b, 1)
  }
}
