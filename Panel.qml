import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import qs.Ui
import qs.Commons
import "Settings.js" as Cat
// The two plugins are separate and neither can be a module of the other, but
// they sit side by side in the same directory and are useless apart: this one
// exists only to edit the file that one watches. So the numbers are imported
// from it rather than copied into here, where they would be a second set of
// defaults and presets free to drift from the ones the wallpaper actually uses.
import "../fernando.omathematic-backgrounds/settings.js" as Config

// Bar control for the animated wallpaper. It edits ~/.config/omarchy/omathematic-backgrounds.json
// and nothing else: the background service watches that file, so every change
// here lands on screen as it is made, with no IPC between the two plugins.
//
// The panel follows the shape of the settings -- pick a motif, pick one of its
// formulas, then adjust that motif's own parameters. A motif's parameters mean
// nothing outside it, so switching motifs leaves the other's settings alone.
Panel {
  id: root
  moduleName: "fernando.omathematic-control"
  ipcTarget: "fernando.omathematic-control"

  // The bar sizes a widget from its root item. Without these the slot is 0x0
  // and the button, anchored to fill it, draws nothing at all.
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  readonly property string configPath: Quickshell.env("HOME") + "/.config/omarchy/omathematic-backgrounds.json"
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
    tooltipText: root.paused ? "Waves — paused" : "Waves"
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
    contentHeight: panel.fittedContentHeight(column.implicitHeight, Style.space(520))

    PanelKeyCatcher {
      id: keyCatcher
      anchors.fill: parent
      onCloseRequested: root.close()
      onTabRequested: function(direction) { root.switchPanel(direction) }

      Flickable {
        id: scroller
        anchors.fill: parent
        contentWidth: width
        contentHeight: column.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        // Nothing to drag while it all fits, so a click never turns into a
        // flick and the sliders keep every pointer event that is theirs.
        interactive: contentHeight > height
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

        Column {
          id: column
          // Out from under the scrollbar when there is one, so it never sits
          // on top of a slider's value.
          width: scroller.width - (scroller.interactive ? Style.space(12) : 0)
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
      }
    }
  }
}
