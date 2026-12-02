import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons
import qs.Ui

Item {
  id: root

  component PlayButton: Rectangle {
    id: play
    property string caption: "PLAY"
    property bool primary: true
    signal clicked()
    implicitWidth: primary ? Style.space(168) : Style.space(108)
    implicitHeight: Style.space(40)
    radius: root.steamRadius
    opacity: enabled ? 1 : 0.45
    color: {
      if (play.primary) return root.steamBlue
      return playMouse.containsMouse ? root.steamHover : root.steamCard
    }
    border.width: play.primary ? 0 : 1
    border.color: root.steamLine
    Row {
      anchors.centerIn: parent
      spacing: Style.space(8)
      Text {
        visible: play.primary
        text: "▶"
        color: play.primary ? root.steamOnAccent : root.steamText
        font.family: root.fontFamily
        font.pixelSize: Style.font.body
        anchors.verticalCenter: parent.verticalCenter
      }
      Text {
        text: play.caption
        color: play.primary ? root.steamOnAccent : root.steamText
        font.family: root.fontFamily
        font.pixelSize: Style.font.body
        font.bold: true
        font.letterSpacing: 0.6
        anchors.verticalCenter: parent.verticalCenter
      }
    }
    MouseArea {
      id: playMouse
      anchors.fill: parent
      hoverEnabled: true
      enabled: play.enabled
      onClicked: play.clicked()
    }
  }

  component TabLabel: Item {
    id: tab
    property string caption: ""
    property bool active: false
    property string badge: ""
    signal clicked()
    implicitWidth: tabRow.implicitWidth
    implicitHeight: Style.space(32)
    Row {
      id: tabRow
      spacing: Style.space(6)
      Text {
        text: tab.caption
        color: tab.active ? root.steamBlue : (tabMouse.containsMouse ? root.steamText : root.steamMuted)
        font.family: root.fontFamily
        font.pixelSize: Style.font.bodySmall
        font.bold: true
        font.capitalization: Font.AllUppercase
      }
      Rectangle {
        visible: tab.badge !== ""
        width: badgeText.implicitWidth + Style.space(8)
        height: Style.space(16)
        radius: height / 2
        color: root.steamUrgent
        anchors.verticalCenter: parent.verticalCenter
        Text {
          id: badgeText
          anchors.centerIn: parent
          text: tab.badge
          color: root.steamBg
          font.family: root.fontFamily
          font.pixelSize: Style.font.caption
          font.bold: true
        }
      }
    }
    Rectangle {
      anchors.bottom: parent.bottom
      width: parent.width
      height: tab.active ? 2 : 0
      color: root.steamBlue
    }
    MouseArea {
      id: tabMouse
      anchors.fill: parent
      hoverEnabled: true
      onClicked: tab.clicked()
    }
  }

  component Tag: Rectangle {
    id: tag
    property string caption: ""
    property bool active: false
    signal clicked()
    Layout.fillWidth: true
    Layout.preferredHeight: Style.space(28)
    radius: root.steamRadius
    color: tag.active ? root.steamSelected : (tagMouse.containsMouse ? root.steamHover : root.steamCard)
    border.width: 1
    border.color: tag.active ? root.steamBlue : root.steamLine
    Text {
      anchors.centerIn: parent
      width: parent.width - Style.space(6)
      horizontalAlignment: Text.AlignHCenter
      elide: Text.ElideRight
      text: tag.caption
      color: tag.active ? root.steamBlue : root.steamMuted
      font.family: root.fontFamily
      font.pixelSize: Style.font.bodySmall
      font.bold: tag.active
    }
    MouseArea {
      id: tagMouse
      anchors.fill: parent
      hoverEnabled: true
      onClicked: tag.clicked()
    }
  }

  property var shell: null
  property var manifest: null
  property bool opened: false

  readonly property string py: Quickshell.env("HOME") + "/.config/omarchy/plugins/game.manager/game_manager.py"
  readonly property color steamText: Color.menu.text
  readonly property color steamMuted: Util.alpha(Color.menu.text, 0.62)
  readonly property color steamBlue: Color.accent
  readonly property color steamBg: Color.menu.background
  readonly property color steamSide: Util.alpha(Color.menu.text, 0.06)
  readonly property color steamLine: Color.menu.border
  readonly property color steamSelected: Color.menu.selectedBackground
  readonly property color steamHover: Util.alpha(Color.accent, 0.18)
  readonly property color steamCard: Util.alpha(Color.menu.text, 0.08)
  readonly property color steamUrgent: Color.urgent
  readonly property color steamOnAccent: Color.menu.background
  readonly property int steamRadius: Style.cornerRadius
  readonly property string fontFamily: Style.font.menuFamily
  property string page: "home"
  property string filterText: ""

  property string selectedId: ""
  property var gamesRaw: []
  property var resolutions: ["1024x768"]
  property string gpuSig: ""
  property bool protonReady: false
  property string notice: ""
  property bool noticeError: false
  property bool busy: false
  property string pending: ""
  property string actionOut: ""
  property string actionErr: ""
  property string detailSig: ""

  function open(payloadJson) {
    root.opened = true
    root.notice = ""
    root.noticeError = false
    Qt.callLater(function() { keyCatcher.forceActiveFocus() })
    root.refresh()
  }

  function close() {
    root.opened = false
  }

  function dismiss() {
    root.close()
    if (root.shell && typeof root.shell.hide === "function")
      root.shell.hide((root.manifest && root.manifest.id) || "game.manager")
  }

  function toggle() {
    if (root.opened) root.dismiss()
    else root.open("{}")
  }

  function current() {
    for (var i = 0; i < root.gamesRaw.length; i++) {
      if (root.gamesRaw[i].id === root.selectedId) return root.gamesRaw[i]
    }
    return null
  }

  function refresh() {
    loadProc.running = false
    loadProc.running = true
  }

  function fillDetails(force) {
    var game = root.current()
    if (!game) {
      files.clear()
      logView.text = ""
      root.detailSig = ""
      return
    }
    var sig = JSON.stringify([game.id, game.fullscreen, game.resolution, game.gpu, game.dllOverrides, game.running, game.files, game.log, game.launchLog])
    if (!force && sig === root.detailSig) return
    root.detailSig = sig
    files.clear()
    if (force || !dllField.activeFocus)
      dllField.text = game.dllOverrides || ""
    for (var i = 0; i < game.files.length; i++) {
      var row = game.files[i]
      files.append({
        fileName: row.name,
        note: row.note || "",
        required: !!row.required,
        ok: !!row.ok
      })
    }
    var lines = game.log || []
    var launch = game.launchLog || []
    var text = lines.join("\n")
    if (launch.length) {
      if (text) text += "\n"
      text += launch.join("\n")
    }
    logView.text = text || "No log yet. Play the game and the Proton log shows up here."
  }

  function ingest(text) {
    var data = {}
    try {
      data = JSON.parse(text || "{}")
    } catch (e) {
      root.notice = "Could not read the library"
      root.noticeError = true
      return
    }
    if (!data.ok) {
      root.notice = data.error || "Could not read the library"
      root.noticeError = true
      return
    }
    root.gamesRaw = data.games || []
    root.resolutions = data.resolutions || root.resolutions
    root.protonReady = !!data.protonReady
    var gpuList = data.gpus || []
    var gpuSig = JSON.stringify(gpuList)
    if (gpuSig !== root.gpuSig) {
      root.gpuSig = gpuSig
      gpuChoices.clear()
      for (var g = 0; g < gpuList.length; g++)
        gpuChoices.append({ gpuId: gpuList[g].id, gpuName: gpuList[g].name })
    }
    var sameList = games.count === root.gamesRaw.length
    if (sameList) {
      for (var n = 0; n < root.gamesRaw.length; n++) {
        if (games.get(n).gameId !== root.gamesRaw[n].id) sameList = false
      }
    }
    if (!sameList) {
      games.clear()
      for (var i = 0; i < root.gamesRaw.length; i++) {
        var game = root.gamesRaw[i]
        games.append({ gameId: game.id, gameName: game.name, running: !!game.running, cover: game.cover || "" })
      }
    } else {
      for (var k = 0; k < root.gamesRaw.length; k++) {
        games.setProperty(k, "running", !!root.gamesRaw[k].running)
        games.setProperty(k, "cover", root.gamesRaw[k].cover || "")
      }
    }
    var still = false
    for (var j = 0; j < root.gamesRaw.length; j++) {
      if (root.gamesRaw[j].id === root.selectedId) still = true
    }
    if (!still)
      root.selectedId = root.gamesRaw.length ? root.gamesRaw[0].id : ""
    root.fillDetails(false)
  }

  function run(action, body) {
    if (root.busy) return
    root.busy = true
    root.pending = action
    root.actionOut = ""
    root.actionErr = ""
    actionProc.command = ["python3", root.py, "api", action, JSON.stringify(body || {})]
    actionProc.running = true
  }

  function update(patch) {
    var game = root.current()
    if (!game) return
    patch.id = game.id
    root.run("update", patch)
  }

  function tint(name) {
    var palette = ["#1a9fff", "#4c6b22", "#8c3a3a", "#67c1f5", "#b68b2d", "#3d5a73", "#6b4c7a"]
    var hash = 0
    var text = name || ""
    for (var i = 0; i < text.length; i++)
      hash = (hash * 33 + text.charCodeAt(i)) >>> 0
    return palette[hash % palette.length]
  }

  function missingCount() {
    var count = 0
    for (var i = 0; i < files.count; i++) {
      if (!files.get(i).ok) count++
    }
    return count
  }

  function matches(name) {
    var query = root.filterText.toLowerCase().trim()
    if (!query) return true
    return name.toLowerCase().indexOf(query) !== -1
  }

  function filePayload(extraName) {
    var rows = []
    for (var i = 0; i < files.count; i++) {
      var row = files.get(i)
      rows.push({ name: row.fileName, required: row.required, note: row.note })
    }
    if (extraName)
      rows.push({ name: extraName, required: true, note: "Added from the library" })
    return rows
  }

  ListModel { id: games }
  ListModel { id: gpuChoices }
  ListModel { id: files }
  ListModel { id: found }

  Process {
    id: loadProc
    command: ["python3", root.py, "api", "get"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.ingest(text)
    }
    stderr: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var err = String(text || "").trim()
        if (err) {
          root.notice = err
          root.noticeError = true
        }
      }
    }
  }

  Process {
    id: actionProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.actionOut = String(text || "")
    }
    stderr: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.actionErr = String(text || "").trim()
    }
    onExited: function(exitCode) {
      root.busy = false
      var failed = exitCode !== 0
      var message = failed ? (root.actionErr || "That did not work") : "Done"
      try {
        var data = JSON.parse(root.actionOut || "{}")
        if (data.message) message = data.message
        if (data.warning) message += " " + data.warning
        if (failed && data.error) message = data.error
        if (root.pending === "scan" && data.found) {
          found.clear()
          for (var i = 0; i < data.found.length; i++)
            found.append({ gameName: data.found[i].name, exe: data.found[i].exe })
          if (!data.found.length) message = "No new games in Downloads"
        }
      } catch (e) {}
      root.notice = message
      root.noticeError = failed
      if (root.pending !== "scan") root.refresh()
    }
  }

  Timer {
    interval: 2000
    repeat: true
    running: root.opened
    onTriggered: if (!root.busy) root.refresh()
  }


  PanelWindow {
    id: panel
    visible: root.opened
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    WlrLayershell.namespace: "game-manager"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    exclusionMode: ExclusionMode.Ignore

    Rectangle { anchors.fill: parent; color: Color.menu.scrim }
    MouseArea { anchors.fill: parent; onClicked: root.dismiss() }

    Rectangle {
      id: window
      anchors.centerIn: parent
      width: Math.min(panel.width - Style.space(64), Style.space(1560))
      height: Math.min(panel.height - Style.space(48), Style.space(960))
      color: root.steamBg
      radius: root.steamRadius
      clip: true
      border.width: 1
      border.color: root.steamLine

      MouseArea { anchors.fill: parent }
      Item {
        id: keyCatcher
        anchors.fill: parent
        focus: true
        Keys.priority: Keys.BeforeItem
        Keys.onEscapePressed: function(event) { root.dismiss(); event.accepted = true }
      }

      ColumnLayout {
        anchors.fill: parent
        spacing: 0

        Rectangle {
          Layout.fillWidth: true
          Layout.preferredHeight: Style.space(36)
          color: root.steamSide
          RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Style.space(16)
            anchors.rightMargin: Style.space(8)
            spacing: Style.space(12)
            Text {
              text: "LIBRARY"
              color: root.steamBlue
              font.family: root.fontFamily
              font.pixelSize: Style.font.bodySmall
              font.bold: true
              font.letterSpacing: 1.2
            }
            Item { Layout.fillWidth: true }
            Text {
              text: root.protonReady ? "Proton ready" : "Proton not found"
              color: root.protonReady ? root.steamBlue : root.steamUrgent
              font.family: root.fontFamily
              font.pixelSize: Style.font.bodySmall
            }
            Rectangle {
              Layout.preferredWidth: Style.space(28)
              Layout.preferredHeight: Style.space(28)
              radius: 2
              color: closeMouse.containsMouse ? root.steamUrgent : "transparent"
              Text {
                anchors.centerIn: parent
                text: "✕"
                color: root.steamText
                font.family: root.fontFamily
                font.pixelSize: Style.font.body
              }
              MouseArea {
                id: closeMouse
                anchors.fill: parent
                hoverEnabled: true
                onClicked: root.dismiss()
              }
            }
          }
        }

        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: root.steamLine }

        RowLayout {
          Layout.fillWidth: true
          Layout.fillHeight: true
          spacing: 0

          Rectangle {
            Layout.preferredWidth: Style.space(300)
            Layout.fillHeight: true
            color: root.steamSide
            ColumnLayout {
              anchors.fill: parent
              spacing: Style.space(8)

            Rectangle {
              Layout.fillWidth: true
              Layout.preferredHeight: Style.space(32)
              Layout.leftMargin: Style.space(10)
              Layout.rightMargin: Style.space(10)
              Layout.topMargin: Style.space(10)
              color: root.steamCard
              radius: 2
              border.width: 1
              border.color: searchField.activeFocus ? root.steamBlue : root.steamLine
              TextInput {
                id: searchField
                anchors.fill: parent
                anchors.leftMargin: Style.space(10)
                anchors.rightMargin: Style.space(10)
                color: root.steamText
                font.family: root.fontFamily
                font.pixelSize: Style.font.bodySmall
                clip: true
                selectByMouse: true
                verticalAlignment: TextInput.AlignVCenter
                onTextChanged: root.filterText = text
              }
              Text {
                anchors.fill: parent
                anchors.leftMargin: Style.space(10)
                verticalAlignment: Text.AlignVCenter
                visible: searchField.text.length === 0 && !searchField.activeFocus
                text: "Search your library"
                color: root.steamMuted
                font.family: root.fontFamily
                font.pixelSize: Style.font.bodySmall
              }
            }

            Flickable {
              Layout.fillWidth: true
              Layout.fillHeight: true
              clip: true
              contentHeight: libraryColumn.implicitHeight
              Column {
                id: libraryColumn
                width: parent.width
                Repeater {
                  model: games
                  Rectangle {
                    required property string gameId
                    required property string gameName
                    required property bool running
                    required property string cover
                    visible: root.matches(gameName)
                    width: libraryColumn.width
                    height: visible ? Style.space(52) : 0
                    color: gameId === root.selectedId ? root.steamSelected : (rowMouse.containsMouse ? root.steamHover : "transparent")
                    Rectangle {
                      width: 3
                      height: parent.height
                      color: gameId === root.selectedId ? root.steamBlue : "transparent"
                    }
                    Rectangle {
                      anchors.left: parent.left
                      anchors.leftMargin: Style.space(12)
                      anchors.verticalCenter: parent.verticalCenter
                      width: Style.space(28)
                      height: Style.space(40)
                      radius: 2
                      color: root.tint(gameName)
                      clip: true
                      Image {
                        anchors.fill: parent
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: false
                        source: cover.length > 0 ? "file://" + cover : ""
                      }
                    }
                    Text {
                      anchors.left: parent.left
                      anchors.leftMargin: Style.space(48)
                      anchors.right: runningDot.left
                      anchors.rightMargin: Style.space(8)
                      anchors.verticalCenter: parent.verticalCenter
                      text: gameName
                      color: gameId === root.selectedId ? root.steamText : root.steamMuted
                      font.family: root.fontFamily
                      font.pixelSize: Style.font.body
                      elide: Text.ElideRight
                    }
                    Rectangle {
                      id: runningDot
                      anchors.right: parent.right
                      anchors.rightMargin: Style.space(12)
                      anchors.verticalCenter: parent.verticalCenter
                      width: Style.space(8)
                      height: Style.space(8)
                      radius: width / 2
                      visible: running
                      color: root.steamBlue
                    }
                    MouseArea {
                      id: rowMouse
                      anchors.fill: parent
                      hoverEnabled: true
                      onClicked: {
                        root.selectedId = gameId
                        root.page = "home"
                        root.fillDetails(true)
                        keyCatcher.forceActiveFocus()
                      }
                    }
                  }
                }

                Text {
                  width: parent.width
                  leftPadding: Style.space(12)
                  topPadding: Style.space(12)
                  visible: found.count > 0
                  text: "IN DOWNLOADS"
                  color: root.steamMuted
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.caption
                  font.bold: true
                  font.letterSpacing: 1
                }
                Repeater {
                  model: found
                  Rectangle {
                    required property string gameName
                    required property string exe
                    width: libraryColumn.width
                    height: Style.space(36)
                    color: foundMouse.containsMouse ? root.steamHover : "transparent"
                    Text {
                      anchors.fill: parent
                      anchors.leftMargin: Style.space(12)
                      anchors.rightMargin: Style.space(12)
                      verticalAlignment: Text.AlignVCenter
                      text: "+  " + gameName
                      color: root.steamBlue
                      font.family: root.fontFamily
                      font.pixelSize: Style.font.bodySmall
                      elide: Text.ElideRight
                    }
                    MouseArea {
                      id: foundMouse
                      anchors.fill: parent
                      hoverEnabled: true
                      onClicked: root.run("add", { name: gameName, exe: exe })
                    }
                  }
                }
              }
            }

            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: root.steamLine }

            Text {
              Layout.leftMargin: Style.space(12)
              text: root.busy && root.pending === "scan" ? "Scanning…" : "+ Add a Game"
              color: addMouse.containsMouse ? root.steamText : root.steamBlue
              font.family: root.fontFamily
              font.pixelSize: Style.font.bodySmall
              font.bold: true
              MouseArea {
                id: addMouse
                anchors.fill: parent
                hoverEnabled: true
                enabled: !root.busy
                onClicked: root.run("scan", {})
              }
            }

            Rectangle {
              Layout.fillWidth: true
              Layout.preferredHeight: Style.space(30)
              Layout.leftMargin: Style.space(10)
              Layout.rightMargin: Style.space(10)
              Layout.bottomMargin: Style.space(10)
              color: root.steamCard
              radius: 2
              border.width: 1
              border.color: root.steamLine
              TextInput {
                id: pathField
                anchors.fill: parent
                anchors.leftMargin: Style.space(8)
                anchors.rightMargin: Style.space(64)
                color: root.steamText
                font.family: root.fontFamily
                font.pixelSize: Style.font.bodySmall
                clip: true
                selectByMouse: true
                verticalAlignment: TextInput.AlignVCenter
                onAccepted: if (text.length > 0) { root.run("add", { exe: text }); text = "" }
              }
              Text {
                anchors.left: parent.left
                anchors.leftMargin: Style.space(8)
                anchors.verticalCenter: parent.verticalCenter
                visible: pathField.text.length === 0 && !pathField.activeFocus
                text: "Paste an .exe path"
                color: root.steamMuted
                font.family: root.fontFamily
                font.pixelSize: Style.font.bodySmall
              }
              Text {
                anchors.right: parent.right
                anchors.rightMargin: Style.space(8)
                anchors.verticalCenter: parent.verticalCenter
                text: "Add"
                color: pathField.text.length > 0 ? root.steamBlue : root.steamMuted
                font.family: root.fontFamily
                font.pixelSize: Style.font.bodySmall
                font.bold: true
                MouseArea {
                  anchors.fill: parent
                  enabled: pathField.text.length > 0 && !root.busy
                  onClicked: {
                    root.run("add", { exe: pathField.text })
                    pathField.text = ""
                  }
                }
              }
            }
            }
          }

          Rectangle { Layout.preferredWidth: 1; Layout.fillHeight: true; color: root.steamCard }

          ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0
            visible: root.selectedId !== "" && root.current() !== null

            Rectangle {
              Layout.fillWidth: true
              Layout.preferredHeight: Style.space(260)
              color: root.steamBg
              clip: true
              Image {
                anchors.fill: parent
                asynchronous: true
                fillMode: Image.PreserveAspectCrop
                source: {
                  var game = root.current()
                  return game && game.cover ? "file://" + game.cover : ""
                }
              }
              Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                  orientation: Gradient.Horizontal
                  GradientStop { position: 0.0; color: root.tint(root.current() ? root.current().name : "") }
                  GradientStop { position: 0.28; color: "transparent" }
                  GradientStop { position: 0.72; color: root.steamBg }
                  GradientStop { position: 1.0; color: root.steamBg }
                }
              }
              Column {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: Style.space(22)
                spacing: Style.space(4)
                Text {
                  text: root.current() && root.current().running ? "RUNNING" : "READY TO PLAY"
                  color: root.steamBlue
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.caption
                  font.bold: true
                  font.letterSpacing: 1.1
                }
                Text {
                  width: parent.width
                  text: root.current() ? root.current().name : ""
                  color: root.steamText
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.displayLarge
                  font.bold: true
                  elide: Text.ElideRight
                }
              }
            }

            RowLayout {
              Layout.fillWidth: true
              Layout.leftMargin: Style.space(22)
              Layout.rightMargin: Style.space(22)
              Layout.topMargin: Style.space(14)
              Layout.bottomMargin: Style.space(8)
              spacing: Style.space(8)
              PlayButton {
                caption: root.current() && root.current().running ? "PLAYING" : "PLAY"
                enabled: !root.busy && !(root.current() && root.current().running)
                onClicked: root.run("play", { id: root.selectedId })
              }
              PlayButton {
                caption: "QUIT"
                primary: false
                enabled: !root.busy
                onClicked: root.run("stop", { id: root.selectedId })
              }
              Item { Layout.fillWidth: true }
              Text {
                text: {
                  var game = root.current()
                  if (!game) return ""
                  var mode = game.fullscreen ? "Fullscreen" : "Windowed"
                  return mode + "  ·  " + game.resolution
                }
                color: root.steamMuted
                font.family: root.fontFamily
                font.pixelSize: Style.font.bodySmall
              }
            }

            RowLayout {
              Layout.fillWidth: true
              Layout.leftMargin: Style.space(22)
              Layout.rightMargin: Style.space(22)
              spacing: Style.space(18)
              TabLabel {
                caption: "Home"
                active: root.page === "home"
                onClicked: root.page = "home"
              }
              TabLabel {
                caption: "Settings"
                active: root.page === "settings"
                onClicked: root.page = "settings"
              }
              TabLabel {
                caption: "Files"
                active: root.page === "files"
                badge: files.count > 0 && root.missingCount() > 0 ? String(root.missingCount()) : ""
                onClicked: root.page = "files"
              }
              TabLabel {
                caption: "Log"
                active: root.page === "log"
                onClicked: root.page = "log"
              }
              Item { Layout.fillWidth: true }
              Text {
                text: "Remove"
                color: removeMouse.containsMouse ? root.steamUrgent : root.steamMuted
                font.family: root.fontFamily
                font.pixelSize: Style.font.bodySmall
                MouseArea {
                  id: removeMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  enabled: !root.busy
                  onClicked: root.run("remove", { id: root.selectedId })
                }
              }
            }
            Rectangle {
              Layout.fillWidth: true
              Layout.leftMargin: Style.space(22)
              Layout.rightMargin: Style.space(22)
              Layout.preferredHeight: 1
              color: root.steamLine
            }

            Item {
              Layout.fillWidth: true
              Layout.fillHeight: true
              Layout.margins: Style.space(22)

              Flickable {
                anchors.fill: parent
                visible: root.page === "home"
                clip: true
                contentHeight: homeColumn.implicitHeight
                Column {
                  id: homeColumn
                  width: parent.width
                  spacing: Style.space(12)
                  Text {
                    width: parent.width
                    wrapMode: Text.WordWrap
                    text: root.current() ? root.current().configNote : ""
                    color: root.steamMuted
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.body
                  }
                  Text {
                    width: parent.width
                    text: root.current() ? root.current().folder : ""
                    color: root.steamMuted
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.bodySmall
                    elide: Text.ElideMiddle
                  }
                  Rectangle {
                    width: parent.width
                    height: missingColumn.implicitHeight + Style.space(20)
                    visible: root.missingCount() > 0
                    radius: 2
                    color: root.steamCard
                    border.width: 1
                    border.color: root.steamUrgent
                    Column {
                      id: missingColumn
                      anchors.left: parent.left
                      anchors.right: parent.right
                      anchors.top: parent.top
                      anchors.margins: Style.space(10)
                      spacing: Style.space(4)
                      Text {
                        text: "REQUIRED BEFORE PLAY"
                        color: root.steamUrgent
                        font.family: root.fontFamily
                        font.pixelSize: Style.font.caption
                        font.bold: true
                        font.letterSpacing: 1
                      }
                      Repeater {
                        model: files
                        Text {
                          required property string fileName
                          required property bool ok
                          required property string note
                          visible: !ok
                          width: missingColumn.width
                          text: fileName + (note ? "  —  " + note : "")
                          color: root.steamText
                          font.family: root.fontFamily
                          font.pixelSize: Style.font.bodySmall
                          wrapMode: Text.WordWrap
                        }
                      }
                    }
                  }
                  Text {
                    visible: root.missingCount() === 0 && files.count > 0
                    text: "All required files are next to the game."
                    color: root.steamBlue
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.body
                  }
                }
              }

              Flickable {
                anchors.fill: parent
                visible: root.page === "settings"
                clip: true
                contentHeight: settingsColumn.implicitHeight
                Column {
                  id: settingsColumn
                  width: parent.width
                  spacing: Style.space(10)
                  Text {
                    text: "DISPLAY"
                    color: root.steamMuted
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.caption
                    font.bold: true
                    font.letterSpacing: 1
                  }
                  GridLayout {
                    width: parent.width
                    columns: 2
                    columnSpacing: Style.space(6)
                    rowSpacing: Style.space(6)
                    Tag {
                      caption: "Windowed"
                      active: root.current() && !root.current().fullscreen
                      onClicked: root.update({ fullscreen: false, dllOverrides: dllField.text })
                    }
                    Tag {
                      caption: "Fullscreen"
                      active: root.current() && !!root.current().fullscreen
                      onClicked: root.update({ fullscreen: true, dllOverrides: dllField.text })
                    }
                  }
                  Text {
                    text: "RESOLUTION"
                    color: root.steamMuted
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.caption
                    font.bold: true
                    font.letterSpacing: 1
                  }
                  GridLayout {
                    width: parent.width
                    columns: 5
                    columnSpacing: Style.space(6)
                    rowSpacing: Style.space(6)
                    Repeater {
                      model: root.resolutions
                      Tag {
                        required property string modelData
                        caption: modelData
                        active: root.current() && root.current().resolution === modelData
                        onClicked: root.update({ resolution: modelData, dllOverrides: dllField.text })
                      }
                    }
                  }
                  Text {
                    text: "GPU"
                    color: root.steamMuted
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.caption
                    font.bold: true
                    font.letterSpacing: 1
                  }
                  GridLayout {
                    width: parent.width
                    columns: 2
                    columnSpacing: Style.space(6)
                    rowSpacing: Style.space(6)
                    Repeater {
                      model: gpuChoices
                      Tag {
                        required property string gpuId
                        required property string gpuName
                        caption: gpuName
                        active: root.current() && root.current().gpu === gpuId
                        onClicked: root.update({ gpu: gpuId, dllOverrides: dllField.text })
                      }
                    }
                  }
                  Text {
                    text: "PROTON DLL OVERRIDES"
                    color: root.steamMuted
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.caption
                    font.bold: true
                    font.letterSpacing: 1
                  }
                  Rectangle {
                    width: parent.width
                    height: Style.space(32)
                    radius: 2
                    color: root.steamCard
                    border.width: 1
                    border.color: dllField.activeFocus ? root.steamBlue : root.steamLine
                    TextInput {
                      id: dllField
                      anchors.fill: parent
                      anchors.leftMargin: Style.space(8)
                      anchors.rightMargin: Style.space(8)
                      color: root.steamText
                      font.family: root.fontFamily
                      font.pixelSize: Style.font.bodySmall
                      clip: true
                      selectByMouse: true
                      verticalAlignment: TextInput.AlignVCenter
                    }
                  }
                  PlayButton {
                    caption: "SAVE"
                    primary: false
                    enabled: !root.busy
                    onClicked: root.update({ dllOverrides: dllField.text, files: root.filePayload("") })
                  }
                }
              }

              ColumnLayout {
                anchors.fill: parent
                visible: root.page === "files"
                spacing: Style.space(8)
                Flickable {
                  Layout.fillWidth: true
                  Layout.fillHeight: true
                  clip: true
                  contentHeight: fileColumn.implicitHeight
                  Column {
                    id: fileColumn
                    width: parent.width
                    spacing: Style.space(4)
                    Repeater {
                      model: files
                      Rectangle {
                        required property string fileName
                        required property string note
                        required property bool ok
                        required property bool required
                        width: fileColumn.width
                        height: Style.space(44)
                        radius: 2
                        color: root.steamCard
                        Rectangle {
                          width: 3
                          height: parent.height
                          color: ok ? root.steamBlue : root.steamUrgent
                        }
                        Column {
                          anchors.left: parent.left
                          anchors.right: parent.right
                          anchors.verticalCenter: parent.verticalCenter
                          anchors.leftMargin: Style.space(12)
                          anchors.rightMargin: Style.space(12)
                          spacing: 2
                          Text {
                            width: parent.width
                            text: (ok ? "Present" : "Missing") + "   " + fileName
                            color: ok ? root.steamText : root.steamUrgent
                            font.family: root.fontFamily
                            font.pixelSize: Style.font.body
                            elide: Text.ElideRight
                          }
                          Text {
                            width: parent.width
                            visible: note !== ""
                            text: (required ? "Required" : "Optional") + "  ·  " + note
                            color: root.steamMuted
                            font.family: root.fontFamily
                            font.pixelSize: Style.font.bodySmall
                            elide: Text.ElideRight
                          }
                        }
                      }
                    }
                  }
                }
                RowLayout {
                  Layout.fillWidth: true
                  spacing: Style.space(8)
                  Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Style.space(32)
                    radius: 2
                    color: root.steamCard
                    border.width: 1
                    border.color: root.steamLine
                    TextInput {
                      id: fileField
                      anchors.fill: parent
                      anchors.leftMargin: Style.space(8)
                      anchors.rightMargin: Style.space(8)
                      color: root.steamText
                      font.family: root.fontFamily
                      font.pixelSize: Style.font.bodySmall
                      clip: true
                      selectByMouse: true
                      verticalAlignment: TextInput.AlignVCenter
                    }
                    Text {
                      anchors.left: parent.left
                      anchors.leftMargin: Style.space(8)
                      anchors.verticalCenter: parent.verticalCenter
                      visible: fileField.text.length === 0 && !fileField.activeFocus
                      text: "Add a file the game needs, like d3dx9_27.dll"
                      color: root.steamMuted
                      font.family: root.fontFamily
                      font.pixelSize: Style.font.bodySmall
                    }
                  }
                  PlayButton {
                    caption: "ADD"
                    primary: false
                    enabled: fileField.text.length > 0 && !root.busy
                    onClicked: {
                      root.update({ files: root.filePayload(fileField.text), dllOverrides: dllField.text })
                      fileField.text = ""
                    }
                  }
                }
              }

              ColumnLayout {
                anchors.fill: parent
                visible: root.page === "log"
                spacing: Style.space(8)
                Rectangle {
                  Layout.fillWidth: true
                  Layout.fillHeight: true
                  radius: 2
                  color: root.steamCard
                  border.width: 1
                  border.color: root.steamLine
                  clip: true
                  Flickable {
                    id: logFlick
                    anchors.fill: parent
                    anchors.margins: Style.space(10)
                    contentWidth: width
                    contentHeight: logView.implicitHeight
                    clip: true
                    Text {
                      id: logView
                      width: logFlick.width
                      wrapMode: Text.WordWrap
                      color: root.steamMuted
                      font.family: Style.font.family
                      font.pixelSize: Style.font.bodySmall
                      text: ""
                    }
                  }
                }
                RowLayout {
                  Layout.fillWidth: true
                  spacing: Style.space(8)
                  PlayButton {
                    caption: "REFRESH"
                    primary: false
                    onClicked: root.refresh()
                  }
                  PlayButton {
                    caption: "CLEAR"
                    primary: false
                    enabled: !root.busy
                    onClicked: root.run("log", { id: root.selectedId, clear: true })
                  }
                }
              }
            }

            Text {
              Layout.fillWidth: true
              Layout.leftMargin: Style.space(22)
              Layout.rightMargin: Style.space(22)
              Layout.bottomMargin: Style.space(10)
              Layout.preferredHeight: root.notice === "" ? 0 : implicitHeight
              visible: root.notice !== ""
              wrapMode: Text.WordWrap
              text: root.notice
              color: root.noticeError ? root.steamUrgent : root.steamBlue
              font.family: root.fontFamily
              font.pixelSize: Style.font.bodySmall
            }
          }

          Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: root.selectedId === "" || root.current() === null
            Text {
              anchors.centerIn: parent
              text: "Your library is empty.\nScan Downloads or paste an .exe path."
              horizontalAlignment: Text.AlignHCenter
              color: root.steamMuted
              font.family: root.fontFamily
              font.pixelSize: Style.font.body
            }
          }
        }
      }
    }
  }
}
