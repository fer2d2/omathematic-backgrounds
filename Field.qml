import QtQuick
import "modal.js" as Modal

// One wave field per screen. The renderer is fixed -- a family of wires of
// constant depth, hidden against each other by the floating-horizon algorithm,
// which is what makes a bare wireframe read as a solid surface. What varies is
// the formula that supplies the height; see modal.js for the catalogue and
// wires.frag for the six of them.
//
// Sound enters where physics puts it: band j of the spectrum excites mode j,
// so bass swells the long wavelengths and treble ripples the short ones -- the
// correspondence Chladni found by bowing a sand-covered plate in 1787. Each
// mode oscillates at its own eigenfrequency, and those are mutually irrational
// in every formula, so no field returns to a state it has already been in.
//
// The twelve coefficients come from the one FigureDriver the shell keeps, and
// are pulled on its frame signal rather than bound to it: a screen that is not
// being drawn stops pulling, and its shader is then never handed a new frame.
Item {
  id: root

  property bool running: true
  property var driver: null
  property var settings: null
  property var palette: null

  function num(key, fallback) {
    return settings ? settings.num(key) : fallback
  }

  // MAX_ROWS in wires.frag and field.frag. Past it the shaders would walk the
  // wires they can and compute the column's bounding box from those alone.
  readonly property int rowCount: Math.max(2, Math.min(96, Math.round(num("rows", 36))))

  property vector4d modeA: Qt.vector4d(0, 0, 0, 0)
  property vector4d modeB: Qt.vector4d(0, 0, 0, 0)
  property vector4d modeC: Qt.vector4d(0, 0, 0, 0)
  property real colorPhase: 0

  function pull() {
    if (!driver) return
    modeA = driver.modeA
    modeB = driver.modeB
    modeC = driver.modeC
    colorPhase = driver.colorPhase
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

  // Pass one: every wire's position and slope, one texel per screen column.
  // This is the whole reason the wallpaper is cheap -- the field's formula runs
  // width x rows times per frame instead of width x height x rows.
  Item {
    id: wireStrip
    width: Math.max(1, Math.round(root.width))
    // One row per wire, plus one holding each column's exact top and bottom.
    height: root.rowCount + 1

    ShaderEffect {
      anchors.fill: parent
      fragmentShader: Qt.resolvedUrl("wires.frag.qsb")
      blending: false

      property real effect: Modal.formulaIndex(root.settings ? root.settings.str("formula") : "membrane")
      property real rows: root.rowCount
      property real spread: root.num("spread", 0.17)
      property real relief: root.num("relief", 0.30)
      property real focal: root.num("focal", 0.90)
      property real depthSpan: root.num("depth", 1.10)
      property real centerY: root.num("center", 0.52)
      property real roughness: root.num("roughness", 0.25)
      property real seed: root.num("seed", 1.0)
      property vector2d resolution: Qt.vector2d(Math.max(root.width, 1), Math.max(root.height, 1))
      property vector4d modeA: root.modeA
      property vector4d modeB: root.modeB
      property vector4d modeC: root.modeC
    }
  }

  ShaderEffectSource {
    id: wireTexture
    sourceItem: wireStrip
    hideSource: true
    live: true
    smooth: false
    textureSize: Qt.size(wireStrip.width, wireStrip.height)
  }

  // Pass two: read those back, hide what is behind, draw what is not.
  ShaderEffect {
    anchors.fill: parent
    fragmentShader: Qt.resolvedUrl("field.frag.qsb")
    blending: false

    property variant wires: wireTexture

    readonly property color bg: root.palette ? root.palette.tintBase : "#181824"
    readonly property color cl: root.palette ? root.palette.tintLeft : "#d7b2ec"
    readonly property color cm: root.palette ? root.palette.tintRight : "#b1c4f8"
    readonly property color cr: root.palette ? root.palette.tintFar : "#95cbf9"
    readonly property color cf: root.palette ? root.palette.tintClose : "#b6bff0"

    property real rows: root.rowCount
    property real spread: root.num("spread", 0.17)
    property real relief: root.num("relief", 0.30)
    property real focal: root.num("focal", 0.90)
    property real depthSpan: root.num("depth", 1.10)
    property real centerY: root.num("center", 0.52)
    property real lineWidth: root.num("line", 0.80)
    property real roughness: root.num("roughness", 0.25)
    property real seed: root.num("seed", 1.0)
    property real farDim: root.num("farDim", 0.25)
    property real glowAmount: root.num("glow", 0.05)
    property real crest: root.num("crest", 0.45)
    property real fadeFar: root.num("fadeFar", 0.30)

    property vector2d resolution: Qt.vector2d(Math.max(width, 1), Math.max(height, 1))
    property vector4d bgColor: Qt.vector4d(bg.r, bg.g, bg.b, 1)
    property vector4d colorA: Qt.vector4d(cl.r, cl.g, cl.b, 1)
    property vector4d colorB: Qt.vector4d(cm.r, cm.g, cm.b, 1)
    property vector4d colorC: Qt.vector4d(cr.r, cr.g, cr.b, 1)
    property vector4d colorD: Qt.vector4d(cf.r, cf.g, cf.b, 1)
    property real colorPhase: root.colorPhase
    property real colorSpan: root.num("colorSpan", 0.75)
  }
}
