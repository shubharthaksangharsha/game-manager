import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons

Item {
  id: root

  component PlayButton: Rectangle {
    id: play
    property string caption: "PLAY"
    property string glyph: "\uf04b"
    property bool primary: true
    signal clicked()
    implicitWidth: Math.max(primary ? Style.space(176) : Style.space(104), playRow.implicitWidth + Style.space(32))
    implicitHeight: Style.space(44)
    radius: Math.min(height / 2, root.steamRadius + Style.space(6))
    opacity: enabled ? 1 : 0.45
    color: {
      if (play.primary) return playMouse.containsMouse ? Qt.lighter(root.steamBlue, 1.12) : root.steamBlue
      return playMouse.containsMouse ? root.steamHover : root.steamCard
    }
    border.width: play.primary ? 0 : 1
    border.color: root.steamLine
    scale: playMouse.pressed ? 0.97 : 1
    Behavior on scale { NumberAnimation { duration: 90 } }
    Row {
      id: playRow
      anchors.centerIn: parent
      spacing: Style.space(10)
      Text {
        visible: play.glyph !== ""
        text: play.glyph
        color: play.primary ? root.steamOnAccent : root.steamText
        font.family: root.fontFamily
        font.pixelSize: Style.font.title
        anchors.verticalCenter: parent.verticalCenter
      }
      Text {
        text: play.caption
        color: play.primary ? root.steamOnAccent : root.steamText
        font.family: root.fontFamily
        font.pixelSize: Style.font.subtitle
        font.bold: true
        font.letterSpacing: 0.8
        anchors.verticalCenter: parent.verticalCenter
      }
    }
    MouseArea {
      id: playMouse
      anchors.fill: parent
      hoverEnabled: true
      enabled: play.enabled
      cursorShape: Qt.PointingHandCursor
      onClicked: play.clicked()
    }
  }

  component NavPill: Rectangle {
    id: nav
    property string caption: ""
    property string glyph: ""
    property bool active: false
    property string badge: ""
    signal clicked()
    implicitWidth: navRow.implicitWidth + Style.space(28)
    implicitHeight: Style.space(34)
    radius: height / 2
    color: nav.active ? root.steamBlue : (navMouse.containsMouse ? root.steamHover : "transparent")
    Row {
      id: navRow
      anchors.centerIn: parent
      spacing: Style.space(8)
      Text {
        visible: nav.glyph !== ""
        text: nav.glyph
        color: nav.active ? root.steamOnAccent : root.steamMuted
        font.family: root.fontFamily
        font.pixelSize: Style.font.body
        anchors.verticalCenter: parent.verticalCenter
      }
      Text {
        text: nav.caption
        color: nav.active ? root.steamOnAccent : (navMouse.containsMouse ? root.steamText : root.steamMuted)
        font.family: root.fontFamily
        font.pixelSize: Style.font.body
        font.bold: true
        font.letterSpacing: 1
        font.capitalization: Font.AllUppercase
        anchors.verticalCenter: parent.verticalCenter
      }
      Rectangle {
        visible: nav.badge !== ""
        width: Math.max(height, navBadge.implicitWidth + Style.space(8))
        height: Style.space(16)
        radius: height / 2
        color: nav.active ? root.steamOnAccent : root.steamBlue
        anchors.verticalCenter: parent.verticalCenter
        Text {
          id: navBadge
          anchors.centerIn: parent
          text: nav.badge
          color: nav.active ? root.steamBlue : root.steamOnAccent
          font.family: root.fontFamily
          font.pixelSize: Style.font.caption
          font.bold: true
        }
      }
    }
    MouseArea {
      id: navMouse
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: nav.clicked()
    }
  }

  component TabLabel: Item {
    id: tab
    property string caption: ""
    property bool active: false
    property string badge: ""
    signal clicked()
    implicitWidth: tabRow.implicitWidth
    implicitHeight: Style.space(34)
    Row {
      id: tabRow
      spacing: Style.space(6)
      anchors.verticalCenter: parent.verticalCenter
      Text {
        text: tab.caption
        color: tab.active ? root.steamText : (tabMouse.containsMouse ? root.steamText : root.steamMuted)
        font.family: root.fontFamily
        font.pixelSize: Style.font.body
        font.bold: true
        font.capitalization: Font.AllUppercase
        font.letterSpacing: 0.8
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
      height: tab.active ? 3 : 0
      radius: 2
      color: root.steamBlue
    }
    MouseArea {
      id: tabMouse
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: tab.clicked()
    }
  }

  component Tag: Rectangle {
    id: tag
    property string caption: ""
    property bool active: false
    signal clicked()
    Layout.fillWidth: true
    Layout.preferredHeight: Style.space(32)
    radius: root.steamRadius
    color: tag.active ? root.steamSelected : (tagMouse.containsMouse ? root.steamHover : root.steamCard)
    border.width: 1
    border.color: tag.active ? root.steamBlue : root.steamLine
    Text {
      anchors.centerIn: parent
      width: parent.width - Style.space(8)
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
      cursorShape: Qt.PointingHandCursor
      onClicked: tag.clicked()
    }
  }

  component Chip: Rectangle {
    id: chip
    property string caption: ""
    property string glyph: ""
    property string hint: ""
    signal clicked()
    implicitWidth: chipRow.implicitWidth + Style.space(22)
    implicitHeight: Style.space(34)
    radius: height / 2
    color: chipMouse.containsMouse ? root.steamHover : root.steamCard
    border.width: 1
    border.color: chipMouse.containsMouse ? root.steamBlue : root.steamLine
    Row {
      id: chipRow
      anchors.centerIn: parent
      spacing: Style.space(8)
      Text {
        visible: chip.glyph !== ""
        text: chip.glyph
        color: root.steamBlue
        font.family: root.fontFamily
        font.pixelSize: Style.font.body
        anchors.verticalCenter: parent.verticalCenter
      }
      Text {
        text: chip.caption
        color: root.steamText
        font.family: root.fontFamily
        font.pixelSize: Style.font.bodySmall
        font.bold: true
        anchors.verticalCenter: parent.verticalCenter
      }
      Text {
        visible: chip.hint !== ""
        text: chip.hint
        color: root.steamMuted
        font.family: root.fontFamily
        font.pixelSize: Style.font.caption
        anchors.verticalCenter: parent.verticalCenter
      }
    }
    MouseArea {
      id: chipMouse
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: chip.clicked()
    }
  }

  component SectionTitle: Text {
    color: root.steamMuted
    font.family: root.fontFamily
    font.pixelSize: Style.font.caption
    font.bold: true
    font.letterSpacing: 1.4
    font.capitalization: Font.AllUppercase
  }

  component Bar: Rectangle {
    id: bar
    property real value: 0
    implicitHeight: Style.space(6)
    radius: height / 2
    color: root.steamCard
    Rectangle {
      width: parent.width * Math.max(0, Math.min(1, bar.value))
      height: parent.height
      radius: parent.radius
      color: root.steamBlue
      Behavior on width { NumberAnimation { duration: 300 } }
    }
  }

  component CoverTile: Item {
    id: tile
    property string label: ""
    property string subtitle: ""
    property string art: ""
    property string badge: ""
    property real progress: -1
    property bool selected: false
    signal clicked()
    implicitWidth: Style.space(168)
    implicitHeight: art3.height + Style.space(46)
    z: tileMouse.containsMouse ? 2 : 1
    Rectangle {
      id: art3
      width: parent.width
      height: Math.round(width * 1.5)
      radius: root.steamRadius + Style.space(4)
      color: root.tint(tile.label)
      clip: true
      scale: tileMouse.containsMouse ? 1.04 : 1
      Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
      border.width: tile.selected || tileMouse.containsMouse ? 3 : 0
      border.color: root.steamBlue
      Text {
        anchors.centerIn: parent
        width: parent.width - Style.space(16)
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        visible: tileImage.status !== Image.Ready
        text: tile.label
        color: "white"
        font.family: root.fontFamily
        font.pixelSize: Style.font.title
        font.bold: true
      }
      Image {
        id: tileImage
        anchors.fill: parent
        anchors.margins: parent.border.width
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        source: root.img(tile.art)
        sourceSize.width: 360
      }
      Rectangle {
        visible: tile.badge !== ""
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: Style.space(8)
        width: tileBadge.implicitWidth + Style.space(12)
        height: Style.space(20)
        radius: height / 2
        color: root.steamBlue
        Text {
          id: tileBadge
          anchors.centerIn: parent
          text: tile.badge
          color: root.steamOnAccent
          font.family: root.fontFamily
          font.pixelSize: Style.font.caption
          font.bold: true
        }
      }
      Bar {
        visible: tile.progress >= 0
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: Style.space(10)
        value: tile.progress
      }
    }
    Column {
      anchors.top: art3.bottom
      anchors.topMargin: Style.space(8)
      width: parent.width
      spacing: 2
      Text {
        width: parent.width
        text: tile.label
        elide: Text.ElideRight
        color: tileMouse.containsMouse || tile.selected ? root.steamText : root.steamMuted
        font.family: root.fontFamily
        font.pixelSize: Style.font.body
        font.bold: true
      }
      Text {
        width: parent.width
        visible: tile.subtitle !== ""
        text: tile.subtitle
        elide: Text.ElideRight
        color: root.steamMuted
        font.family: root.fontFamily
        font.pixelSize: Style.font.caption
      }
    }
    MouseArea {
      id: tileMouse
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: tile.clicked()
    }
  }

  component Field: Rectangle {
    id: field
    property alias text: fieldInput.text
    property string placeholder: ""
    property string glyph: ""
    signal accepted()
    signal edited()
    implicitHeight: Style.space(36)
    radius: height / 2
    color: root.steamCard
    border.width: 1
    border.color: fieldInput.activeFocus ? root.steamBlue : root.steamLine
    Text {
      id: fieldGlyph
      visible: field.glyph !== ""
      anchors.left: parent.left
      anchors.leftMargin: Style.space(14)
      anchors.verticalCenter: parent.verticalCenter
      text: field.glyph
      color: root.steamMuted
      font.family: root.fontFamily
      font.pixelSize: Style.font.body
    }
    TextInput {
      id: fieldInput
      anchors.fill: parent
      anchors.leftMargin: field.glyph !== "" ? Style.space(36) : Style.space(14)
      anchors.rightMargin: Style.space(14)
      color: root.steamText
      font.family: root.fontFamily
      font.pixelSize: Style.font.body
      clip: true
      selectByMouse: true
      verticalAlignment: TextInput.AlignVCenter
      onAccepted: field.accepted()
      onTextEdited: field.edited()
    }
    Text {
      anchors.left: fieldInput.left
      anchors.verticalCenter: parent.verticalCenter
      visible: fieldInput.text.length === 0 && !fieldInput.activeFocus
      text: field.placeholder
      color: root.steamMuted
      font.family: root.fontFamily
      font.pixelSize: Style.font.body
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
  readonly property color steamSide: Util.alpha(Color.menu.text, 0.05)
  readonly property color steamLine: Color.menu.border
  readonly property color steamSelected: Color.menu.selectedBackground
  readonly property color steamHover: Util.alpha(Color.accent, 0.18)
  readonly property color steamCard: Util.alpha(Color.menu.text, 0.08)
  readonly property color steamUrgent: Color.urgent
  readonly property color steamOnAccent: Color.menu.background
  readonly property int steamRadius: Style.cornerRadius
  readonly property string fontFamily: Style.font.menuFamily

  property string view: "home"
  property string page: "overview"
  property string filterText: ""
  property string selectedId: ""
  property var gamesRaw: []
  property bool loadAgain: false
  property bool homeIfPlaying: false
  property bool storeAgain: false
  property int loadFailures: 0
  property string loadErr: ""
  property var resolutions: ["1024x768"]
  property var gpus: []
  property var setup: ({})
  property bool protonReady: false
  property string gamesDir: ""
  property string notice: ""
  property bool noticeError: false
  property bool busy: false
  property string pending: ""
  property string actionOut: ""
  property string actionErr: ""
  property string detailSig: ""

  property string storeQuery: ""
  property string storeGenre: ""
  property int storeLimit: 120
  property int storeTotal: 0
  property int storeCatalogSize: 0
  property var storeGenres: []
  property var storeSync: ({})
  property var storeJobs: []
  property string storeSelected: ""
  property var storeDetail: null
  property bool storeLoading: false
  property string storePick: ""
  property bool featuredLoaded: false

  property bool resMenuOpen: false
  property real resMenuX: 0
  property real resMenuY: 0
  property string lightbox: ""

  function open(payloadJson) {
    var payload = {}
    try { payload = JSON.parse(payloadJson || "{}") } catch (e) { payload = {} }
    if (payload.view) root.view = payload.view
    else if (root.heroGame() && root.heroGame().running) root.view = "home"
    root.homeIfPlaying = !payload.view && !payload.id && !payload.slug
    if (payload.id) root.selectGame(payload.id)
    if (payload.slug) {
      root.view = "store"
      root.openStoreGame(payload.slug)
    }
    root.opened = true
    root.notice = ""
    root.noticeError = false
    root.resMenuOpen = false
    root.lightbox = ""
    Qt.callLater(function() { keyCatcher.forceActiveFocus() })
    root.refresh()
    root.refreshStore()
    if (!root.featuredLoaded) root.loadFeatured()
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

  function img(path) {
    if (!path) return ""
    if (path.indexOf("http") === 0 || path.indexOf("file:") === 0) return path
    return "file://" + path
  }

  function current() {
    for (var i = 0; i < root.gamesRaw.length; i++) {
      if (root.gamesRaw[i].id === root.selectedId) return root.gamesRaw[i]
    }
    return null
  }

  function gameById(id) {
    for (var i = 0; i < root.gamesRaw.length; i++) {
      if (root.gamesRaw[i].id === id) return root.gamesRaw[i]
    }
    return null
  }

  function heroGame() {
    var best = null
    for (var i = 0; i < root.gamesRaw.length; i++) {
      var game = root.gamesRaw[i]
      if (game.running) return game
      if (!best || (game.lastPlayed || 0) > (best.lastPlayed || 0)) best = game
    }
    return best
  }

  function backdrop(game) {
    if (!game) return ""
    if (game.screenshots && game.screenshots.length) return game.screenshots[0]
    return game.cover || ""
  }

  function meta(game) {
    if (!game) return ""
    var parts = []
    if (game.genres) parts.push(game.genres)
    if (game.year) parts.push(game.year)
    if (game.developer) parts.push(game.developer)
    if (game.playtime > 0) parts.push(root.hours(game.playtime) + " played")
    return parts.join("   ·   ")
  }

  function hours(seconds) {
    if (seconds < 3600) return Math.max(1, Math.round(seconds / 60)) + " min"
    return (seconds / 3600).toFixed(1) + " h"
  }

  function bytes(count) {
    if (!count) return ""
    var units = ["B", "KB", "MB", "GB"]
    var value = count
    var unit = 0
    while (value >= 1024 && unit < units.length - 1) {
      value /= 1024
      unit++
    }
    return (unit < 2 ? Math.round(value) : value.toFixed(1)) + " " + units[unit]
  }

  function selectGame(id) {
    root.selectedId = id
    root.view = "library"
    root.page = "overview"
    root.fillDetails(true)
  }

  function installedId(slug) {
    for (var i = 0; i < root.gamesRaw.length; i++) {
      if (root.gamesRaw[i].store === slug && root.gamesRaw[i].exists) return root.gamesRaw[i].id
    }
    return ""
  }

  function jobFor(slug) {
    for (var i = 0; i < root.storeJobs.length; i++) {
      if (root.storeJobs[i].slug === slug) return root.storeJobs[i]
    }
    return null
  }

  function activeJobs() {
    var count = 0
    for (var i = 0; i < root.storeJobs.length; i++) {
      var state = root.storeJobs[i].state
      if (state !== "done" && state !== "error" && state !== "cancelled") count++
    }
    return count
  }

  function setupProblems() {
    var rows = []
    if (root.setup.steam === false) rows.push({ text: "Steam is not installed", what: "steam", label: "SET UP STEAM" })
    else if (root.setup.proton === false) rows.push({ text: "Proton is not installed", what: "proton", label: "INSTALL PROTON" })
    return rows
  }

  function refresh() {
    if (loadProc.running) {
      root.loadAgain = true
      return
    }
    loadProc.running = true
  }

  function refreshStore() {
    if (storeProc.running) {
      root.storeAgain = true
      return
    }
    storeProc.command = ["python3", root.py, "api", "store", JSON.stringify({ query: root.storeQuery, genre: root.storeGenre, limit: root.storeLimit })]
    storeProc.running = true
  }

  function loadFeatured() {
    featuredProc.running = false
    featuredProc.running = true
  }

  function openStoreGame(slug) {
    root.storeSelected = slug
    root.storeDetail = null
    root.storePick = ""
    root.storeLoading = true
    storeDetailProc.command = ["python3", root.py, "api", "store_game", JSON.stringify({ slug: slug })]
    storeDetailProc.running = false
    storeDetailProc.running = true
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
      files.append({ fileName: row.name, note: row.note || "", required: !!row.required, ok: !!row.ok })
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
      data = JSON.parse(text)
    } catch (e) {
      // One bad read can happen while the library file is being saved; only a run of them is a real problem.
      root.loadFailures++
      if (root.loadFailures >= 3) {
        root.notice = root.loadErr ? "Could not read the library: " + root.loadErr.split("\n").pop() : "Could not read the library"
        root.noticeError = true
      }
      return
    }
    if (root.loadFailures >= 3 && root.noticeError && root.notice.indexOf("Could not read the library") === 0) {
      root.notice = ""
      root.noticeError = false
    }
    root.loadFailures = 0
    if (!data.ok) {
      root.notice = data.error || "Could not read the library"
      root.noticeError = true
      return
    }
    root.gamesRaw = data.games || []
    if (root.homeIfPlaying) {
      root.homeIfPlaying = false
      var hero = root.heroGame()
      if (hero && hero.running) root.view = "home"
    }
    root.resolutions = data.resolutions || root.resolutions
    root.protonReady = !!data.protonReady
    root.gpus = data.gpus || []
    root.setup = data.setup || {}
    root.gamesDir = data.gamesDir || ""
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
        games.append({ gameId: game.id, gameName: game.name, running: !!game.running, cover: game.cover || "", genres: game.genres || "" })
      }
    } else {
      for (var k = 0; k < root.gamesRaw.length; k++) {
        games.setProperty(k, "running", !!root.gamesRaw[k].running)
        games.setProperty(k, "cover", root.gamesRaw[k].cover || "")
        games.setProperty(k, "genres", root.gamesRaw[k].genres || "")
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

  function fillItems(model, items) {
    var same = model.count === items.length
    if (same) {
      for (var n = 0; n < items.length; n++) {
        if (model.get(n).slug !== items[n].slug) { same = false; break }
      }
    }
    if (!same) model.clear()
    for (var i = 0; i < items.length; i++) {
      var item = items[i]
      var row = {
        slug: item.slug,
        title: item.title,
        cover: item.cover || "",
        year: item.year || "",
        genres: item.genres || "",
        size: item.size || "",
        installed: item.installed || "",
        job: item.job || "",
        progress: item.progress || 0,
        purchase: !!item.purchase
      }
      if (same) model.set(i, row)
      else model.append(row)
    }
  }

  function ingestStore(text) {
    var data = {}
    try { data = JSON.parse(text || "{}") } catch (e) { return }
    if (!data.ok) return
    root.storeTotal = data.total || 0
    root.storeCatalogSize = data.catalogSize || 0
    root.storeGenres = data.genres || []
    root.storeSync = data.sync || {}
    root.storeJobs = data.jobs || []
    root.fillItems(storeItems, data.items || [])
    jobsModel.clear()
    var jobs = (data.jobs || []).slice().sort(function(a, b) { return (b.updated || 0) - (a.updated || 0) })
    for (var i = 0; i < jobs.length; i++) {
      var job = jobs[i]
      jobsModel.append({
        slug: job.slug,
        title: job.title,
        phase: job.state,
        message: job.message || "",
        received: job.received || 0,
        total: job.total || 0,
        speed: job.speed || 0,
        progress: job.progress || 0,
        gameId: job.gameId || "",
        cover: job.cover || ""
      })
    }
    if (root.featuredLoaded === false && root.storeCatalogSize > 0) root.loadFeatured()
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

  function play(id) {
    root.selectedId = id
    root.run("play", { id: id })
  }

  function nextGpu() {
    var game = root.current()
    if (!game || root.gpus.length < 2) return
    var index = 0
    for (var i = 0; i < root.gpus.length; i++) {
      if (root.gpus[i].id === game.gpu) index = i
    }
    root.update({ gpu: root.gpus[(index + 1) % root.gpus.length].id })
  }

  function gpuName(id) {
    for (var i = 0; i < root.gpus.length; i++) {
      if (root.gpus[i].id === id) return root.gpus[i].name
    }
    return id
  }

  function openResMenu(item) {
    var point = item.mapToItem(window, 0, item.height + Style.space(6))
    root.resMenuX = point.x
    root.resMenuY = point.y
    root.resMenuOpen = true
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

  function jobLine(state, received, total, speed, message) {
    if (state === "downloading") {
      var line = root.bytes(received) + " of " + root.bytes(total)
      if (speed > 0) line += "   ·   " + root.bytes(speed) + "/s"
      return line
    }
    return message
  }

  ListModel { id: games }
  ListModel { id: files }
  ListModel { id: found }
  ListModel { id: storeItems }
  ListModel { id: featuredItems }
  ListModel { id: jobsModel }

  Process {
    id: loadProc
    command: ["python3", root.py, "api", "get"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.ingest(text)
    }
    stderr: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.loadErr = String(text || "").trim()
    }
    onExited: {
      if (!root.loadAgain) return
      root.loadAgain = false
      Qt.callLater(root.refresh)
    }
  }

  Process {
    id: storeProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.ingestStore(text)
    }
    onExited: {
      if (!root.storeAgain) return
      root.storeAgain = false
      Qt.callLater(root.refreshStore)
    }
  }

  Process {
    id: featuredProc
    command: ["python3", root.py, "api", "store", JSON.stringify({ featured: true, limit: 18 })]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var data = {}
        try { data = JSON.parse(text || "{}") } catch (e) { return }
        if (!data.ok || !(data.items || []).length) return
        root.fillItems(featuredItems, data.items)
        root.featuredLoaded = true
      }
    }
  }

  Process {
    id: storeDetailProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root.storeLoading = false
        var data = {}
        try { data = JSON.parse(text || "{}") } catch (e) { return }
        if (!data.ok) {
          root.notice = data.error || "Could not load the store page"
          root.noticeError = true
          return
        }
        if (data.game && data.game.slug === root.storeSelected) {
          root.storeDetail = data.game
          if (data.game.files && data.game.files.length) root.storePick = data.game.files[0].name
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
          if (!data.found.length) message = "No new games in ~/Games or Downloads"
        }
      } catch (e) {}
      root.notice = message
      root.noticeError = failed
      if (root.pending !== "scan") root.refresh()
      if (root.pending === "install" || root.pending === "cancel" || root.pending === "remove") root.refreshStore()
    }
  }

  Timer {
    interval: 2000
    repeat: true
    running: root.opened
    onTriggered: {
      if (!root.busy) root.refresh()
      var syncing = root.storeSync.phase === "list" || root.storeSync.phase === "details"
      if (root.activeJobs() > 0 || syncing || root.view === "downloads") root.refreshStore()
    }
  }

  Timer {
    id: searchDelay
    interval: 280
    onTriggered: {
      root.storeLimit = 120
      root.refreshStore()
    }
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
      width: Math.min(panel.width - Style.space(48), Style.space(1720))
      height: Math.min(panel.height - Style.space(40), Style.space(1040))
      color: root.steamBg
      radius: root.steamRadius + Style.space(4)
      clip: true
      border.width: 1
      border.color: root.steamLine

      MouseArea { anchors.fill: parent; onClicked: root.resMenuOpen = false }
      Item {
        id: keyCatcher
        anchors.fill: parent
        focus: true
        Keys.priority: Keys.BeforeItem
        Keys.onEscapePressed: function(event) {
          if (root.lightbox !== "") root.lightbox = ""
          else if (root.resMenuOpen) root.resMenuOpen = false
          else if (root.view === "store" && root.storeSelected !== "") root.storeSelected = ""
          else root.dismiss()
          event.accepted = true
        }
        Keys.onPressed: function(event) {
          if (event.modifiers & Qt.AltModifier) {
            if (event.key === Qt.Key_1) root.view = "home"
            else if (event.key === Qt.Key_2) root.view = "library"
            else if (event.key === Qt.Key_3) root.view = "store"
            else if (event.key === Qt.Key_4) root.view = "downloads"
            else return
            event.accepted = true
          }
        }
      }

      ColumnLayout {
        anchors.fill: parent
        spacing: 0

        Rectangle {
          Layout.fillWidth: true
          Layout.preferredHeight: Style.space(62)
          color: root.steamSide
          RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Style.space(22)
            anchors.rightMargin: Style.space(12)
            spacing: Style.space(10)
            Text {
              text: "\uf11b"
              color: root.steamBlue
              font.family: root.fontFamily
              font.pixelSize: Style.font.display
            }
            Text {
              text: "GAME MANAGER"
              color: root.steamText
              font.family: root.fontFamily
              font.pixelSize: Style.font.title
              font.bold: true
              font.letterSpacing: 2
              Layout.rightMargin: Style.space(18)
            }
            NavPill {
              caption: "Home"
              glyph: "\uf015"
              active: root.view === "home"
              onClicked: root.view = "home"
            }
            NavPill {
              caption: "Library"
              glyph: "\uf009"
              active: root.view === "library"
              badge: root.gamesRaw.length > 0 ? String(root.gamesRaw.length) : ""
              onClicked: root.view = "library"
            }
            NavPill {
              caption: "Store"
              glyph: "\uf07a"
              active: root.view === "store"
              onClicked: root.view = "store"
            }
            NavPill {
              caption: "Downloads"
              glyph: "\uf019"
              active: root.view === "downloads"
              badge: root.activeJobs() > 0 ? String(root.activeJobs()) : ""
              onClicked: {
                root.view = "downloads"
                root.refreshStore()
              }
            }
            Item { Layout.fillWidth: true }
            Text {
              text: root.protonReady ? "\uf00c  Proton ready" : "\uf071  Proton missing"
              color: root.protonReady ? root.steamMuted : root.steamUrgent
              font.family: root.fontFamily
              font.pixelSize: Style.font.bodySmall
            }
            Text {
              id: clock
              text: Qt.formatTime(new Date(), "hh:mm")
              color: root.steamText
              font.family: root.fontFamily
              font.pixelSize: Style.font.title
              font.bold: true
              Layout.leftMargin: Style.space(10)
              Timer {
                interval: 15000
                repeat: true
                running: root.opened
                triggeredOnStart: true
                onTriggered: clock.text = Qt.formatTime(new Date(), "hh:mm")
              }
            }
            Rectangle {
              Layout.preferredWidth: Style.space(34)
              Layout.preferredHeight: Style.space(34)
              radius: height / 2
              color: closeMouse.containsMouse ? root.steamUrgent : "transparent"
              Text {
                anchors.centerIn: parent
                text: "✕"
                color: root.steamText
                font.family: root.fontFamily
                font.pixelSize: Style.font.title
              }
              MouseArea {
                id: closeMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.dismiss()
              }
            }
          }
        }

        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: root.steamLine }

        Item {
          Layout.fillWidth: true
          Layout.fillHeight: true

          // ---------------------------------------------------------- home
          Flickable {
            id: homeView
            anchors.fill: parent
            visible: root.view === "home"
            clip: true
            contentHeight: homeColumn.implicitHeight + Style.space(30)
            Column {
              id: homeColumn
              width: homeView.width
              spacing: Style.space(26)

              Item {
                width: parent.width
                height: Style.space(430)
                property var hero: root.heroGame()
                Rectangle {
                  anchors.fill: parent
                  color: root.tint(parent.hero ? parent.hero.name : "")
                  opacity: 0.35
                }
                Image {
                  anchors.fill: parent
                  fillMode: Image.PreserveAspectCrop
                  asynchronous: true
                  source: root.img(root.backdrop(parent.hero))
                  opacity: 0.6
                }
                Rectangle {
                  anchors.fill: parent
                  gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: root.steamBg }
                    GradientStop { position: 0.45; color: Util.alpha(root.steamBg, 0.7) }
                    GradientStop { position: 1.0; color: "transparent" }
                  }
                }
                Rectangle {
                  anchors.left: parent.left
                  anchors.right: parent.right
                  anchors.bottom: parent.bottom
                  height: parent.height * 0.45
                  gradient: Gradient {
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { position: 1.0; color: root.steamBg }
                  }
                }
                Column {
                  visible: !parent.hero
                  anchors.left: parent.left
                  anchors.verticalCenter: parent.verticalCenter
                  anchors.leftMargin: Style.space(48)
                  spacing: Style.space(14)
                  Text {
                    text: "Welcome"
                    color: root.steamText
                    font.family: root.fontFamily
                    font.pixelSize: Math.round(Style.font.displayLarge * 1.5)
                    font.bold: true
                  }
                  Text {
                    text: "Pick a game in the store. It downloads, installs, and gets everything it needs."
                    color: root.steamMuted
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.title
                  }
                  PlayButton {
                    caption: "BROWSE THE STORE"
                    glyph: "\uf07a"
                    onClicked: root.view = "store"
                  }
                }
                RowLayout {
                  visible: !!parent.hero
                  anchors.fill: parent
                  anchors.leftMargin: Style.space(48)
                  anchors.rightMargin: Style.space(48)
                  anchors.bottomMargin: Style.space(30)
                  spacing: Style.space(36)
                  Column {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignBottom
                    spacing: Style.space(12)
                    property var hero: parent.parent.hero
                    Text {
                      text: parent.hero && parent.hero.running ? "\uf111  NOW PLAYING" : (parent.hero && parent.hero.lastPlayed ? "CONTINUE PLAYING" : "READY TO PLAY")
                      color: root.steamBlue
                      font.family: root.fontFamily
                      font.pixelSize: Style.font.bodySmall
                      font.bold: true
                      font.letterSpacing: 1.6
                    }
                    Text {
                      width: parent.width
                      text: parent.hero ? parent.hero.name : ""
                      color: root.steamText
                      font.family: root.fontFamily
                      font.pixelSize: Math.round(Style.font.displayLarge * 1.6)
                      font.bold: true
                      wrapMode: Text.WordWrap
                      maximumLineCount: 2
                    }
                    Text {
                      width: parent.width
                      text: root.meta(parent.hero)
                      color: root.steamMuted
                      font.family: root.fontFamily
                      font.pixelSize: Style.font.subtitle
                      elide: Text.ElideRight
                    }
                    Text {
                      width: Math.min(parent.width, Style.space(720))
                      visible: text !== ""
                      text: parent.hero && parent.hero.about && parent.hero.about.length ? parent.hero.about[0] : ""
                      color: root.steamMuted
                      font.family: root.fontFamily
                      font.pixelSize: Style.font.body
                      wrapMode: Text.WordWrap
                      maximumLineCount: 3
                      elide: Text.ElideRight
                    }
                    Row {
                      spacing: Style.space(10)
                      topPadding: Style.space(6)
                      PlayButton {
                        property var hero: parent.parent.hero
                        caption: hero && hero.running ? "PLAYING" : "PLAY"
                        enabled: !root.busy && !!hero && !hero.running
                        onClicked: root.play(hero.id)
                      }
                      PlayButton {
                        property var hero: parent.parent.hero
                        caption: "DETAILS"
                        glyph: "\uf05a"
                        primary: false
                        onClicked: root.selectGame(hero.id)
                      }
                      PlayButton {
                        property var hero: parent.parent.hero
                        visible: !!hero && hero.running
                        caption: "QUIT"
                        glyph: "\uf00d"
                        primary: false
                        onClicked: root.run("stop", { id: hero.id })
                      }
                    }
                  }
                  Rectangle {
                    Layout.preferredWidth: Style.space(240)
                    Layout.preferredHeight: Style.space(360)
                    Layout.alignment: Qt.AlignBottom
                    radius: root.steamRadius + Style.space(6)
                    color: root.tint(parent.parent.hero ? parent.parent.hero.name : "")
                    clip: true
                    border.width: 1
                    border.color: Util.alpha(root.steamText, 0.25)
                    Image {
                      anchors.fill: parent
                      fillMode: Image.PreserveAspectCrop
                      asynchronous: true
                      source: root.img(parent.parent.parent.hero ? parent.parent.parent.hero.cover : "")
                    }
                  }
                }
              }

              Repeater {
                model: root.setupProblems()
                Rectangle {
                  required property var modelData
                  x: Style.space(48)
                  width: homeColumn.width - Style.space(96)
                  height: Style.space(60)
                  radius: root.steamRadius + Style.space(4)
                  color: Util.alpha(root.steamUrgent, 0.12)
                  border.width: 1
                  border.color: root.steamUrgent
                  RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Style.space(18)
                    anchors.rightMargin: Style.space(10)
                    Text {
                      Layout.fillWidth: true
                      text: "\uf071   " + modelData.text + ". Games need it to run."
                      color: root.steamText
                      font.family: root.fontFamily
                      font.pixelSize: Style.font.body
                    }
                    PlayButton {
                      caption: modelData.label
                      glyph: ""
                      onClicked: root.run("setup", { what: modelData.what })
                    }
                  }
                }
              }

              Column {
                x: Style.space(48)
                width: homeColumn.width - Style.space(96)
                spacing: Style.space(14)
                visible: jobsModel.count > 0 && root.activeJobs() > 0
                SectionTitle { text: "Downloading" }
                Repeater {
                  model: jobsModel
                  Rectangle {
                    required property string title
                    required property string phase
                    required property real progress
                    required property real received
                    required property real total
                    required property real speed
                    required property string message
                    visible: phase !== "done" && phase !== "error" && phase !== "cancelled"
                    width: parent.width
                    height: visible ? Style.space(58) : 0
                    radius: root.steamRadius + Style.space(4)
                    color: root.steamCard
                    MouseArea { anchors.fill: parent; onClicked: root.view = "downloads" }
                    Column {
                      anchors.fill: parent
                      anchors.margins: Style.space(12)
                      spacing: Style.space(8)
                      RowLayout {
                        width: parent.width
                        Text {
                          Layout.fillWidth: true
                          text: title
                          color: root.steamText
                          font.family: root.fontFamily
                          font.pixelSize: Style.font.body
                          font.bold: true
                        }
                        Text {
                          text: root.jobLine(phase, received, total, speed, message)
                          color: root.steamMuted
                          font.family: root.fontFamily
                          font.pixelSize: Style.font.bodySmall
                        }
                      }
                      Bar { width: parent.width; value: progress }
                    }
                  }
                }
              }

              Column {
                x: Style.space(48)
                width: homeColumn.width - Style.space(96)
                spacing: Style.space(14)
                visible: games.count > 0
                Row {
                  spacing: Style.space(12)
                  SectionTitle { text: "Your games"; anchors.verticalCenter: parent.verticalCenter }
                  Text {
                    text: String(games.count)
                    color: root.steamBlue
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.caption
                    font.bold: true
                    anchors.verticalCenter: parent.verticalCenter
                  }
                }
                ListView {
                  width: parent.width
                  height: Style.space(176) * 1.5 + Style.space(56)
                  orientation: ListView.Horizontal
                  spacing: Style.space(18)
                  clip: false
                  model: games
                  delegate: CoverTile {
                    required property string gameId
                    required property string gameName
                    required property string cover
                    required property bool running
                    required property string genres
                    width: Style.space(176)
                    label: gameName
                    subtitle: running ? "Playing now" : genres
                    art: cover
                    badge: running ? "PLAYING" : ""
                    onClicked: root.selectGame(gameId)
                  }
                  footer: Item {
                    width: Style.space(194)
                    height: Style.space(176) * 1.5
                    Rectangle {
                      x: Style.space(18)
                      width: Style.space(176)
                      height: parent.height
                      radius: root.steamRadius + Style.space(4)
                      color: addTileMouse.containsMouse ? root.steamHover : root.steamCard
                      border.width: 1
                      border.color: addTileMouse.containsMouse ? root.steamBlue : root.steamLine
                      Column {
                        anchors.centerIn: parent
                        spacing: Style.space(10)
                        Text {
                          anchors.horizontalCenter: parent.horizontalCenter
                          text: "\uf067"
                          color: root.steamBlue
                          font.family: root.fontFamily
                          font.pixelSize: Style.font.display
                        }
                        Text {
                          anchors.horizontalCenter: parent.horizontalCenter
                          text: "Get more games"
                          color: root.steamText
                          font.family: root.fontFamily
                          font.pixelSize: Style.font.body
                          font.bold: true
                        }
                      }
                      MouseArea {
                        id: addTileMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.view = "store"
                      }
                    }
                  }
                }
              }

              Column {
                x: Style.space(48)
                width: homeColumn.width - Style.space(96)
                spacing: Style.space(14)
                visible: featuredItems.count > 0
                RowLayout {
                  width: parent.width
                  SectionTitle { text: "Picked for today from the store" }
                  Item { Layout.fillWidth: true }
                  Text {
                    text: "See all " + (root.storeCatalogSize > 0 ? root.storeCatalogSize.toLocaleString(Qt.locale(), "f", 0) + " games" : "games") + "  \uf054"
                    color: seeAllMouse.containsMouse ? root.steamText : root.steamBlue
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.bodySmall
                    font.bold: true
                    MouseArea {
                      id: seeAllMouse
                      anchors.fill: parent
                      hoverEnabled: true
                      cursorShape: Qt.PointingHandCursor
                      onClicked: root.view = "store"
                    }
                  }
                }
                ListView {
                  width: parent.width
                  height: Style.space(150) * 1.5 + Style.space(56)
                  orientation: ListView.Horizontal
                  spacing: Style.space(16)
                  model: featuredItems
                  delegate: CoverTile {
                    required property string slug
                    required property string title
                    required property string cover
                    required property string year
                    required property string size
                    required property string installed
                    width: Style.space(150)
                    label: title
                    art: cover
                    subtitle: [year, size].filter(function(part) { return part !== "" }).join("  ·  ")
                    badge: root.installedId(slug) !== "" ? "OWNED" : ""
                    onClicked: {
                      root.view = "store"
                      root.openStoreGame(slug)
                    }
                  }
                }
              }
            }
          }

          // ---------------------------------------------------------- library
          RowLayout {
            anchors.fill: parent
            spacing: 0
            visible: root.view === "library"

            Rectangle {
              Layout.preferredWidth: Style.space(290)
              Layout.fillHeight: true
              color: root.steamSide
              ColumnLayout {
                anchors.fill: parent
                spacing: Style.space(8)

                Field {
                  id: searchField
                  Layout.fillWidth: true
                  Layout.leftMargin: Style.space(12)
                  Layout.rightMargin: Style.space(12)
                  Layout.topMargin: Style.space(14)
                  glyph: "\uf002"
                  placeholder: "Search your library"
                  onEdited: root.filterText = text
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
                        height: visible ? Style.space(62) : 0
                        color: gameId === root.selectedId ? root.steamSelected : (rowMouse.containsMouse ? root.steamHover : "transparent")
                        Rectangle {
                          width: 3
                          height: parent.height
                          color: gameId === root.selectedId ? root.steamBlue : "transparent"
                        }
                        Rectangle {
                          id: rowArt
                          anchors.left: parent.left
                          anchors.leftMargin: Style.space(14)
                          anchors.verticalCenter: parent.verticalCenter
                          width: Style.space(34)
                          height: Style.space(48)
                          radius: root.steamRadius + 2
                          color: root.tint(gameName)
                          clip: true
                          Image {
                            anchors.fill: parent
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            source: root.img(cover)
                          }
                        }
                        Column {
                          anchors.left: rowArt.right
                          anchors.leftMargin: Style.space(12)
                          anchors.right: parent.right
                          anchors.rightMargin: Style.space(12)
                          anchors.verticalCenter: parent.verticalCenter
                          spacing: 2
                          Text {
                            width: parent.width
                            text: gameName
                            color: gameId === root.selectedId ? root.steamText : root.steamMuted
                            font.family: root.fontFamily
                            font.pixelSize: Style.font.body
                            font.bold: gameId === root.selectedId
                            elide: Text.ElideRight
                          }
                          Text {
                            visible: running
                            text: "\uf111  Playing"
                            color: root.steamBlue
                            font.family: root.fontFamily
                            font.pixelSize: Style.font.caption
                          }
                        }
                        MouseArea {
                          id: rowMouse
                          anchors.fill: parent
                          hoverEnabled: true
                          cursorShape: Qt.PointingHandCursor
                          onClicked: {
                            root.selectedId = gameId
                            root.page = "overview"
                            root.fillDetails(true)
                            keyCatcher.forceActiveFocus()
                          }
                        }
                      }
                    }

                    SectionTitle {
                      width: parent.width
                      leftPadding: Style.space(14)
                      topPadding: Style.space(14)
                      bottomPadding: Style.space(4)
                      visible: found.count > 0
                      text: "Found on disk"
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
                          anchors.leftMargin: Style.space(14)
                          anchors.rightMargin: Style.space(14)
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

                RowLayout {
                  Layout.fillWidth: true
                  Layout.leftMargin: Style.space(14)
                  Layout.rightMargin: Style.space(14)
                  Text {
                    text: root.busy && root.pending === "scan" ? "Scanning…" : "\uf002  Find games on disk"
                    color: addMouse.containsMouse ? root.steamText : root.steamBlue
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.bodySmall
                    font.bold: true
                    MouseArea {
                      id: addMouse
                      anchors.fill: parent
                      hoverEnabled: true
                      enabled: !root.busy
                      cursorShape: Qt.PointingHandCursor
                      onClicked: root.run("scan", {})
                    }
                  }
                  Item { Layout.fillWidth: true }
                  Text {
                    text: "\uf07a  Store"
                    color: storeLinkMouse.containsMouse ? root.steamText : root.steamBlue
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.bodySmall
                    font.bold: true
                    MouseArea {
                      id: storeLinkMouse
                      anchors.fill: parent
                      hoverEnabled: true
                      cursorShape: Qt.PointingHandCursor
                      onClicked: root.view = "store"
                    }
                  }
                }

                Field {
                  id: pathField
                  Layout.fillWidth: true
                  Layout.leftMargin: Style.space(12)
                  Layout.rightMargin: Style.space(12)
                  Layout.bottomMargin: Style.space(12)
                  placeholder: "Paste an .exe path and press Enter"
                  onAccepted: if (text.length > 0) { root.run("add", { exe: text }); text = "" }
                }
              }
            }

            Rectangle { Layout.preferredWidth: 1; Layout.fillHeight: true; color: root.steamLine }

            ColumnLayout {
              Layout.fillWidth: true
              Layout.fillHeight: true
              spacing: 0
              visible: root.selectedId !== "" && root.current() !== null

              Item {
                Layout.fillWidth: true
                Layout.preferredHeight: Style.space(300)
                clip: true
                Rectangle {
                  anchors.fill: parent
                  color: root.tint(root.current() ? root.current().name : "")
                  opacity: 0.35
                }
                Image {
                  anchors.fill: parent
                  asynchronous: true
                  fillMode: Image.PreserveAspectCrop
                  source: root.img(root.backdrop(root.current()))
                  opacity: 0.7
                }
                Rectangle {
                  anchors.fill: parent
                  gradient: Gradient {
                    GradientStop { position: 0.0; color: Util.alpha(root.steamBg, 0.1) }
                    GradientStop { position: 0.6; color: Util.alpha(root.steamBg, 0.55) }
                    GradientStop { position: 1.0; color: root.steamBg }
                  }
                }
                Row {
                  anchors.left: parent.left
                  anchors.right: parent.right
                  anchors.bottom: parent.bottom
                  anchors.margins: Style.space(26)
                  spacing: Style.space(22)
                  Rectangle {
                    width: Style.space(150)
                    height: Style.space(225)
                    radius: root.steamRadius + Style.space(4)
                    color: root.tint(root.current() ? root.current().name : "")
                    clip: true
                    border.width: 1
                    border.color: Util.alpha(root.steamText, 0.25)
                    Image {
                      anchors.fill: parent
                      fillMode: Image.PreserveAspectCrop
                      asynchronous: true
                      source: root.img(root.current() ? root.current().cover : "")
                    }
                  }
                  Column {
                    anchors.bottom: parent.bottom
                    width: parent.width - Style.space(172)
                    spacing: Style.space(8)
                    Text {
                      text: root.current() && root.current().running ? "\uf111  NOW PLAYING" : "READY TO PLAY"
                      color: root.steamBlue
                      font.family: root.fontFamily
                      font.pixelSize: Style.font.bodySmall
                      font.bold: true
                      font.letterSpacing: 1.4
                    }
                    Text {
                      width: parent.width
                      text: root.current() ? root.current().name : ""
                      color: root.steamText
                      font.family: root.fontFamily
                      font.pixelSize: Math.round(Style.font.displayLarge * 1.3)
                      font.bold: true
                      elide: Text.ElideRight
                    }
                    Text {
                      width: parent.width
                      text: root.meta(root.current())
                      color: root.steamMuted
                      font.family: root.fontFamily
                      font.pixelSize: Style.font.body
                      elide: Text.ElideRight
                    }
                  }
                }
              }

              Flow {
                Layout.fillWidth: true
                Layout.leftMargin: Style.space(26)
                Layout.rightMargin: Style.space(26)
                Layout.topMargin: Style.space(10)
                Layout.bottomMargin: Style.space(10)
                spacing: Style.space(10)
                PlayButton {
                  caption: root.current() && root.current().running ? "PLAYING" : "PLAY"
                  enabled: !root.busy && !!root.current() && !root.current().running
                  onClicked: root.play(root.selectedId)
                }
                PlayButton {
                  caption: "QUIT"
                  glyph: "\uf00d"
                  primary: false
                  enabled: !root.busy && !!root.current() && root.current().running
                  onClicked: root.run("stop", { id: root.selectedId })
                }
                Item { width: Style.space(6); height: 1 }
                Chip {
                  glyph: root.current() && root.current().fullscreen ? "\uf065" : "\uf2d0"
                  caption: root.current() && root.current().fullscreen ? "Fullscreen" : "Windowed"
                  onClicked: root.update({ fullscreen: !(root.current() && root.current().fullscreen) })
                }
                Chip {
                  id: resChip
                  glyph: "\uf108"
                  caption: root.current() ? root.current().resolution : ""
                  hint: "\uf078"
                  onClicked: root.resMenuOpen ? root.resMenuOpen = false : root.openResMenu(resChip)
                }
                Chip {
                  visible: root.gpus.length > 0
                  glyph: "\uf2db"
                  caption: root.current() ? root.gpuName(root.current().gpu) : ""
                  hint: root.gpus.length > 1 ? "\uf021" : ""
                  onClicked: root.nextGpu()
                }
                Chip {
                  glyph: "\uf0f1"
                  caption: root.busy && root.pending === "doctor" ? "Checking…" : "Check & fix"
                  onClicked: root.run("doctor", { id: root.selectedId, fix: true })
                }
              }

              RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: Style.space(26)
                Layout.rightMargin: Style.space(26)
                spacing: Style.space(22)
                TabLabel {
                  caption: "Overview"
                  active: root.page === "overview"
                  badge: root.current() && root.current().health && root.current().health.problems && root.current().health.problems.length ? "!" : ""
                  onClicked: root.page = "overview"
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
                  visible: !!root.current() && !root.current().inGames
                  text: "\uf07b  Move to " + (root.gamesDir.replace(/^.*\//, "~/") || "~/Games")
                  color: moveMouse.containsMouse ? root.steamText : root.steamBlue
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.bodySmall
                  MouseArea {
                    id: moveMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: !root.busy
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.run("move", { id: root.selectedId })
                  }
                }
                Text {
                  text: root.current() && root.current().store && root.current().inGames ? "Uninstall" : "Remove"
                  color: removeMouse.containsMouse ? root.steamUrgent : root.steamMuted
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.bodySmall
                  MouseArea {
                    id: removeMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: !root.busy
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                      var game = root.current()
                      root.run("remove", { id: root.selectedId, deleteFiles: !!(game && game.store && game.inGames) })
                    }
                  }
                }
              }
              Rectangle {
                Layout.fillWidth: true
                Layout.leftMargin: Style.space(26)
                Layout.rightMargin: Style.space(26)
                Layout.preferredHeight: 1
                color: root.steamLine
              }

              Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.leftMargin: Style.space(26)
                Layout.rightMargin: Style.space(26)
                Layout.topMargin: Style.space(18)
                Layout.bottomMargin: Style.space(14)

                Flickable {
                  id: overviewFlick
                  anchors.fill: parent
                  visible: root.page === "overview"
                  clip: true
                  contentHeight: overviewColumn.implicitHeight
                  Column {
                    id: overviewColumn
                    width: overviewFlick.width
                    spacing: Style.space(18)
                    property var game: root.current()
                    property var health: game && game.health ? game.health : ({})

                    Rectangle {
                      width: parent.width
                      visible: !!parent.health.problems && parent.health.problems.length > 0
                      height: visible ? problemColumn.implicitHeight + Style.space(24) : 0
                      radius: root.steamRadius + Style.space(4)
                      color: Util.alpha(root.steamUrgent, 0.1)
                      border.width: 1
                      border.color: root.steamUrgent
                      Column {
                        id: problemColumn
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: Style.space(12)
                        spacing: Style.space(6)
                        Text {
                          text: "\uf071  THIS GAME NEEDS ATTENTION"
                          color: root.steamUrgent
                          font.family: root.fontFamily
                          font.pixelSize: Style.font.caption
                          font.bold: true
                          font.letterSpacing: 1
                        }
                        Repeater {
                          model: overviewColumn.health.problems || []
                          Text {
                            required property string modelData
                            width: problemColumn.width
                            text: "•  " + modelData
                            color: root.steamText
                            font.family: root.fontFamily
                            font.pixelSize: Style.font.body
                            wrapMode: Text.WordWrap
                          }
                        }
                        Row {
                          spacing: Style.space(8)
                          topPadding: Style.space(4)
                          Repeater {
                            model: (overviewColumn.health.checks || []).filter(function(check) { return !check.ok && check.fix })
                            Chip {
                              required property var modelData
                              glyph: "\uf0ad"
                              caption: modelData.fix === "steam" ? "Set up Steam" : (modelData.fix === "proton" ? "Install Proton" : "Install 32-bit drivers")
                              onClicked: root.run("setup", { what: modelData.fix })
                            }
                          }
                          Chip {
                            glyph: "\uf0f1"
                            caption: "Check & fix again"
                            onClicked: root.run("doctor", { id: root.selectedId, fix: true })
                          }
                        }
                      }
                    }

                    Text {
                      width: parent.width
                      visible: !!parent.health.fixed && parent.health.fixed.length > 0
                      text: "\uf00c  Fixed for you: " + (parent.health.fixed || []).join(", ")
                      color: root.steamBlue
                      font.family: root.fontFamily
                      font.pixelSize: Style.font.body
                      wrapMode: Text.WordWrap
                    }

                    RowLayout {
                      width: parent.width
                      spacing: Style.space(28)
                      Column {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignTop
                        spacing: Style.space(10)
                        SectionTitle { text: "About this game" }
                        Repeater {
                          model: overviewColumn.game && overviewColumn.game.about && overviewColumn.game.about.length ? overviewColumn.game.about.slice(0, 4) : []
                          Text {
                            required property string modelData
                            width: parent.width
                            text: modelData
                            color: root.steamText
                            font.family: root.fontFamily
                            font.pixelSize: Style.font.body
                            lineHeight: 1.25
                            wrapMode: Text.WordWrap
                          }
                        }
                        Text {
                          width: parent.width
                          visible: !overviewColumn.game || !overviewColumn.game.about || overviewColumn.game.about.length === 0
                          text: overviewColumn.game ? overviewColumn.game.configNote : ""
                          color: root.steamMuted
                          font.family: root.fontFamily
                          font.pixelSize: Style.font.body
                          wrapMode: Text.WordWrap
                        }
                      }
                      Rectangle {
                        Layout.preferredWidth: Style.space(300)
                        Layout.alignment: Qt.AlignTop
                        implicitHeight: infoGrid.implicitHeight + Style.space(28)
                        radius: root.steamRadius + Style.space(4)
                        color: root.steamCard
                        GridLayout {
                          id: infoGrid
                          anchors.left: parent.left
                          anchors.right: parent.right
                          anchors.top: parent.top
                          anchors.margins: Style.space(14)
                          columns: 2
                          columnSpacing: Style.space(14)
                          rowSpacing: Style.space(8)
                          Repeater {
                            model: {
                              var game = overviewColumn.game
                              if (!game) return []
                              var rows = []
                              if (game.developer) rows.push(["Developer", game.developer])
                              if (game.publisher) rows.push(["Publisher", game.publisher])
                              if (game.year) rows.push(["Released", game.year])
                              if (game.genres) rows.push(["Genre", game.genres])
                              rows.push(["Played", game.playtime > 0 ? root.hours(game.playtime) : "Not yet"])
                              rows.push(["Display", (game.fullscreen ? "Fullscreen" : "Windowed") + " · " + game.resolution])
                              rows.push(["Files", root.missingCount() === 0 ? "All present" : root.missingCount() + " missing"])
                              rows.push(["Folder", game.installDir.replace(/^\/home\/[^/]+/, "~")])
                              var flat = []
                              for (var i = 0; i < rows.length; i++) flat.push(rows[i][0], rows[i][1])
                              return flat
                            }
                            Text {
                              required property string modelData
                              required property int index
                              Layout.fillWidth: index % 2 === 1
                              Layout.maximumWidth: index % 2 === 1 ? Style.space(190) : -1
                              text: modelData
                              color: index % 2 === 0 ? root.steamMuted : root.steamText
                              font.family: root.fontFamily
                              font.pixelSize: Style.font.bodySmall
                              font.bold: index % 2 === 0
                              elide: Text.ElideMiddle
                            }
                          }
                        }
                      }
                    }

                    Column {
                      width: parent.width
                      spacing: Style.space(10)
                      visible: !!overviewColumn.game && !!overviewColumn.game.screenshots && overviewColumn.game.screenshots.length > 0
                      SectionTitle { text: "Screenshots" }
                      ListView {
                        width: parent.width
                        height: Style.space(170)
                        orientation: ListView.Horizontal
                        spacing: Style.space(12)
                        clip: true
                        model: overviewColumn.game && overviewColumn.game.screenshots ? overviewColumn.game.screenshots : []
                        delegate: Rectangle {
                          required property string modelData
                          width: Style.space(300)
                          height: Style.space(170)
                          radius: root.steamRadius + Style.space(4)
                          color: root.steamCard
                          clip: true
                          border.width: shotMouse.containsMouse ? 3 : 0
                          border.color: root.steamBlue
                          Image {
                            anchors.fill: parent
                            anchors.margins: parent.border.width
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            source: modelData
                            sourceSize.width: 600
                          }
                          MouseArea {
                            id: shotMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.lightbox = modelData
                          }
                        }
                      }
                    }

                    Text {
                      width: parent.width
                      visible: !!overviewColumn.game && !!overviewColumn.game.about && overviewColumn.game.about.length > 0
                      text: overviewColumn.game ? overviewColumn.game.configNote : ""
                      color: root.steamMuted
                      font.family: root.fontFamily
                      font.pixelSize: Style.font.bodySmall
                      wrapMode: Text.WordWrap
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
                    SectionTitle { text: "Display" }
                    GridLayout {
                      width: parent.width
                      columns: 2
                      columnSpacing: Style.space(6)
                      rowSpacing: Style.space(6)
                      Tag {
                        caption: "Windowed"
                        active: !!root.current() && !root.current().fullscreen
                        onClicked: root.update({ fullscreen: false, dllOverrides: dllField.text })
                      }
                      Tag {
                        caption: "Fullscreen"
                        active: !!root.current() && !!root.current().fullscreen
                        onClicked: root.update({ fullscreen: true, dllOverrides: dllField.text })
                      }
                    }
                    SectionTitle { text: "Resolution" }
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
                          active: !!root.current() && root.current().resolution === modelData
                          onClicked: root.update({ resolution: modelData, dllOverrides: dllField.text })
                        }
                      }
                    }
                    SectionTitle { text: "GPU" }
                    GridLayout {
                      width: parent.width
                      columns: 2
                      columnSpacing: Style.space(6)
                      rowSpacing: Style.space(6)
                      Repeater {
                        model: root.gpus.length
                        Tag {
                          required property int index
                          caption: root.gpus[index].name
                          active: !!root.current() && root.current().gpu === root.gpus[index].id
                          onClicked: root.update({ gpu: root.gpus[index].id, dllOverrides: dllField.text })
                        }
                      }
                    }
                    SectionTitle { text: "Renderer" }
                    GridLayout {
                      width: parent.width
                      columns: 2
                      columnSpacing: Style.space(6)
                      rowSpacing: Style.space(6)
                      Tag {
                        caption: "Vulkan (DXVK)"
                        active: !!root.current() && !root.current().wined3d
                        onClicked: root.update({ wined3d: false })
                      }
                      Tag {
                        caption: "OpenGL (WineD3D)"
                        active: !!root.current() && !!root.current().wined3d
                        onClicked: root.update({ wined3d: true })
                      }
                    }
                    SectionTitle { text: "Proton DLL overrides" }
                    Rectangle {
                      width: parent.width
                      height: Style.space(34)
                      radius: root.steamRadius
                      color: root.steamCard
                      border.width: 1
                      border.color: dllField.activeFocus ? root.steamBlue : root.steamLine
                      TextInput {
                        id: dllField
                        anchors.fill: parent
                        anchors.leftMargin: Style.space(10)
                        anchors.rightMargin: Style.space(10)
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
                      glyph: "\uf0c7"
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
                          height: Style.space(46)
                          radius: root.steamRadius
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
                              text: (ok ? "\uf00c  " : "\uf00d  ") + fileName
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
                    Field {
                      id: fileField
                      Layout.fillWidth: true
                      placeholder: "Add a file the game needs, like d3dx9_27.dll"
                    }
                    PlayButton {
                      caption: "ADD"
                      glyph: "\uf067"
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
                    radius: root.steamRadius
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
                      glyph: "\uf021"
                      primary: false
                      onClicked: root.refresh()
                    }
                    PlayButton {
                      caption: "CLEAR"
                      glyph: "\uf1f8"
                      primary: false
                      enabled: !root.busy
                      onClicked: root.run("log", { id: root.selectedId, clear: true })
                    }
                  }
                }
              }
            }

            Item {
              Layout.fillWidth: true
              Layout.fillHeight: true
              visible: root.selectedId === "" || root.current() === null
              Column {
                anchors.centerIn: parent
                spacing: Style.space(16)
                Text {
                  anchors.horizontalCenter: parent.horizontalCenter
                  text: "Your library is empty"
                  color: root.steamText
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.display
                  font.bold: true
                }
                Text {
                  anchors.horizontalCenter: parent.horizontalCenter
                  text: "Get a game from the store, or find games already on disk."
                  color: root.steamMuted
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.body
                }
                PlayButton {
                  anchors.horizontalCenter: parent.horizontalCenter
                  caption: "OPEN THE STORE"
                  glyph: "\uf07a"
                  onClicked: root.view = "store"
                }
              }
            }
          }

          // ---------------------------------------------------------- store
          RowLayout {
            id: storeRow
            anchors.fill: parent
            spacing: 0
            visible: root.view === "store"

            Rectangle {
              Layout.preferredWidth: Math.min(Style.space(230), storeRow.width * 0.16)
              Layout.fillHeight: true
              color: root.steamSide
              ColumnLayout {
                anchors.fill: parent
                spacing: Style.space(4)
                SectionTitle {
                  Layout.leftMargin: Style.space(18)
                  Layout.topMargin: Style.space(18)
                  Layout.bottomMargin: Style.space(6)
                  text: "Genres"
                }
                Flickable {
                  Layout.fillWidth: true
                  Layout.fillHeight: true
                  clip: true
                  contentHeight: genreColumn.implicitHeight
                  Column {
                    id: genreColumn
                    width: parent.width
                    Repeater {
                      model: [""].concat(root.storeGenres)
                      Rectangle {
                        required property string modelData
                        width: genreColumn.width
                        height: Style.space(36)
                        color: root.storeGenre === modelData ? root.steamSelected : (genreMouse.containsMouse ? root.steamHover : "transparent")
                        Rectangle {
                          width: 3
                          height: parent.height
                          color: root.storeGenre === modelData ? root.steamBlue : "transparent"
                        }
                        Text {
                          anchors.verticalCenter: parent.verticalCenter
                          x: Style.space(18)
                          text: modelData === "" ? "All games" : modelData
                          color: root.storeGenre === modelData ? root.steamText : root.steamMuted
                          font.family: root.fontFamily
                          font.pixelSize: Style.font.body
                          font.bold: root.storeGenre === modelData
                        }
                        MouseArea {
                          id: genreMouse
                          anchors.fill: parent
                          hoverEnabled: true
                          cursorShape: Qt.PointingHandCursor
                          onClicked: {
                            root.storeGenre = modelData
                            root.storeLimit = 120
                            root.refreshStore()
                            storeGrid.positionViewAtBeginning()
                          }
                        }
                      }
                    }
                  }
                }
                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: root.steamLine }
                Column {
                  Layout.fillWidth: true
                  Layout.margins: Style.space(16)
                  spacing: Style.space(6)
                  Text {
                    width: parent.width
                    text: root.storeCatalogSize > 0 ? root.storeCatalogSize.toLocaleString(Qt.locale(), "f", 0) + " Windows games" : "Loading the store…"
                    color: root.steamText
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.bodySmall
                    font.bold: true
                  }
                  Text {
                    width: parent.width
                    wrapMode: Text.WordWrap
                    text: {
                      var sync = root.storeSync || {}
                      if (sync.phase === "list") return "Reading the catalog " + (sync.done || 0) + "/" + (sync.total || "?")
                      if (sync.phase === "details") return "Reading sizes " + (sync.done || 0) + "/" + (sync.total || "?")
                      if (sync.phase === "error") return "The last refresh failed"
                      return "From oldgamesdownload.com"
                    }
                    color: root.steamMuted
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.caption
                  }
                  Bar {
                    width: parent.width
                    visible: root.storeSync.phase === "list" || root.storeSync.phase === "details"
                    value: root.storeSync.total ? root.storeSync.done / root.storeSync.total : 0
                  }
                  Text {
                    text: "\uf021  Refresh"
                    visible: !(root.storeSync.phase === "list" || root.storeSync.phase === "details")
                    color: syncMouse.containsMouse ? root.steamText : root.steamBlue
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.caption
                    font.bold: true
                    MouseArea {
                      id: syncMouse
                      anchors.fill: parent
                      hoverEnabled: true
                      cursorShape: Qt.PointingHandCursor
                      onClicked: root.run("store_sync", {})
                    }
                  }
                }
              }
            }

            Rectangle { Layout.preferredWidth: 1; Layout.fillHeight: true; color: root.steamLine }

            ColumnLayout {
              Layout.fillWidth: true
              Layout.fillHeight: true
              spacing: Style.space(14)
              RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: Style.space(26)
                Layout.rightMargin: Style.space(26)
                Layout.topMargin: Style.space(18)
                spacing: Style.space(16)
                Column {
                  spacing: 2
                  Text {
                    text: root.storeGenre === "" ? "Store" : root.storeGenre
                    color: root.steamText
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.display
                    font.bold: true
                  }
                  Text {
                    text: root.storeTotal.toLocaleString(Qt.locale(), "f", 0) + (root.storeQuery ? " results" : " games")
                    color: root.steamMuted
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.bodySmall
                  }
                }
                Item { Layout.fillWidth: true }
                Field {
                  id: storeSearch
                  Layout.fillWidth: true
                  Layout.maximumWidth: Style.space(380)
                  glyph: "\uf002"
                  placeholder: "Search " + (root.storeCatalogSize > 0 ? root.storeCatalogSize.toLocaleString(Qt.locale(), "f", 0) + " games" : "the store")
                  onEdited: {
                    root.storeQuery = text
                    searchDelay.restart()
                  }
                }
              }
              GridView {
                id: storeGrid
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.leftMargin: Style.space(26)
                Layout.rightMargin: Style.space(10)
                clip: true
                property int columns: Math.max(3, Math.floor(width / Style.space(150)))
                cellWidth: Math.floor(width / columns)
                cellHeight: Math.round((cellWidth - Style.space(18)) * 1.5) + Style.space(62)
                model: storeItems
                onAtYEndChanged: {
                  if (atYEnd && storeItems.count < root.storeTotal && storeItems.count >= root.storeLimit) {
                    root.storeLimit += 120
                    root.refreshStore()
                  }
                }
                delegate: Item {
                  required property string slug
                  required property string title
                  required property string cover
                  required property string year
                  required property string size
                  required property string installed
                  required property string job
                  required property real progress
                  required property bool purchase
                  width: storeGrid.cellWidth
                  height: storeGrid.cellHeight
                  CoverTile {
                    width: parent.width - Style.space(18)
                    y: Style.space(6)
                    label: parent.title
                    art: parent.cover
                    selected: root.storeSelected === parent.slug
                    subtitle: [parent.year, parent.purchase ? "Still sold" : parent.size].filter(function(part) { return part !== "" }).join("  ·  ")
                    badge: parent.installed !== "" ? "INSTALLED" : (parent.job === "downloading" || parent.job === "installing" ? Math.round(parent.progress * 100) + "%" : "")
                    progress: parent.job === "downloading" || parent.job === "installing" ? parent.progress : -1
                    onClicked: root.openStoreGame(parent.slug)
                  }
                }
                Text {
                  anchors.centerIn: parent
                  visible: storeItems.count === 0
                  text: root.storeCatalogSize === 0 ? "Loading the store for the first time…" : "No games match"
                  color: root.steamMuted
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.title
                }
              }
            }

            Rectangle {
              visible: root.storeSelected !== ""
              Layout.preferredWidth: Math.min(Style.space(470), storeRow.width * 0.34)
              Layout.fillHeight: true
              color: root.steamSide
              Rectangle { width: 1; height: parent.height; color: root.steamLine }
              Flickable {
                id: storeDetailFlick
                anchors.fill: parent
                clip: true
                contentHeight: storeDetailColumn.implicitHeight + Style.space(30)
                Column {
                  id: storeDetailColumn
                  width: storeDetailFlick.width
                  spacing: Style.space(14)
                  property var game: root.storeDetail
                  property var job: root.jobFor(root.storeSelected)
                  property string owned: root.installedId(root.storeSelected)

                  Item {
                    width: parent.width
                    height: Style.space(250)
                    clip: true
                    Image {
                      anchors.fill: parent
                      fillMode: Image.PreserveAspectCrop
                      asynchronous: true
                      source: storeDetailColumn.game && storeDetailColumn.game.screenshots && storeDetailColumn.game.screenshots.length ? storeDetailColumn.game.screenshots[0] : ""
                      opacity: 0.65
                    }
                    Rectangle {
                      anchors.fill: parent
                      gradient: Gradient {
                        GradientStop { position: 0.0; color: "transparent" }
                        GradientStop { position: 1.0; color: root.steamSide }
                      }
                    }
                    Rectangle {
                      anchors.right: parent.right
                      anchors.top: parent.top
                      anchors.margins: Style.space(10)
                      width: Style.space(32)
                      height: Style.space(32)
                      radius: height / 2
                      color: detailClose.containsMouse ? root.steamUrgent : Util.alpha(root.steamBg, 0.7)
                      Text {
                        anchors.centerIn: parent
                        text: "✕"
                        color: root.steamText
                        font.family: root.fontFamily
                        font.pixelSize: Style.font.body
                      }
                      MouseArea {
                        id: detailClose
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.storeSelected = ""
                      }
                    }
                    Row {
                      anchors.left: parent.left
                      anchors.bottom: parent.bottom
                      anchors.leftMargin: Style.space(20)
                      spacing: Style.space(16)
                      Rectangle {
                        width: Style.space(110)
                        height: Style.space(165)
                        radius: root.steamRadius + Style.space(4)
                        color: root.tint(storeDetailColumn.game ? storeDetailColumn.game.title : "")
                        clip: true
                        border.width: 1
                        border.color: Util.alpha(root.steamText, 0.25)
                        Image {
                          anchors.fill: parent
                          fillMode: Image.PreserveAspectCrop
                          asynchronous: true
                          source: storeDetailColumn.game ? storeDetailColumn.game.cover : ""
                        }
                      }
                    }
                  }

                  Text {
                    x: Style.space(20)
                    width: parent.width - Style.space(40)
                    text: storeDetailColumn.game ? storeDetailColumn.game.title : (root.storeLoading ? "Loading…" : "")
                    color: root.steamText
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.display
                    font.bold: true
                    wrapMode: Text.WordWrap
                  }
                  Text {
                    x: Style.space(20)
                    width: parent.width - Style.space(40)
                    visible: !!storeDetailColumn.game
                    text: {
                      var game = storeDetailColumn.game
                      if (!game) return ""
                      return [game.genres, game.year, game.developer, game.publisher].filter(function(part) { return !!part }).join("   ·   ")
                    }
                    color: root.steamMuted
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.bodySmall
                    wrapMode: Text.WordWrap
                  }

                  Column {
                    x: Style.space(20)
                    width: parent.width - Style.space(40)
                    spacing: Style.space(10)
                    visible: !!storeDetailColumn.game

                    PlayButton {
                      width: parent.width
                      property var game: storeDetailColumn.game
                      property var job: storeDetailColumn.job
                      property bool working: !!job && job.state !== "done" && job.state !== "error" && job.state !== "cancelled"
                      visible: storeDetailColumn.owned === "" && !working
                      enabled: !root.busy && !!game && game.files && game.files.length > 0
                      glyph: "\uf019"
                      caption: {
                        if (!game) return "INSTALL"
                        if (!game.files || !game.files.length) return game.purchase ? "STILL SOLD · NO DOWNLOAD" : "NO WINDOWS DOWNLOAD"
                        if (job && (job.state === "cancelled" || job.state === "error")) return "RESUME INSTALL"
                        var size = ""
                        for (var i = 0; i < game.files.length; i++) if (game.files[i].name === root.storePick) size = game.files[i].size
                        return "INSTALL" + (size ? "   ·   " + size : "")
                      }
                      onClicked: root.run("install", { slug: root.storeSelected, file: root.storePick })
                    }
                    PlayButton {
                      width: parent.width
                      visible: storeDetailColumn.owned !== ""
                      caption: "PLAY"
                      onClicked: root.play(storeDetailColumn.owned)
                    }
                    Rectangle {
                      width: parent.width
                      property var job: storeDetailColumn.job
                      visible: !!job && job.state !== "done" && job.state !== "error" && job.state !== "cancelled"
                      height: visible ? Style.space(84) : 0
                      radius: root.steamRadius + Style.space(4)
                      color: root.steamCard
                      Column {
                        anchors.fill: parent
                        anchors.margins: Style.space(12)
                        spacing: Style.space(8)
                        RowLayout {
                          width: parent.width
                          Text {
                            Layout.fillWidth: true
                            property var job: storeDetailColumn.job
                            text: job ? (job.state === "downloading" ? "Downloading  " + Math.round(job.progress * 100) + "%" : job.message) : ""
                            color: root.steamText
                            font.family: root.fontFamily
                            font.pixelSize: Style.font.body
                            font.bold: true
                            elide: Text.ElideRight
                          }
                          Text {
                            text: "Pause"
                            color: pauseMouse.containsMouse ? root.steamUrgent : root.steamMuted
                            font.family: root.fontFamily
                            font.pixelSize: Style.font.bodySmall
                            MouseArea {
                              id: pauseMouse
                              anchors.fill: parent
                              hoverEnabled: true
                              cursorShape: Qt.PointingHandCursor
                              onClicked: root.run("cancel", { slug: root.storeSelected })
                            }
                          }
                        }
                        Bar {
                          width: parent.width
                          value: storeDetailColumn.job ? storeDetailColumn.job.progress : 0
                        }
                        Text {
                          property var job: storeDetailColumn.job
                          text: job ? root.jobLine(job.state, job.received, job.total, job.speed, job.message) : ""
                          color: root.steamMuted
                          font.family: root.fontFamily
                          font.pixelSize: Style.font.caption
                        }
                      }
                    }
                    Text {
                      width: parent.width
                      property var job: storeDetailColumn.job
                      visible: !!job && (job.state === "error" || job.state === "done" || job.state === "cancelled")
                      text: job ? job.message : ""
                      color: job && job.state === "error" ? root.steamUrgent : root.steamBlue
                      font.family: root.fontFamily
                      font.pixelSize: Style.font.bodySmall
                      wrapMode: Text.WordWrap
                    }
                    Text {
                      width: parent.width
                      visible: storeDetailColumn.owned === ""
                      text: "Downloads to ~/Games, unpacks, adds DirectX files the game needs, and puts it in your library."
                      color: root.steamMuted
                      font.family: root.fontFamily
                      font.pixelSize: Style.font.caption
                      wrapMode: Text.WordWrap
                    }
                  }

                  Column {
                    x: Style.space(20)
                    width: parent.width - Style.space(40)
                    spacing: Style.space(6)
                    visible: !!storeDetailColumn.game && storeDetailColumn.game.files && storeDetailColumn.game.files.length > 1 && storeDetailColumn.owned === ""
                    SectionTitle { text: "Version" }
                    Repeater {
                      model: storeDetailColumn.game && storeDetailColumn.game.files ? storeDetailColumn.game.files : []
                      Rectangle {
                        required property var modelData
                        width: parent.width
                        height: Style.space(38)
                        radius: root.steamRadius + 2
                        color: root.storePick === modelData.name ? root.steamSelected : (pickMouse.containsMouse ? root.steamHover : root.steamCard)
                        border.width: 1
                        border.color: root.storePick === modelData.name ? root.steamBlue : root.steamLine
                        RowLayout {
                          anchors.fill: parent
                          anchors.leftMargin: Style.space(12)
                          anchors.rightMargin: Style.space(12)
                          Text {
                            Layout.fillWidth: true
                            text: modelData.name
                            elide: Text.ElideMiddle
                            color: root.steamText
                            font.family: root.fontFamily
                            font.pixelSize: Style.font.bodySmall
                          }
                          Text {
                            text: modelData.size
                            color: root.steamMuted
                            font.family: root.fontFamily
                            font.pixelSize: Style.font.bodySmall
                          }
                        }
                        MouseArea {
                          id: pickMouse
                          anchors.fill: parent
                          hoverEnabled: true
                          cursorShape: Qt.PointingHandCursor
                          onClicked: root.storePick = modelData.name
                        }
                      }
                    }
                  }

                  Column {
                    x: Style.space(20)
                    width: parent.width - Style.space(40)
                    spacing: Style.space(8)
                    visible: !!storeDetailColumn.game && storeDetailColumn.game.about && storeDetailColumn.game.about.length > 0
                    SectionTitle { text: "About" }
                    Repeater {
                      model: storeDetailColumn.game && storeDetailColumn.game.about ? storeDetailColumn.game.about.slice(0, 3) : []
                      Text {
                        required property string modelData
                        width: parent.width
                        text: modelData
                        color: root.steamText
                        font.family: root.fontFamily
                        font.pixelSize: Style.font.body
                        lineHeight: 1.2
                        wrapMode: Text.WordWrap
                      }
                    }
                  }

                  Column {
                    x: Style.space(20)
                    width: parent.width - Style.space(40)
                    spacing: Style.space(8)
                    visible: !!storeDetailColumn.game && storeDetailColumn.game.screenshots && storeDetailColumn.game.screenshots.length > 0
                    SectionTitle { text: "Screenshots" }
                    Grid {
                      width: parent.width
                      columns: 2
                      spacing: Style.space(8)
                      Repeater {
                        model: storeDetailColumn.game && storeDetailColumn.game.screenshots ? storeDetailColumn.game.screenshots.slice(0, 8) : []
                        Rectangle {
                          required property string modelData
                          width: (parent.width - Style.space(8)) / 2
                          height: Math.round(width * 0.5625)
                          radius: root.steamRadius + 2
                          color: root.steamCard
                          clip: true
                          border.width: storeShotMouse.containsMouse ? 2 : 0
                          border.color: root.steamBlue
                          Image {
                            anchors.fill: parent
                            anchors.margins: parent.border.width
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            source: modelData
                            sourceSize.width: 420
                          }
                          MouseArea {
                            id: storeShotMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.lightbox = modelData
                          }
                        }
                      }
                    }
                  }

                  Column {
                    x: Style.space(20)
                    width: parent.width - Style.space(40)
                    spacing: Style.space(6)
                    visible: !!storeDetailColumn.game && storeDetailColumn.game.extras && storeDetailColumn.game.extras.length > 0
                    SectionTitle { text: "Extras on the site" }
                    Repeater {
                      model: storeDetailColumn.game && storeDetailColumn.game.extras ? storeDetailColumn.game.extras : []
                      Text {
                        required property var modelData
                        width: parent.width
                        text: modelData.kind + "  ·  " + modelData.name + (modelData.size ? "  ·  " + modelData.size : "")
                        color: root.steamMuted
                        font.family: root.fontFamily
                        font.pixelSize: Style.font.caption
                        elide: Text.ElideMiddle
                      }
                    }
                  }
                }
              }
            }
          }

          // ---------------------------------------------------------- downloads
          Flickable {
            anchors.fill: parent
            visible: root.view === "downloads"
            clip: true
            contentHeight: downloadsColumn.implicitHeight + Style.space(40)
            Column {
              id: downloadsColumn
              x: Style.space(48)
              y: Style.space(28)
              width: parent.width - Style.space(96)
              spacing: Style.space(14)
              Text {
                text: "Downloads"
                color: root.steamText
                font.family: root.fontFamily
                font.pixelSize: Style.font.display
                font.bold: true
              }
              Text {
                visible: jobsModel.count === 0
                text: "Nothing downloading. Pick a game in the store and press Install."
                color: root.steamMuted
                font.family: root.fontFamily
                font.pixelSize: Style.font.body
              }
              Repeater {
                model: jobsModel
                Rectangle {
                  required property string slug
                  required property string title
                  required property string phase
                  required property string message
                  required property real received
                  required property real total
                  required property real speed
                  required property real progress
                  required property string gameId
                  required property string cover
                  width: downloadsColumn.width
                  height: Style.space(118)
                  radius: root.steamRadius + Style.space(4)
                  color: root.steamCard
                  border.width: 1
                  border.color: phase === "error" ? root.steamUrgent : root.steamLine
                  RowLayout {
                    anchors.fill: parent
                    anchors.margins: Style.space(14)
                    spacing: Style.space(18)
                    Rectangle {
                      Layout.preferredWidth: Style.space(60)
                      Layout.preferredHeight: Style.space(90)
                      radius: root.steamRadius + 2
                      color: root.tint(title)
                      clip: true
                      Image {
                        anchors.fill: parent
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        source: root.img(cover)
                      }
                    }
                    Column {
                      Layout.fillWidth: true
                      spacing: Style.space(8)
                      Text {
                        width: parent.width
                        text: title
                        color: root.steamText
                        font.family: root.fontFamily
                        font.pixelSize: Style.font.title
                        font.bold: true
                        elide: Text.ElideRight
                      }
                      Text {
                        width: parent.width
                        text: {
                          if (phase === "downloading") return "Downloading   " + Math.round(progress * 100) + "%"
                          if (phase === "installing") return "Installing   " + Math.round(progress * 100) + "%"
                          return message
                        }
                        color: phase === "error" ? root.steamUrgent : (phase === "done" ? root.steamBlue : root.steamMuted)
                        font.family: root.fontFamily
                        font.pixelSize: Style.font.body
                        elide: Text.ElideRight
                      }
                      Bar {
                        width: parent.width
                        visible: phase === "downloading" || phase === "installing"
                        value: progress
                      }
                      Text {
                        visible: phase === "downloading"
                        text: root.jobLine(phase, received, total, speed, message)
                        color: root.steamMuted
                        font.family: root.fontFamily
                        font.pixelSize: Style.font.caption
                      }
                    }
                    PlayButton {
                      visible: phase === "done" && gameId !== ""
                      caption: "PLAY"
                      onClicked: root.play(gameId)
                    }
                    PlayButton {
                      visible: phase === "error" || phase === "cancelled"
                      caption: "RESUME"
                      glyph: "\uf01e"
                      primary: false
                      enabled: !root.busy
                      onClicked: root.run("install", { slug: slug })
                    }
                    PlayButton {
                      visible: phase === "downloading" || phase === "queued" || phase === "resolving"
                      caption: "PAUSE"
                      glyph: "\uf04c"
                      primary: false
                      enabled: !root.busy
                      onClicked: root.run("cancel", { slug: slug })
                    }
                    Text {
                      visible: phase === "done" || phase === "error" || phase === "cancelled"
                      text: "Clear"
                      color: clearMouse.containsMouse ? root.steamText : root.steamMuted
                      font.family: root.fontFamily
                      font.pixelSize: Style.font.bodySmall
                      MouseArea {
                        id: clearMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.run("cancel", { slug: slug, forget: true })
                      }
                    }
                  }
                }
              }
            }
          }
        }

        Rectangle {
          Layout.fillWidth: true
          Layout.preferredHeight: root.notice === "" ? 0 : Style.space(34)
          visible: root.notice !== ""
          color: root.noticeError ? Util.alpha(root.steamUrgent, 0.15) : root.steamSide
          Text {
            anchors.fill: parent
            anchors.leftMargin: Style.space(22)
            anchors.rightMargin: Style.space(22)
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
            text: (root.noticeError ? "\uf071  " : "\uf00c  ") + root.notice
            color: root.noticeError ? root.steamUrgent : root.steamBlue
            font.family: root.fontFamily
            font.pixelSize: Style.font.bodySmall
          }
        }
      }

      Rectangle {
        visible: root.resMenuOpen
        x: Math.min(root.resMenuX, window.width - width - Style.space(10))
        y: root.resMenuY
        z: 50
        width: Style.space(180)
        height: resColumn.implicitHeight + Style.space(12)
        radius: root.steamRadius + Style.space(4)
        color: root.steamBg
        border.width: 1
        border.color: root.steamBlue
        Column {
          id: resColumn
          anchors.fill: parent
          anchors.margins: Style.space(6)
          Repeater {
            model: root.resolutions
            Rectangle {
              required property string modelData
              width: resColumn.width
              height: Style.space(32)
              radius: root.steamRadius + 2
              property bool chosen: !!root.current() && root.current().resolution === modelData
              color: chosen ? root.steamSelected : (resMouse.containsMouse ? root.steamHover : "transparent")
              Text {
                anchors.verticalCenter: parent.verticalCenter
                x: Style.space(12)
                text: (parent.chosen ? "\uf00c  " : "     ") + modelData
                color: parent.chosen ? root.steamBlue : root.steamText
                font.family: root.fontFamily
                font.pixelSize: Style.font.body
              }
              MouseArea {
                id: resMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                  root.resMenuOpen = false
                  root.update({ resolution: modelData })
                }
              }
            }
          }
        }
      }

      Rectangle {
        anchors.fill: parent
        z: 60
        visible: root.lightbox !== ""
        color: Util.alpha("black", 0.88)
        Image {
          anchors.fill: parent
          anchors.margins: Style.space(40)
          fillMode: Image.PreserveAspectFit
          asynchronous: true
          source: root.lightbox
        }
        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: root.lightbox = ""
        }
      }
    }
  }
}
