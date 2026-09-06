import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import qs.Commons
import Quickshell.Hyprland
import qs.Ui

Item {
  id: root

  readonly property string home: Quickshell.env("HOME")
  readonly property string stateHome: home + "/.local/state"
  readonly property string currentBackgroundLink: stateHome + "/omarchy/current/background"

  property string currentBackground: ""
  property string displayedBackground: ""
  property string incomingBackground: ""
  property string oldBackground: ""
  property bool finishingTransition: false
  property int backgroundVersion: 0
  property int revealStartedVersion: -1
  property int pendingThemeVersion: -1
  property string pendingColorsRaw: ""
  property string pendingShellRaw: ""
  property real revealProgress: 1

  // Backgrounds whose file name carries this marker are rendered live by
  // WaveField instead of being shown as a still image. The matching PNG still
  // exists on disk, so the picker, the thumbnails and the crossfade all keep
  // working normally.
  readonly property string animatedMarker: "omathematic"

  function isAnimated(path) {
    return String(path || "").indexOf(animatedMarker) !== -1
  }


  function imageUrl(path) {
    return Util.fileUrl(path)
  }

  // A fullscreen window hides the wallpaper completely, and drawing something
  // nobody can see is the one cost worth nothing at all. Reading these
  // properties inside a binding is what makes it react: Hyprland publishes a
  // change signal for each, so the field stops and starts on its own.
  function screenCovered(screenName) {
    try {
      var mons = Hyprland.monitors.values
      for (var i = 0; i < mons.length; ++i) {
        if (mons[i].name !== screenName) continue
        var ws = mons[i].activeWorkspace
        return !!(ws && ws.hasFullscreen)
      }
    } catch (e) {
      // Older Hyprland bindings: never pause rather than guess wrong.
    }
    return false
  }

  // Is there a screen left that can still see the wallpaper? Nothing that
  // costs anything survives this being false: not the clock, not cava, not a
  // single redrawn pixel.
  readonly property bool anyScreenClear: {
    try {
      var mons = Hyprland.monitors.values
      if (!mons || mons.length === 0) return true
      for (var i = 0; i < mons.length; ++i) {
        var ws = mons[i].activeWorkspace
        if (!(ws && ws.hasFullscreen)) return true
      }
      return false
    } catch (e) {
      return true
    }
  }

  readonly property bool figureShown: isAnimated(displayedBackground)
  readonly property bool figureRunning:
    figureShown && !waveSettings.flag("paused") && anyScreenClear

  // The still frame the picker shows -- and the frame a crossfade lands on --
  // is the figure at its opening moment, so starting the clock there is what
  // makes the hand-off at the end of a transition invisible.
  onFigureShownChanged: if (figureShown) figureDriver.reset()

  function refreshBackground() {
    if (!readlinkProc.running) readlinkProc.running = true
  }

  function setBackground(path, instant) {
    transitionBackground("", path, path, instant, false)
    // A background set from outside (the theme hook, the picker, the CLI)
    // may follow a theme change that arrived without colours; re-read them.
    wavePalette.reload()
  }

  function transitionBackground(fromPath, path, finalPath, instant, force) {
    path = String(path || "").trim()
    finalPath = String(finalPath || path).trim()
    fromPath = String(fromPath || "").trim()
    if (!path || (!force && finalPath === currentBackground)) return
    currentBackground = finalPath
    backgroundVersion += 1
    revealStartedVersion = -1

    revealAnimation.stop()
    finishingTransition = false

    if (instant || !displayedBackground) {
      oldBackground = ""
      incomingBackground = ""
      displayedBackground = path
      revealProgress = 1
      return
    }

    oldBackground = fromPath || displayedBackground
    incomingBackground = path
    revealProgress = 0
  }

  function setPendingTheme(colorsB64, shellB64) {
    pendingColorsRaw = Util.decodeBase64(colorsB64)
    pendingShellRaw = Util.decodeBase64(shellB64)
    pendingThemeVersion = backgroundVersion
    pendingThemeFallbackTimer.restart()
  }

  function applyPendingTheme() {
    // Background polling can advance backgroundVersion while a theme switch is
    // pending; the latest theme payload should still apply.
    if (pendingThemeVersion < 0) return
    pendingThemeFallbackTimer.stop()
    Color.loadColors(pendingColorsRaw)
    // The figure's own palette, from the same text: the file it watches is
    // being replaced at this very moment (see ThemePalette).
    wavePalette.load(pendingColorsRaw)
    // Color.loadShell also refreshes Style so the type scale flips with the
    // background reveal instead of waiting for a separate reload path.
    Color.loadShell(pendingShellRaw)
    Style.scheduleRefresh()
    pendingThemeVersion = -1
    pendingColorsRaw = ""
    pendingShellRaw = ""
  }

  function transitionBackgroundWithTheme(fromPath, path, finalPath, colorsB64, shellB64) {
    transitionBackground(fromPath, path, finalPath, false, true)
    setPendingTheme(colorsB64, shellB64)
    if (!incomingBackground || revealProgress >= 1) applyPendingTheme()
  }

  function startReveal(panel) {
    if (!incomingBackground) return
    panel.maskReady = true
    if (revealStartedVersion === backgroundVersion) return
    revealStartedVersion = backgroundVersion
    applyPendingTheme()
    revealAnimation.restart()
  }

  function openSelector() {
    if (!bgSwitchProc.running) bgSwitchProc.running = true
  }

  function openThemeSwitcher() {
    if (!themeSwitchProc.running) themeSwitchProc.running = true
  }

  // One settings reader, one palette and one spectrum reader for the whole
  // shell; every screen's field binds to these.
  WaveSettings {
    id: waveSettings
  }

  ThemePalette {
    id: wavePalette
    dim: waveSettings.num("dim")
    overrideBg: waveSettings.str("palette") === "theme" ? "" : waveSettings.str("background")
    overrideLeft: waveSettings.str("palette") === "theme" ? "" : waveSettings.str("left")
    overrideRight: waveSettings.str("palette") === "theme" ? "" : waveSettings.str("right")
  }

  SpectrumSource {
    id: spectrum
    enabled: root.figureRunning && waveSettings.num("audio") > 0
    decay: waveSettings.num("audioDecay")
    source: waveSettings.str("audioSource")
  }

  // One clock for the whole shell. Every screen draws the same moment of the
  // same figure because there is only one moment to draw.
  FigureDriver {
    id: figureDriver
    settings: waveSettings
    spectrum: spectrum
    running: root.figureRunning
  }

  Process {
    id: bgSwitchProc
    command: ["bash", "-c", "background=$(omarchy-theme-bg-switcher); [[ -n $background ]] && omarchy-theme-bg-set \"$background\""]
    onExited: root.refreshBackground()
  }

  Process {
    id: themeSwitchProc
    command: ["bash", "-c", "theme=$(omarchy-theme-switcher); [[ -n $theme ]] && omarchy-theme-set \"$theme\" >/dev/null 2>&1 &"]
    onExited: root.refreshBackground()
  }

  Process {
    id: readlinkProc
    command: ["readlink", "-f", root.currentBackgroundLink]
    stdout: StdioCollector {
      onStreamFinished: root.setBackground(String(text || "").trim(), false)
    }
  }

  IpcHandler {
    target: "background"

    function refresh(): void {
      root.refreshBackground()
    }

    function set(path: string): void {
      root.setBackground(path, false)
    }

    function setInstant(path: string): void {
      root.setBackground(path, true)
    }

    function transition(fromPath: string, path: string): void {
      root.transitionBackground(fromPath, path, path, false, false)
    }

    function themeTransition(fromPath: string, path: string, finalPath: string, colorsB64: string, shellB64: string): void {
      root.transitionBackgroundWithTheme(fromPath, path, finalPath, colorsB64, shellB64)
    }
  }

  Timer {
    id: pendingThemeFallbackTimer
    interval: 300
    repeat: false
    onTriggered: root.applyPendingTheme()
  }

  NumberAnimation {
    id: revealAnimation
    target: root
    property: "revealProgress"
    from: 0
    to: 1
    duration: 420
    easing.type: Easing.InOutCubic
    onFinished: {
      if (root.incomingBackground) {
        root.displayedBackground = root.currentBackground || root.incomingBackground
        root.finishingTransition = true
      }
      root.revealProgress = 1
    }
  }

  Component.onCompleted: refreshBackground()

  Variants {
    model: Quickshell.screens

    PanelWindow {
      id: panel
      required property var modelData

      screen: modelData
      visible: !remapGuard.remapping
      anchors { top: true; bottom: true; left: true; right: true }

      ScreenMoveRemap {
        id: remapGuard
        window: panel
      }
      color: "transparent"
      // Keep render updates enabled. The background layer has been observed to
      // lose its committed buffer while parked with updatesEnabled=false,
      // leaving a black desktop until omarchy-shell is restarted. The wallpaper
      // itself is static, so this favors correctness over a small render-loop
      // optimization.
      updatesEnabled: true

      property bool maskReady: false

      function maybeStartReveal() {
        if (!root.incomingBackground || root.revealProgress !== 0 || maskReady) return
        if (incomingFrame.status !== Image.Ready) return
        Qt.callLater(function() {
          if (!root.incomingBackground || root.revealProgress !== 0 || maskReady) return
          if (incomingFrame.status !== Image.Ready) return
          root.startReveal(panel)
        })
      }

      WlrLayershell.namespace: "omarchy-background"
      WlrLayershell.layer: WlrLayer.Background
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
      exclusionMode: ExclusionMode.Ignore

      Image {
        id: base
        anchors.fill: parent
        source: root.imageUrl(root.displayedBackground)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: true
        onStatusChanged: {
          if (status === Image.Ready && root.finishingTransition) {
            root.incomingBackground = ""
            root.oldBackground = ""
            root.finishingTransition = false
          }
        }
      }

      // Sits directly on top of the still image and replaces it while an
      // animated background is selected. It stays below the transition layers
      // so crossfades still cover it.
      //
      // Only the motif being shown is built. The other two used to be built
      // too, and each of them holds two shader pipelines and a texture per
      // screen for a picture nobody had asked for.
      Loader {
        id: figure
        anchors.fill: parent
        active: root.figureShown
        sourceComponent: waveSettings.motif === "lines" ? lineFigure
                       : waveSettings.motif === "tunnel" ? tunnelFigure
                       : waveFigure

        // Frozen rather than destroyed while this screen is covered: the last
        // frame it drew stays on the layer, so uncovering shows the figure
        // again instead of a flash of the still underneath it.
        readonly property bool live: active
                                     && !waveSettings.flag("paused")
                                     && !root.screenCovered(panel.modelData.name)
      }

      Component {
        id: waveFigure
        Field {
          running: figure.live
          driver: figureDriver
          settings: waveSettings
          palette: wavePalette
        }
      }

      Component {
        id: lineFigure
        LineField {
          running: figure.live
          driver: figureDriver
          settings: waveSettings
          palette: wavePalette
        }
      }

      Component {
        id: tunnelFigure
        Tunnel {
          running: figure.live
          driver: figureDriver
          settings: waveSettings
          palette: wavePalette
        }
      }

      Image {
        id: oldFrame
        anchors.fill: parent
        source: root.imageUrl(root.oldBackground)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
        smooth: true
        mipmap: true
        visible: root.oldBackground !== "" && root.revealProgress < 1
        onStatusChanged: panel.maybeStartReveal()
      }

      Item {
        id: incomingLayer
        anchors.fill: parent
        visible: root.incomingBackground !== "" && incomingFrame.status === Image.Ready && (root.revealProgress >= 1 || panel.maskReady)
        layer.enabled: root.incomingBackground !== "" && root.revealProgress < 1
        layer.smooth: true
        layer.effect: MultiEffect {
          maskEnabled: true
          maskSource: revealMask
          maskThresholdMin: 0.5
          maskSpreadAtMin: 0.02
        }

        Image {
          id: incomingFrame
          anchors.fill: parent
          source: root.imageUrl(root.incomingBackground)
          fillMode: Image.PreserveAspectCrop
          asynchronous: true
          cache: false
          smooth: true
          mipmap: true
          onStatusChanged: panel.maybeStartReveal()
        }
      }

      Item {
        id: revealMask
        anchors.fill: parent
        visible: false
        layer.enabled: true

        readonly property real slant: -0.18
        readonly property real centerTop: width / 2 - slant * height / 2
        readonly property real centerBottom: width / 2 + slant * height / 2
        readonly property real reach: width / 2 + Math.abs(slant) * height / 2 + 4
        readonly property real spread: reach * root.revealProgress

        Shape {
          anchors.fill: parent
          antialiasing: true
          preferredRendererType: Shape.CurveRenderer
          ShapePath {
            fillColor: "white"
            strokeColor: "transparent"
            startX: revealMask.centerTop - revealMask.spread; startY: 0
            PathLine { x: revealMask.centerTop + revealMask.spread; y: 0 }
            PathLine { x: revealMask.centerBottom + revealMask.spread; y: revealMask.height }
            PathLine { x: revealMask.centerBottom - revealMask.spread; y: revealMask.height }
            PathLine { x: revealMask.centerTop - revealMask.spread; y: 0 }
          }
        }
      }

      Connections {
        target: root
        function onIncomingBackgroundChanged() {
          panel.maskReady = false
          panel.maybeStartReveal()
        }
      }

      MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onDoubleClicked: function(mouse) {
          if (mouse.button === Qt.RightButton) root.openThemeSwitcher()
          else root.openSelector()
          mouse.accepted = true
        }
      }
    }
  }
}
