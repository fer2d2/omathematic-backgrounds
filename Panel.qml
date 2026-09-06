import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import qs.Ui
import qs.Commons
import "catalogue.js" as Cat
// The numbers -- defaults, limits, the preset behind each formula -- come from
// the same settings.js the background service reads, not from a copy in here
// that would be free to drift from what the wallpaper actually draws with.
import "settings.js" as Config

// Bar control for the animated wallpaper. It edits ~/.config/omarchy/omathematic-backgrounds.json
// and nothing else: the background service (Background.qml, the other kind of
// this same plugin) watches that file, so every change here lands on screen as
// it is made, with no IPC between the two.
//
// The one thing it does besides is set the wallpaper up: what the plugin needs
// on a machine and cannot do for itself -- cava, the commands, the theme hook,
// a still per theme -- is put in place by install.sh, which the panel launches
// in a floating terminal when `omathematic status` says something is missing.
//
// The panel follows the shape of the settings -- pick a motif, pick one of its
// formulas, then adjust that motif's own parameters. A motif's parameters mean
// nothing outside it, so switching motifs leaves the other's settings alone.
Panel {
  id: root
  moduleName: "io.github.fer2d2.omathematic-backgrounds"
  ipcTarget: "io.github.fer2d2.omathematic-backgrounds"

  // The bar sizes a widget from its root item. Without these the slot is 0x0
  // and the button, anchored to fill it, draws nothing at all.
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  readonly property string configPath: Quickshell.env("HOME") + "/.config/omarchy/omathematic-backgrounds.json"

  // Where this file is, as a plain path: the CLI and the two scripts run
  // from the checkout the widget itself came from. The shell builds this URL
  // with encodeURIComponent per segment, so a home directory with a space
  // or an accent comes back percent-encoded; decodeURIComponent undoes that
  // before the path is handed to a Process.
  readonly property string pluginDir: decodeURIComponent(String(Qt.resolvedUrl("."))
    .replace(/^file:\/\//, "").replace(/\/$/, ""))
  readonly property string cli: pluginDir + "/bin/omathematic"

  // What `omathematic status --json` reports, with every piece missing until
  // the first read comes back -- a panel that shows the set-up state for a
  // moment is better than one that shows sliders for a wallpaper that cannot
  // be drawn.
  property var status: ({ ready: false, cava: false, launcher: false, renderer: false,
                          hook: false, still: false, selected: false, theme: "" })
  readonly property bool ready: status.ready === true
  readonly property bool selected: status.selected === true

  function refreshStatus() {
    if (statusProcess.running) return
    statusProcess.running = true
  }

  Process {
    id: statusProcess
    command: [root.cli, "status", "--json"]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          var parsed = JSON.parse(text)
          if (parsed && typeof parsed === "object") root.status = parsed
        } catch (e) {
          // A partial or malformed line is not a reason to blank the panel.
        }
      }
    }
  }

  Timer {
    interval: 10000
    repeat: true
    running: root.opened
    onTriggered: root.refreshStatus()
  }

  onOpenedChanged: {
    if (!opened) return
    root.scriptLaunched = false
    root.refreshStatus()
  }
  onReadyChanged: root.scriptLaunched = false

  // The two scripts run in a floating terminal so the user can read what
  // they do and answer the one sudo prompt installing cava needs. The
  // launcher detaches at once, so `scriptProcess.running` goes false when
  // the terminal has *started*, not when the script has finished; the poll
  // above picks up the result whenever it lands. `scriptLaunched` is what
  // keeps a second click from opening a second terminal meanwhile: both
  // buttons stay disabled until the panel is reopened or `ready` changes.
  property bool scriptLaunched: false

  function installNow() { launchInTerminal(root.pluginDir + "/install.sh") }
  function uninstallNow() { launchInTerminal(root.pluginDir + "/uninstall.sh") }

  // Shell-quoted: the launcher re-parses its argument through `bash -c`, so
  // the path is a command line there, not an argv element.
  function launchInTerminal(path) {
    if (scriptProcess.running) return
    root.scriptLaunched = true
    scriptProcess.command = ["omarchy-launch-floating-terminal-with-presentation",
                             Util.shellQuote(path)]
    scriptProcess.running = true
  }

  Process {
    id: scriptProcess
    stdout: StdioCollector { waitForEnd: true }
    onRunningChanged: if (!running) root.refreshStatus()
  }

  // The figure is set up but some other image is the background right now:
  // the picker was used, or a theme without a still was switched to. One
  // click puts it back, through the CLI, which renders the still first if
  // the theme has none.
  function selectNow() {
    if (selectProcess.running) return
    selectProcess.running = true
  }

  Process {
    id: selectProcess
    command: [root.cli, "select"]
    stdout: StdioCollector { waitForEnd: true }
    onRunningChanged: if (!running) root.refreshStatus()
  }

  // One sentence per missing piece, for the set-up state.
  function missingText() {
    var s = root.status
    var out = []
    if (!s.cava) out.push("cava, the spectrum analyser the figure listens to, is not installed.")
    if (!s.launcher || !s.renderer) out.push("The omathematic commands are not linked into ~/.local/bin.")
    if (!s.hook) out.push("The theme hook is not installed, so a theme change would not redraw the still frame.")
    if (!s.still) out.push("There is no still frame for the current theme, so the background picker cannot offer the figure.")
    return out.join("\n")
  }
  property var values: Config.defaults()
  property bool loaded: false
  property var sources: []

  readonly property string motifId: Config.motifOf(values)
  readonly property var motif: Cat.motif(motifId)
  readonly property bool paused: Config.flag(values, motifId, "paused")

  function section() {
    var s = values[motifId]
    return (s && typeof s === "object") ? s : {}
  }

  // Resolved exactly the way the shell resolves it, limits included, so a
  // slider reads back the number the wallpaper is actually drawing with.
  function mval(key) { return Config.num(values, motifId, key) }
  function sval(key) { return Config.num(values, motifId, key) }
  function mstr(key) { return Config.str(values, motifId, key) }

  function save() {
    if (!loaded) return
    configFile.setText(JSON.stringify(values, null, 2) + "\n")
  }

  function clone(o) {
    var out = {}
    for (var k in o) out[k] = o[k]
    return out
  }

  function putShared(key, v) {
    var next = clone(values)
    next[key] = v
    values = next
    save()
  }

  function putMotif(key, v) {
    var next = clone(values)
    var s = clone(section())
    s[key] = v
    next[motifId] = s
    values = next
    save()
  }

  function chooseMotif(id) {
    putShared("motif", id)
  }

  // Picking a formula also moves the camera: each one reads best from its own
  // angle, and leaving the last one's setup makes a new formula look wrong.
  function chooseFormula(id) {
    var next = clone(values)
    next[motifId] = Config.applyFormula(clone(section()), motifId, id)
    values = next
    save()
  }

  function togglePause() { putShared("paused", !paused) }
  function reseed() { putMotif("seed", Math.round(Math.random() * 100000) / 100) }

  function resetAll() {
    values = Config.defaults()
    save()
  }

  function sourceOptions() {
    var out = [{ value: "all", label: "All outputs" },
               { value: "default", label: "Default output" }]
    for (var i = 0; i < sources.length; ++i)
      out.push({ value: sources[i].name,
                 label: sources[i].label + (sources[i].running ? "  ·  playing" : "") })
    return out
  }

  FileView {
    id: configFile
    path: root.configPath
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    // Merged by the same code the shell merges it with, so what the panel
    // shows and what the wallpaper draws cannot disagree about a default.
    onLoaded: { root.values = Config.merge(text()); root.loaded = true }
    onLoadFailed: { root.values = Config.defaults(); root.loaded = true }
  }

  Process {
    id: scan
    running: root.opened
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
          out.push({ "name": parts[0],
                     "label": parts[0].replace(/^alsa_output\./, "").replace(/\.monitor$/, ""),
                     "running": parts[1].trim() === "RUNNING" })
        }
        root.sources = out
      }
    }
  }

  Timer {
    interval: 2000
    running: root.opened
    repeat: true
    onTriggered: if (!scan.running) scan.running = true
  }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    // nf-md-sine-wave, and nf-md-pause while stopped. Plain U+223F looks right
    // in an editor but is absent from the Nerd Fonts, so the slot renders empty.
    text: root.paused ? "󰏤" : "󰥛"
    tooltipText: !root.ready ? "omathematic-backgrounds — not set up"
      : root.paused ? "omathematic-backgrounds — paused"
      : "omathematic-backgrounds"
    onPressed: function(b) {
      if (b === Qt.RightButton) root.togglePause()
      else root.toggle()
    }
  }

  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: keyCatcher
    contentWidth: panel.fittedContentWidth(Style.space(400))
    // Capped, and scrolled past the cap. Three motifs, their formulas and
    // fourteen sliders come to more than a screen is tall, and a panel that
    // long is unusable twice over: it covers the desktop it is there to adjust,
    // and everything below the cut is simply unreachable.
    contentHeight: panel.fittedContentHeight(outer.implicitHeight, Style.space(520))

    PanelKeyCatcher {
      id: keyCatcher
      anchors.fill: parent
      onCloseRequested: root.close()
      onTabRequested: function(direction) { root.switchPanel(direction) }

      Flickable {
        id: scroller
        anchors.fill: parent
        contentWidth: width
        contentHeight: outer.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        // Nothing to drag while it all fits, so a click never turns into a
        // flick and the sliders keep every pointer event that is theirs.
        interactive: contentHeight > height
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

        Column {
          id: outer
          // Out from under the scrollbar when there is one, so it never sits
          // on top of a slider's value.
          width: scroller.width - (scroller.interactive ? Style.space(12) : 0)
          spacing: Style.space(10)

          // ---------- Not set up ----------
          Column {
            width: parent.width
            visible: !root.ready
            spacing: Style.space(8)

            Text {
              width: parent.width
              text: "omathematic-backgrounds is not set up on this machine."
              color: Qt.darker(root.bar.foreground, 1.3)
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.bodySmall
              wrapMode: Text.WordWrap
            }

            Text {
              width: parent.width
              text: root.missingText()
              visible: text !== ""
              color: Qt.darker(root.bar.foreground, 1.6)
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.caption
              wrapMode: Text.WordWrap
            }

            Text {
              width: parent.width
              text: "Setting up installs cava, links the two commands and the theme hook, draws a still frame for every theme and selects the wallpaper. It opens a terminal"
                    + (root.status.cava ? "." : " and asks for sudo once, for the package.")
              color: Qt.darker(root.bar.foreground, 1.6)
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.caption
              wrapMode: Text.WordWrap
            }

            Button {
              text: "Set up omathematic-backgrounds"
              bordered: true
              enabled: !root.scriptLaunched
              opacity: root.scriptLaunched ? 0.5 : 1.0
              foreground: root.bar.foreground
              fontFamily: root.bar.fontFamily
              onClicked: root.installNow()
            }
          }

          // ---------- Another image is showing ----------
          Column {
            width: parent.width
            visible: root.ready && !root.selected
            spacing: Style.space(6)

            Text {
              width: parent.width
              text: "The figure is not the background right now."
              color: Qt.darker(root.bar.foreground, 1.3)
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.bodySmall
              wrapMode: Text.WordWrap
            }

            Button {
              text: "Show the figure"
              tooltipText: "Makes it the current theme's background; the picker can bring any other image back"
              bordered: true
              foreground: root.bar.foreground
              fontFamily: root.bar.fontFamily
              onClicked: root.selectNow()
            }
          }

          // ---------- The controls ----------
          Column {
            id: column
            width: parent.width
            visible: root.ready
            spacing: Style.space(10)

            // ---------- Transport ----------
            Row {
              width: parent.width
              spacing: Style.space(8)

              Button {
                text: root.paused ? "󰐊  Play" : "󰏤  Pause"
                bordered: true
                foreground: root.bar.foreground
                fontFamily: root.bar.fontFamily
                onClicked: root.togglePause()
              }

              Button {
                text: "New figure"
                bordered: true
                foreground: root.bar.foreground
                fontFamily: root.bar.fontFamily
                onClicked: root.reseed()
              }

              Button {
                text: "Reset"
                bordered: true
                foreground: root.bar.foreground
                fontFamily: root.bar.fontFamily
                onClicked: root.resetAll()
              }
            }

            Text {
              width: parent.width
              visible: root.paused
              text: "Paused — nothing is being redrawn."
              color: Qt.darker(root.bar.foreground, 1.4)
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.caption
            }

            // ---------- Motif ----------
            PanelSectionHeader {
              width: parent.width
              text: "FIGURE"
              foreground: root.bar.foreground
              fontFamily: root.bar.fontFamily
            }

            Repeater {
              model: Cat.MOTIFS
              Rectangle {
                required property var modelData
                width: column.width
                height: Style.space(38)
                radius: Style.space(6)
                readonly property bool current: root.motifId === modelData.id
                color: current
                  ? Qt.rgba(root.bar.foreground.r, root.bar.foreground.g, root.bar.foreground.b, 0.14)
                  : (hoverM.hovered ? Qt.rgba(root.bar.foreground.r, root.bar.foreground.g, root.bar.foreground.b, 0.06)
                                    : "transparent")

                Column {
                  anchors.left: parent.left
                  anchors.leftMargin: Style.space(10)
                  anchors.right: parent.right
                  anchors.rightMargin: Style.space(10)
                  anchors.verticalCenter: parent.verticalCenter
                  spacing: Style.space(1)

                  Text {
                    text: modelData.label
                    color: root.bar.foreground
                    font.family: root.bar.fontFamily
                    font.pixelSize: Style.font.body
                    font.bold: parent.parent.current
                  }
                  Text {
                    text: modelData.blurb
                    color: Qt.darker(root.bar.foreground, 1.5)
                    font.family: root.bar.fontFamily
                    font.pixelSize: Style.font.caption
                    elide: Text.ElideRight
                    width: parent.width
                  }
                }

                HoverHandler { id: hoverM }
                TapHandler { onTapped: root.chooseMotif(modelData.id) }
              }
            }

            // ---------- Formula ----------
            PanelSectionHeader {
              width: parent.width
              text: "FORMULA"
              foreground: root.bar.foreground
              fontFamily: root.bar.fontFamily
            }

            Repeater {
              model: root.motif.formulas
              Rectangle {
                required property var modelData
                width: column.width
                height: Style.space(38)
                radius: Style.space(6)
                readonly property bool current: root.mstr("formula") === modelData.id
                color: current
                  ? Qt.rgba(root.bar.foreground.r, root.bar.foreground.g, root.bar.foreground.b, 0.14)
                  : (hoverF.hovered ? Qt.rgba(root.bar.foreground.r, root.bar.foreground.g, root.bar.foreground.b, 0.06)
                                    : "transparent")

                Column {
                  anchors.left: parent.left
                  anchors.leftMargin: Style.space(10)
                  anchors.right: parent.right
                  anchors.rightMargin: Style.space(10)
                  anchors.verticalCenter: parent.verticalCenter
                  spacing: Style.space(1)

                  Text {
                    text: modelData.label
                    color: root.bar.foreground
                    font.family: root.bar.fontFamily
                    font.pixelSize: Style.font.body
                    font.bold: parent.parent.current
                  }
                  Text {
                    text: modelData.blurb
                    color: Qt.darker(root.bar.foreground, 1.5)
                    font.family: root.bar.fontFamily
                    font.pixelSize: Style.font.caption
                    elide: Text.ElideRight
                    width: parent.width
                  }
                }

                HoverHandler { id: hoverF }
                TapHandler { onTapped: root.chooseFormula(modelData.id) }
              }
            }

            // ---------- This figure's own parameters ----------
            PanelSectionHeader {
              width: parent.width
              text: root.motif.label.toUpperCase() + " · SHAPE"
              foreground: root.bar.foreground
              fontFamily: root.bar.fontFamily
            }

            Repeater {
              model: root.motif.params
              Item {
                required property var modelData
                width: column.width
                implicitHeight: Style.space(28)

                Text {
                  id: mLabel
                  text: modelData.label
                  color: Qt.darker(root.bar.foreground, 1.3)
                  font.family: root.bar.fontFamily
                  font.pixelSize: Style.font.caption
                  anchors.left: parent.left
                  anchors.verticalCenter: parent.verticalCenter
                  width: Style.space(92)
                  elide: Text.ElideRight
                }

                PanelSlider {
                  bar: root.bar
                  anchors.left: mLabel.right
                  anchors.right: mOut.left
                  anchors.rightMargin: Style.space(8)
                  anchors.verticalCenter: parent.verticalCenter
                  minimum: modelData.min
                  maximum: modelData.max
                  step: modelData.step
                  integer: modelData.integer === true
                  value: root.mval(modelData.key)
                  onMoved: function(v) {
                    root.putMotif(modelData.key,
                      modelData.integer === true ? Math.round(v) : Math.round(v * 1000) / 1000)
                  }
                }

                Text {
                  id: mOut
                  text: modelData.integer === true
                    ? String(Math.round(root.mval(modelData.key)))
                    : Number(root.mval(modelData.key)).toFixed(2)
                  color: root.bar.foreground
                  font.family: root.bar.fontFamily
                  font.pixelSize: Style.font.caption
                  anchors.right: parent.right
                  anchors.verticalCenter: parent.verticalCenter
                  horizontalAlignment: Text.AlignRight
                  width: Style.space(38)
                }
              }
            }

            // ---------- Sound and colour, whatever is drawn ----------
            PanelSectionHeader {
              width: parent.width
              text: "SOUND & COLOUR"
              foreground: root.bar.foreground
              fontFamily: root.bar.fontFamily
            }

            Dropdown {
              width: parent.width
              label: "Listen to"
              foreground: root.bar.foreground
              fontFamily: root.bar.fontFamily
              value: root.mstr("audioSource")
              options: root.sourceOptions()
              onChanged: function(v) { root.putShared("audioSource", v) }
            }

            Repeater {
              model: Cat.SHARED
              Item {
                required property var modelData
                width: column.width
                implicitHeight: Style.space(28)

                Text {
                  id: sLabel
                  text: modelData.label
                  color: Qt.darker(root.bar.foreground, 1.3)
                  font.family: root.bar.fontFamily
                  font.pixelSize: Style.font.caption
                  anchors.left: parent.left
                  anchors.verticalCenter: parent.verticalCenter
                  width: Style.space(92)
                  elide: Text.ElideRight
                }

                PanelSlider {
                  bar: root.bar
                  anchors.left: sLabel.right
                  anchors.right: sOut.left
                  anchors.rightMargin: Style.space(8)
                  anchors.verticalCenter: parent.verticalCenter
                  minimum: modelData.min
                  maximum: modelData.max
                  step: modelData.step
                  integer: modelData.integer === true
                  value: root.sval(modelData.key)
                  onMoved: function(v) {
                    root.putShared(modelData.key,
                      modelData.integer === true ? Math.round(v) : Math.round(v * 1000) / 1000)
                  }
                }

                Text {
                  id: sOut
                  text: modelData.integer === true
                    ? String(Math.round(root.sval(modelData.key)))
                    : Number(root.sval(modelData.key)).toFixed(3)
                  color: root.bar.foreground
                  font.family: root.bar.fontFamily
                  font.pixelSize: Style.font.caption
                  anchors.right: parent.right
                  anchors.verticalCenter: parent.verticalCenter
                  horizontalAlignment: Text.AlignRight
                  width: Style.space(38)
                }
              }
            }
          }

          // ---------- Uninstall, whenever it is set up ----------
          // Puts an ordinary background back and removes what install.sh
          // put in place; the plugin itself is then removed with
          // `omarchy plugin remove`, which the script prints.
          Column {
            width: parent.width
            visible: root.ready
            spacing: Style.space(4)

            Button {
              text: "Uninstall omathematic-backgrounds"
              tooltipText: "Puts an ordinary background back, then removes the stills, the hook and the commands. Your settings stay."
              bordered: true
              enabled: !root.scriptLaunched
              opacity: root.scriptLaunched ? 0.5 : 1.0
              foreground: root.bar.foreground
              fontFamily: root.bar.fontFamily
              onClicked: root.uninstallNow()
            }
          }
        }
      }
    }
  }
}
