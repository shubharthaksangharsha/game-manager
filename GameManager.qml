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
    property bool focused: false
    signal clicked()
    implicitWidth: Math.max(primary ? Style.space(176) : Style.space(104), playRow.implicitWidth + Style.space(32))
    implicitHeight: Style.space(44)
    radius: Math.min(height / 2, root.steamRadius + Style.space(6))
    opacity: enabled ? 1 : 0.45
    color: {
      if (play.primary) return (playMouse.containsMouse || play.focused) ? Qt.lighter(root.steamBlue, 1.14) : root.steamBlue
      return (playMouse.containsMouse || play.focused) ? root.steamHover : root.steamCard
    }
    border.width: play.focused ? 2 : (play.primary ? 0 : 1)
    border.color: play.focused ? (play.primary ? root.steamText : root.steamBlue) : root.steamLine
    scale: playMouse.pressed ? 0.97 : (play.focused ? 1.03 : 1)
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
      onEntered: root.playNavSound()
      onClicked: {
        root.playLocalSound("select", false)
        play.clicked()
      }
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
      onEntered: root.playNavSound()
      onClicked: {
        root.playLocalSound("tab", false)
        nav.clicked()
      }
    }
  }

  component TabLabel: Item {
    id: tab
    property string caption: ""
    property bool active: false
    property bool focused: false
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
        color: (tab.active || tab.focused) ? root.steamText : (tabMouse.containsMouse ? root.steamText : root.steamMuted)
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
      height: (tab.active || tab.focused) ? 3 : 0
      radius: 2
      color: tab.focused ? root.steamText : root.steamBlue
    }
    MouseArea {
      id: tabMouse
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onEntered: root.playNavSound()
      onClicked: {
        root.playLocalSound("tab", false)
        tab.clicked()
      }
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
      onEntered: root.playNavSound()
      onClicked: {
        root.playLocalSound("select", false)
        tag.clicked()
      }
    }
  }

  component Chip: Rectangle {
    id: chip
    property string caption: ""
    property string glyph: ""
    property string hint: ""
    property bool focused: false
    signal clicked()
    implicitWidth: chipRow.implicitWidth + Style.space(22)
    implicitHeight: Style.space(34)
    radius: height / 2
    color: (chipMouse.containsMouse || chip.focused) ? root.steamHover : root.steamCard
    border.width: chip.focused ? 2 : 1
    border.color: (chipMouse.containsMouse || chip.focused) ? root.steamBlue : root.steamLine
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
      onEntered: root.playNavSound()
      onClicked: {
        root.playLocalSound("select", false)
        chip.clicked()
      }
    }
  }

  component SelectPill: Rectangle {
    id: pill
    property string caption: ""
    property bool active: false
    signal clicked()
    implicitWidth: pillText.implicitWidth + Style.space(26)
    implicitHeight: Style.space(32)
    radius: height / 2
    color: pill.active ? root.steamBlue : (pillMouse.containsMouse ? root.steamHover : root.steamCard)
    border.width: 1
    border.color: pill.active ? root.steamBlue : root.steamLine
    Behavior on color { ColorAnimation { duration: 120 } }
    Text {
      id: pillText
      anchors.centerIn: parent
      text: pill.caption
      color: pill.active ? root.steamOnAccent : root.steamText
      font.family: root.fontFamily
      font.pixelSize: Style.font.bodySmall
      font.bold: pill.active
    }
    MouseArea {
      id: pillMouse
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onEntered: root.playNavSound()
      onClicked: {
        root.playLocalSound("select", false)
        pill.clicked()
      }
    }
  }

  component Switch: Rectangle {
    id: sw
    property bool checked: false
    signal toggled()
    implicitWidth: Style.space(50)
    implicitHeight: Style.space(28)
    radius: height / 2
    color: sw.checked ? root.steamBlue : root.steamCard
    border.width: 1
    border.color: sw.checked ? root.steamBlue : root.steamLine
    Behavior on color { ColorAnimation { duration: 140 } }
    Rectangle {
      width: parent.height - Style.space(8)
      height: width
      radius: width / 2
      y: Style.space(4)
      x: sw.checked ? parent.width - width - Style.space(4) : Style.space(4)
      color: sw.checked ? root.steamOnAccent : root.steamMuted
      Behavior on x { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
    }
    MouseArea {
      anchors.fill: parent
      cursorShape: Qt.PointingHandCursor
      onClicked: {
        root.playLocalSound(sw.checked ? "toggle_off" : "toggle_on", false)
        sw.toggled()
      }
    }
  }

  component SettingRow: Item {
    id: settingRow
    property string title: ""
    property string description: ""
    default property alias control: controlSlot.data
    width: parent ? parent.width : 0
    implicitHeight: Math.max(settingText.implicitHeight, controlSlot.childrenRect.height) + Style.space(24)
    Column {
      id: settingText
      anchors.left: parent.left
      anchors.right: controlSlot.left
      anchors.rightMargin: Style.space(20)
      anchors.verticalCenter: parent.verticalCenter
      spacing: Style.space(4)
      Text {
        width: parent.width
        text: settingRow.title
        color: root.steamText
        font.family: root.fontFamily
        font.pixelSize: Style.font.body
        font.bold: true
        wrapMode: Text.WordWrap
      }
      Text {
        width: parent.width
        visible: text !== ""
        text: settingRow.description
        color: root.steamMuted
        font.family: root.fontFamily
        font.pixelSize: Style.font.bodySmall
        wrapMode: Text.WordWrap
      }
    }
    Item {
      id: controlSlot
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      width: childrenRect.width
      height: childrenRect.height
    }
  }

  component SettingCard: Rectangle {
    id: card
    property string title: ""
    property string glyph: ""
    default property alias content: cardColumn.data
    width: parent ? parent.width : 0
    implicitHeight: cardColumn.implicitHeight + Style.space(36)
    radius: root.steamRadius + Style.space(4)
    color: root.steamSide
    border.width: 1
    border.color: root.steamLine
    Column {
      id: cardColumn
      x: Style.space(22)
      y: Style.space(18)
      width: parent.width - Style.space(44)
      spacing: Style.space(2)
      Row {
        spacing: Style.space(10)
        bottomPadding: Style.space(6)
        Text {
          text: card.glyph
          color: root.steamBlue
          font.family: root.fontFamily
          font.pixelSize: Style.font.title
          anchors.verticalCenter: parent.verticalCenter
        }
        Text {
          text: card.title
          color: root.steamText
          font.family: root.fontFamily
          font.pixelSize: Style.font.title
          font.bold: true
          anchors.verticalCenter: parent.verticalCenter
        }
      }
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
    property string tag: ""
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
      Rectangle {
        visible: tile.tag !== ""
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.margins: Style.space(8)
        width: tileTag.implicitWidth + Style.space(10)
        height: Style.space(18)
        radius: Style.space(4)
        color: Util.alpha("#000000", 0.62)
        Text {
          id: tileTag
          anchors.centerIn: parent
          text: tile.tag
          color: "white"
          font.family: root.fontFamily
          font.pixelSize: Math.round(Style.font.caption * 0.85)
          font.bold: true
          font.letterSpacing: 0.6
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
      onEntered: root.playNavSound()
      onClicked: tile.clicked()
    }
  }

  component Field: Rectangle {
    id: field
    property alias text: fieldInput.text
    property alias input: fieldInput
    property string placeholder: ""
    property string glyph: ""
    signal accepted()
    signal edited()
    signal escaped()
    signal downPressed()
    signal upPressed()
    signal tabPressed(bool backwards)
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
      Keys.onPressed: function(event) {
        if (event.key === Qt.Key_Escape) {
          field.escaped()
          event.accepted = true
        } else if (event.key === Qt.Key_Down) {
          field.downPressed()
          event.accepted = true
        } else if (event.key === Qt.Key_Up) {
          field.upPressed()
          event.accepted = true
        } else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
          field.tabPressed((event.key === Qt.Key_Backtab) || !!(event.modifiers & Qt.ShiftModifier))
          event.accepted = true
        }
      }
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

  component ApsaraRobot: Item {
    id: robo
    property real scaleFactor: 1.0
    property string state: "idle" // idle | connecting | listening | thinking | speaking
    property bool waving: false
    property string bubbleText: ""
    property bool animateFloat: true
    implicitWidth: 66 * scaleFactor
    implicitHeight: 76 * scaleFactor

    property color accentColor: state === "speaking" ? "#F59E0B" : (state === "listening" ? "#10B981" : (state === "thinking" ? "#38BDF8" : root.steamBlue))
    property color inkColor: "#0F172A"
    property color cardLight: "#FFFFFF"
    property color shadeLight: "#E2E8F0"
    property bool blink: false
    property real morphScaleX: 1.0
    property real morphScaleY: 1.0
    property real floatY: 0

    onStateChanged: morphAnim.restart()

    SequentialAnimation {
      id: morphAnim
      ParallelAnimation {
        NumberAnimation { target: robo; property: "morphScaleX"; to: 0.90; duration: 95; easing.type: Easing.OutQuad }
        NumberAnimation { target: robo; property: "morphScaleY"; to: 1.12; duration: 95; easing.type: Easing.OutQuad }
      }
      ParallelAnimation {
        NumberAnimation { target: robo; property: "morphScaleX"; to: 1.0; duration: 150; easing.type: Easing.OutBack }
        NumberAnimation { target: robo; property: "morphScaleY"; to: 1.0; duration: 150; easing.type: Easing.OutBack }
      }
    }

    SequentialAnimation on floatY {
      loops: Animation.Infinite
      running: robo.animateFloat
      NumberAnimation { to: -4; duration: 1700; easing.type: Easing.InOutSine }
      NumberAnimation { to: 0; duration: 1700; easing.type: Easing.InOutSine }
    }

    Timer {
      interval: 4800
      repeat: true
      running: true
      onTriggered: {
        robo.blink = true
        blinkReset.restart()
      }
    }
    Timer {
      id: blinkReset
      interval: 120
      onTriggered: robo.blink = false
    }

    // Retro speech bubble (like ~/mysecondwebsite)
    Rectangle {
      visible: robo.bubbleText !== ""
      anchors.horizontalCenter: parent.horizontalCenter
      y: -26 * robo.scaleFactor
      width: bubbleLbl.implicitWidth + 14
      height: 20
      radius: 4
      color: robo.cardLight
      border.width: 2
      border.color: robo.inkColor
      z: 20
      Text {
        id: bubbleLbl
        anchors.centerIn: parent
        text: robo.bubbleText
        color: robo.inkColor
        font.family: root.fontFamily
        font.pixelSize: 9
        font.bold: true
      }
    }

    Item {
      width: 66
      height: 76
      y: robo.floatY * robo.scaleFactor
      scale: robo.scaleFactor
      transformOrigin: Item.TopLeft

      Item {
        anchors.fill: parent
        transform: Scale {
          origin.x: 33; origin.y: 38
          xScale: robo.morphScaleX
          yScale: robo.morphScaleY
        }

        // Antenna stem
        Rectangle { x: 31; y: 2; width: 4; height: 12; color: robo.inkColor }

        // Antenna tip with glow
        Rectangle {
          x: 28; y: 0; width: 10; height: 7; radius: 1
          color: robo.accentColor
          border.width: 1
          border.color: robo.inkColor
          SequentialAnimation on opacity {
            loops: Animation.Infinite
            running: robo.state !== "idle"
            NumberAnimation { to: 0.45; duration: 420 }
            NumberAnimation { to: 1.0; duration: 420 }
          }
        }

        // Ears (green pulse when listening, matching ~/mysecondwebsite)
        Rectangle {
          x: 2; y: 24; width: 8; height: 17
          color: robo.state === "listening" ? "#10B981" : robo.accentColor
          border.width: 3; border.color: robo.inkColor
          SequentialAnimation on opacity {
            loops: Animation.Infinite
            running: robo.state === "listening"
            NumberAnimation { to: 0.55; duration: 400 }
            NumberAnimation { to: 1.0; duration: 400 }
          }
        }
        Rectangle {
          x: 56; y: 24; width: 8; height: 17
          color: robo.state === "listening" ? "#10B981" : robo.accentColor
          border.width: 3; border.color: robo.inkColor
          SequentialAnimation on opacity {
            loops: Animation.Infinite
            running: robo.state === "listening"
            NumberAnimation { to: 0.55; duration: 400 }
            NumberAnimation { to: 1.0; duration: 400 }
          }
        }

        // Light-mode Head (tilts when listening or thinking, matching ~/mysecondwebsite)
        Rectangle {
          x: 8; y: robo.state === "listening" ? 15 : 13; width: 50; height: 36; radius: 2
          color: robo.cardLight
          border.width: 4
          border.color: robo.inkColor
          z: 2
          rotation: robo.state === "listening" ? -5 : (robo.state === "thinking" ? 6 : 0)
          Behavior on rotation { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }
          Behavior on y { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }

          // Subtle inner bottom-right pixel shade
          Rectangle {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: 4
            width: 42; height: 5
            color: robo.shadeLight
          }

          // Eyes (version 2 crisp dark pixel squares)
          Rectangle {
            x: 9; y: robo.blink ? 12 : 9; width: 8; height: robo.blink ? 2 : 8
            color: robo.inkColor
          }
          Rectangle {
            x: 33; y: robo.blink ? 12 : 9; width: 8; height: robo.blink ? 2 : 8
            color: robo.inkColor
          }

          // Animated 3-bar mouth (dimmed when muted/shh)
          Row {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 23
            spacing: 3
            opacity: robo.state === "muted" ? 0.15 : 1.0
            Repeater {
              model: 3
              delegate: Rectangle {
                required property int index
                width: 4
                height: robo.state === "speaking" ? (index === 1 ? 6 : 4) : 3
                color: robo.accentColor
                SequentialAnimation on height {
                  loops: Animation.Infinite
                  running: robo.state === "speaking"
                  NumberAnimation { to: index === 1 ? 7 : 5; duration: 110 + index * 35 }
                  NumberAnimation { to: 2; duration: 110 + index * 35 }
                }
              }
            }
          }
        }

        // Body
        Rectangle {
          x: 15; y: 48; width: 36; height: 25; radius: 2
          color: robo.accentColor
          border.width: 4
          border.color: robo.inkColor
          z: 1
          Rectangle {
            x: 5; y: 5; width: 5; height: 5
            color: robo.state === "speaking" ? "#F59E0B" : "#ECFDF5"
            border.width: 1
            border.color: robo.inkColor
          }
          Text {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.rightMargin: 5
            anchors.bottomMargin: 3
            text: "A"
            color: robo.inkColor
            font.family: root.fontFamily
            font.pixelSize: 11
            font.bold: true
          }
        }

        // Arms (light mode)
        Rectangle {
          x: 8; y: 53; width: 9; height: 15
          color: robo.cardLight
          border.width: 3
          border.color: robo.inkColor
          rotation: 8
        }
        // Right arm: Shh/Mute (covering mouth), Listening (cupping ear), Goodbye (waving), Thinking, or Waving
        Rectangle {
          x: robo.state === "muted" ? 40 : (robo.state === "listening" ? 55 : ((robo.waving || robo.state === "goodbye") ? 54 : 49))
          y: robo.state === "muted" ? 32 : (robo.state === "listening" ? 26 : ((robo.waving || robo.state === "goodbye") ? 36 : 53))
          width: 9
          height: (robo.state === "muted" || robo.state === "listening" || robo.waving || robo.state === "goodbye") ? 18 : 15
          color: robo.state === "muted" ? robo.accentColor : robo.cardLight
          border.width: 3
          border.color: robo.inkColor
          z: (robo.state === "muted" || robo.state === "listening" || robo.waving || robo.state === "goodbye") ? 4 : 0
          transformOrigin: Item.Top
          rotation: robo.state === "muted" ? 115 : (robo.state === "listening" ? 140 : ((robo.waving || robo.state === "goodbye") ? -42 : (robo.state === "thinking" ? -22 : -8)))
          Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
          Behavior on y { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
          Behavior on rotation { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
        }
      }
    }
  }

  readonly property string py: Quickshell.env("HOME") + "/.config/omarchy/plugins/game.manager/game_manager.py"
  readonly property string apsaraPy: Quickshell.env("HOME") + "/.config/omarchy/plugins/game.manager/apsara.py"
  readonly property string soundDir: Quickshell.env("HOME") + "/.config/omarchy/plugins/game.manager/sounds"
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
  property var monitors: []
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
  property string storeSource: ""
  property int storeLimit: 120
  property int storeOffset: 0
  property bool storeAppend: false
  property int storeTotal: 0
  property int storeCatalogSize: 0
  property var storeGenres: []
  property var storeSources: []
  property var storeSync: ({})
  property var storeJobs: []
  property string storeSelected: ""
  property var storeDetail: null
  property bool storeLoading: false
  property string storePick: ""
  property bool featuredLoaded: false
  property bool storeSemantic: true
  property var storeSemanticInfo: ({})
  property int storeIndex: 0
  property int homeRow: 0
  property int homeCol: 0
  property int downloadIndex: 0
  property int libActionIndex: 0
  property string focusZone: "content"

  property var settings: ({ pauseOnOpen: true })
  property var protonVersions: []
  property var activity: []
  property bool activityErrors: false
  property real reveal: 0
  property bool pausedByUs: false
  property string pausedNames: ""
  property double lastNavSoundAt: 0
  readonly property bool overlayActive: root.pausedByUs || root.hasRunningGame()

  onViewChanged: if (root.opened) root.playNavSound()
  onSelectedIdChanged: if (root.opened) root.playNavSound()
  onHomeRowChanged: if (root.opened) root.playNavSound()
  onHomeColChanged: if (root.opened) root.playNavSound()
  onStoreIndexChanged: if (root.opened) root.playNavSound()
  onDownloadIndexChanged: if (root.opened) root.playNavSound()

  function hasRunningGame() {
    for (var i = 0; i < root.games.length; i++) {
      if (root.games[i] && root.games[i].running) return true
    }
    return false
  }

  function playLocalSound(event, force) {
    if (!force) {
      if (root.settings.soundEnabled === false) return
      var triggerEvents = { select: 1, tab: 1, toggle_on: 1, toggle_off: 1 }
      var key = triggerEvents[event] ? "soundTrigger" : ("sound" + event.charAt(0).toUpperCase() + event.slice(1))
      if (event !== "toast" && root.settings[key] === false) return
    }
    var rawVol = root.settings.soundVolume !== undefined ? Number(root.settings.soundVolume) : 80
    var vol = Math.max(0, Math.min(100, isNaN(rawVol) ? 80 : Math.round(rawVol)))
    if (vol <= 0 && !force) return
    if (force && vol <= 0) vol = 80
    var chimeEvents = { play: 1, pause: 1, resume: 1, quit: 1, open: 1, close: 1, nav: 1 }
    var pack = (root.settings.soundPack === "chime" && chimeEvents[event]) ? "chime/" : ""
    var path = root.soundDir + "/" + pack + event + ".wav"
    Quickshell.execDetached(["pw-play", "--volume", (vol / 100).toFixed(2), path])
  }

  function testSound(event) {
    root.playLocalSound(event, true)
  }

  function playUiSound(event) {
    root.playLocalSound(event, false)
  }

  function playNavSound() {
    var now = Date.now()
    if (now - root.lastNavSoundAt < 45) return
    root.lastNavSoundAt = now
    root.playLocalSound("nav", false)
  }
  property string toastGlyph: ""
  property string toastTag: ""
  property string toastTitle: ""
  property string toastText: ""
  property string toastCover: ""
  property bool toastUrgent: false
  property real toastReveal: 0
  property var toastQueue: []
  property var seenJobToasts: ({})
  property string logKind: "launch"
  property bool logErrors: false
  property var logLines: []
  property string logPath: ""
  readonly property string version: (root.manifest && root.manifest.version) || ""

  property bool resMenuOpen: false
  property int resMenuIndex: 0
  property real resMenuX: 0
  property real resMenuY: 0
  property string lightbox: ""

  property bool apsaraOpen: false
  property bool apsaraBusy: false
  property string apsaraModel: "gemini-4-hydrogen"
  property string apsaraVoiceModel: "gemini-4-live"
  property bool apsaraVoiceActive: false
  property bool apsaraMuted: false
  property string apsaraVoiceState: "idle"
  property string apsaraTranscript: ""
  property string apsaraActivity: ""
  ListModel { id: apsaraMessages }

  function apsaraAsk(text) {
    var q = String(text || "").trim()
    if (!q || root.apsaraBusy) return
    root.playLocalSound("select", false)
    apsaraMessages.append({ role: "user", text: q, model: "", tools: "" })
    var hist = []
    var start = Math.max(0, apsaraMessages.count - 9)
    for (var i = start; i < apsaraMessages.count - 1; i++) {
      var m = apsaraMessages.get(i)
      hist.push({ role: m.role, text: m.text })
    }
    root.apsaraBusy = true
    apsaraProc.command = ["python3", root.apsaraPy, "ask", JSON.stringify({ prompt: q, model: root.apsaraModel, history: hist })]
    apsaraProc.running = true
  }

  function toggleApsaraVoice() {
    root.playLocalSound("select", false)
    if (root.apsaraVoiceActive) {
      apsaraVoiceCtrlProc.command = ["python3", root.apsaraPy, "voice-stop"]
      apsaraVoiceCtrlProc.running = true
      root.apsaraVoiceActive = false
      root.apsaraMuted = false
      root.apsaraVoiceState = "idle"
      root.apsaraTranscript = ""
      root.apsaraActivity = ""
    } else {
      root.apsaraVoiceActive = true
      root.apsaraMuted = false
      root.apsaraVoiceState = "connecting"
      Quickshell.execDetached(["python3", root.apsaraPy, "voice-start", root.apsaraModel, root.apsaraVoiceModel])
    }
  }

  function toggleApsaraMute() {
    if (!root.apsaraVoiceActive) return
    root.playLocalSound("select", false)
    root.apsaraMuted = !root.apsaraMuted
    root.apsaraVoiceState = root.apsaraMuted ? "muted" : "listening"
    apsaraVoiceCtrlProc.command = ["python3", root.apsaraPy, "voice-toggle-mute"]
    apsaraVoiceCtrlProc.running = true
  }

  function open(payloadJson) {
    var payload = {}
    try { payload = JSON.parse(payloadJson || "{}") } catch (e) { payload = {} }
    if (payload.view) root.view = payload.view
    else if (root.heroGame() && root.heroGame().running) root.view = "home"
    root.homeIfPlaying = !payload.view && !payload.id && !payload.slug
    if (payload.id) root.selectGame(payload.id)
    if (payload.page) {
      root.page = payload.page
      if (payload.page === "log") root.fetchLogs()
    }
    if (payload.slug) {
      root.view = "store"
      root.openStoreGame(payload.slug)
    }
    var wasOpen = root.opened
    root.opened = true
    root.notice = ""
    root.noticeError = false
    root.resMenuOpen = false
    root.lightbox = ""
    revealAnim.stop()
    revealAnim.to = 1
    revealAnim.duration = 320
    revealAnim.easing.type = Easing.OutQuint
    revealAnim.start()
    Qt.callLater(function() { keyCatcher.forceActiveFocus() })
    root.refresh()
    root.refreshStore()
    if (!root.featuredLoaded) root.loadFeatured()
    if (!wasOpen && root.settings.pauseOnOpen !== false && !pauseProc.running) pauseProc.running = true
    if (!wasOpen) root.playUiSound("open")
  }

  function close() {
    if (!root.opened) return
    root.opened = false
    root.resMenuOpen = false
    revealAnim.stop()
    revealAnim.to = 0
    revealAnim.duration = 180
    revealAnim.easing.type = Easing.InCubic
    revealAnim.start()
    if (root.pausedByUs) {
      root.pausedByUs = false
      resumeProc.running = true
    } else {
      root.playUiSound("close")
    }
  }

  function showToast(glyph, title, text, tag, cover, urgent) {
    if (root.settings.notifications === false) return
    var item = {
      glyph: glyph || "\uf11b",
      tag: String(tag || "").toUpperCase(),
      title: String(title || "Game Manager"),
      text: String(text || ""),
      cover: String(cover || ""),
      urgent: !!urgent
    }
    if (root.toastReveal > 0 || toastAnim.running) {
      root.toastQueue.push(item)
      return
    }
    root.displayToast(item)
  }

  function displayToast(item) {
    root.toastGlyph = item.glyph
    root.toastTag = item.tag
    root.toastTitle = item.title
    root.toastText = item.text
    root.toastCover = item.cover
    root.toastUrgent = item.urgent
    toastAnim.stop()
    toastAnim.to = 1
    toastAnim.duration = 280
    toastAnim.easing.type = Easing.OutBack
    toastAnim.start()
    toastTimer.restart()
    root.playLocalSound("toast", false)
  }

  function toast(payloadJson) {
    var payload = {}
    try { payload = JSON.parse(payloadJson || "{}") } catch (e) { payload = {} }
    root.showToast(payload.glyph, payload.title, payload.text, payload.tag, payload.cover, payload.urgent)
  }

  function setSetting(key, value) {
    var next = {}
    for (var k in root.settings) next[k] = root.settings[k]
    next[key] = value
    root.settings = next
    var change = {}
    change[key] = value
    settingsProc.command = ["python3", root.py, "api", "settings", JSON.stringify({ set: change })]
    settingsProc.running = true
  }

  function fetchLogs() {
    if (root.logKind !== "activity" && root.selectedId === "") return
    if (logsProc.running) return
    logsProc.command = ["python3", root.py, "api", "logs", JSON.stringify({ kind: root.logKind, id: root.logKind === "activity" ? root.selectedId : root.selectedId, lines: 400, errors: root.logErrors })]
    logsProc.running = true
  }

  function copyLogs() {
    var body = JSON.stringify({ kind: root.logKind, id: root.selectedId, lines: 2000, errors: root.logErrors })
    copyProc.command = ["sh", "-c", "python3 \"$0\" api logs \"$1\" | python3 -c 'import json,sys; print(chr(10).join(json.load(sys.stdin).get(\"lines\", [])))' | wl-copy", root.py, body]
    copyProc.running = true
    root.notice = "Copied the log"
    root.noticeError = false
  }

  function lineColor(line) {
    if (/nvngx_update\.exe|[ef]sync: up and running/i.test(line)) return Util.alpha(root.steamMuted, 0.7)
    if (/\b(err|error|fail|failed|crash|exception|unhandled|missing)\b/i.test(line)) return root.steamUrgent
    if (/\b(warn|warning|closed after|force closed)\b/i.test(line)) return Qt.lighter(root.steamBlue, 1.25)
    if (/^---|started|resumed|ready to play|fixed/i.test(line)) return root.steamText
    return root.steamMuted
  }

  function when(t) {
    var date = new Date(t * 1000)
    var today = new Date()
    if (date.toDateString() === today.toDateString()) return Qt.formatTime(date, "hh:mm")
    return Qt.formatDate(date, "d MMM") + " " + Qt.formatTime(date, "hh:mm")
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
    root.focusZone = "content"
    root.libActionIndex = 0
    root.fillDetails(true)
    keyCatcher.forceActiveFocus()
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

  function refreshStore(append, preserveCount) {
    if (storeProc.running) {
      root.storeAgain = true
      return
    }
    root.storeAppend = !!append
    var offset = append ? storeItems.count : 0
    var reqLimit = (!append && preserveCount) ? Math.max(120, storeItems.count) : 120
    if (!append) root.storeOffset = 0
    storeProc.command = [
      "python3",
      root.py,
      "api",
      "store",
      JSON.stringify({
        query: root.storeQuery,
        genre: root.storeGenre,
        source: root.storeSource,
        offset: offset,
        limit: reqLimit,
        semantic: root.storeSemantic
      })
    ]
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
      root.logLines = []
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
    if (root.page === "log") root.fetchLogs()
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
    root.monitors = data.monitors || []
    root.setup = data.setup || {}
    root.gamesDir = data.gamesDir || ""
    if (data.settings && !settingsProc.running) root.settings = data.settings
    root.protonVersions = data.protonVersions || []
    root.activity = data.activity || []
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
        games.append({ gameId: game.id, gameName: game.name, running: !!game.running, installing: !!game.installing, cover: game.cover || "", genres: game.genres || "" })
      }
    } else {
      for (var k = 0; k < root.gamesRaw.length; k++) {
        games.setProperty(k, "running", !!root.gamesRaw[k].running)
        games.setProperty(k, "installing", !!root.gamesRaw[k].installing)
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

  function fillItems(model, items, append) {
    if (append) {
      var seen = {}
      for (var k = 0; k < model.count; k++) seen[model.get(k).slug] = true
      for (var a = 0; a < items.length; a++) {
        var extra = items[a]
        if (seen[extra.slug]) continue
        model.append({
          slug: extra.slug,
          title: extra.title,
          cover: extra.cover || "",
          year: extra.year || "",
          genres: extra.genres || "",
          size: extra.size || "",
          installed: extra.installed || "",
          job: extra.job || "",
          progress: extra.progress || 0,
          purchase: !!extra.purchase,
          semanticScore: extra.semanticScore || 0,
          edition: extra.edition === "compressed" ? "COMPRESSED" : (extra.edition === "full" ? "FULL" : "")
        })
      }
      return
    }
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
        purchase: !!item.purchase,
        semanticScore: item.semanticScore || 0,
        edition: item.edition === "compressed" ? "COMPRESSED" : (item.edition === "full" ? "FULL" : "")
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
    root.storeSources = data.sources || []
    root.storeSync = data.sync || {}
    root.storeSemanticInfo = data.semantic || {}
    root.storeJobs = data.jobs || []
    root.fillItems(storeItems, data.items || [], root.storeAppend)
    root.storeAppend = false
    if (storeItems.count > 0 && (root.storeIndex < 0 || root.storeIndex >= storeItems.count))
      root.storeIndex = 0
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
    root.playLocalSound("play", false)
    root.run("play", { id: id, quiet: true })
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

  function monitorChoices() {
    var list = [{ id: "kogan", name: "Kogan (default)" }, { id: "focused", name: "Focused screen" }]
    for (var i = 0; i < root.monitors.length; i++) {
      list.push(root.monitors[i])
    }
    return list
  }

  function monitorName(id) {
    var val = String(id || "kogan")
    if (val === "kogan" || val === "default" || val === "") {
      for (var k = 0; k < root.monitors.length; k++) {
        if (root.monitors[k].kogan) return root.monitors[k].name
      }
      return "Kogan"
    }
    if (val === "focused" || val === "auto") return "Focused screen"
    for (var i = 0; i < root.monitors.length; i++) {
      if (root.monitors[i].id === val) return root.monitors[i].name
    }
    return val
  }

  function nextMonitor() {
    var game = root.current()
    var list = root.monitorChoices()
    if (!game || list.length < 2) return
    var cur = String(game.monitor || "kogan")
    var index = 0
    for (var i = 0; i < list.length; i++) {
      if (list[i].id === cur) index = i
    }
    root.update({ monitor: list[(index + 1) % list.length].id })
  }

  function openResMenu(item) {
    var point = item.mapToItem(window, 0, item.height + Style.space(6))
    root.resMenuX = point.x
    root.resMenuY = point.y
    var cur = root.current()
    var curIdx = cur ? root.resolutions.indexOf(cur.resolution) : -1
    root.resMenuIndex = curIdx >= 0 ? curIdx : 0
    root.resMenuOpen = true
  }

  function heroActions(hero) {
    if (!hero) return ["store"]
    return hero.running ? ["play", "details", "quit", "kill"] : ["play", "details"]
  }

  function heroActionId() {
    var hero = root.heroGame()
    var acts = root.heroActions(hero)
    var idx = Math.max(0, Math.min(acts.length - 1, root.homeCol))
    return acts[idx] || "play"
  }

  function libraryActions(cur) {
    if (!cur) return []
    var acts = ["play"]
    if (cur.running) {
      acts.push("quit")
      acts.push("kill")
    }
    acts.push("fullscreen")
    acts.push("res")
    if (root.gpus.length > 0) acts.push("gpu")
    acts.push("screen")
    acts.push("doctor")
    return acts
  }

  function libraryActionId() {
    var cur = root.current()
    var acts = root.libraryActions(cur)
    if (!acts.length) return ""
    var idx = Math.max(0, Math.min(acts.length - 1, root.libActionIndex))
    return acts[idx]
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
    var lowered = name.toLowerCase()
    if (lowered.indexOf(query) !== -1) return true
    var qNorm = query.replace(/[^a-z0-9]+/g, "")
    var nNorm = lowered.replace(/[^a-z0-9]+/g, "")
    return qNorm !== "" && nNorm.indexOf(qNorm) !== -1
  }

  function stepView(delta) {
    var order = ["home", "library", "store", "downloads", "settings"]
    var idx = order.indexOf(root.view)
    if (idx < 0) idx = 0
    root.view = order[(idx + delta + order.length) % order.length]
    if (root.view === "downloads") root.refreshStore(false)
    keyCatcher.forceActiveFocus()
  }

  function stepLibrary(delta) {
    var visibleIds = []
    for (var i = 0; i < games.count; i++) {
      var g = games.get(i)
      if (root.matches(g.gameName)) visibleIds.push(g.gameId)
    }
    if (!visibleIds.length) return false
    var idx = visibleIds.indexOf(root.selectedId)
    if (idx >= 0 && ((delta < 0 && idx === 0) || (delta > 0 && idx === visibleIds.length - 1))) return false
    var next = idx < 0 ? 0 : Math.max(0, Math.min(visibleIds.length - 1, idx + delta))
    root.selectedId = visibleIds[next]
    root.fillDetails(true)
    return true
  }

  function stepLibraryTab(delta) {
    var tabs = ["overview", "settings", "files", "log"]
    var idx = tabs.indexOf(root.page)
    if (idx < 0) idx = 0
    root.page = tabs[(idx + delta + tabs.length) % tabs.length]
    if (root.page === "log") root.fetchLogs()
  }

  function cycleFocus(backwards) {
    if (root.view === "store") {
      if (storeSearch.input.activeFocus) {
        keyCatcher.forceActiveFocus()
        root.focusZone = "content"
        return
      }
      if (root.focusZone === "content" && root.storeSelected !== "") {
        root.focusZone = "detail"
        return
      }
      if (root.focusZone === "detail" || (root.focusZone === "content" && root.storeSelected === "")) {
        root.focusZone = backwards ? "content" : "nav"
        if (backwards && !root.storeSelected) storeSearch.input.forceActiveFocus()
        return
      }
      root.focusZone = "content"
      storeSearch.input.forceActiveFocus()
      return
    }
    if (root.view === "library") {
      if (searchField.input.activeFocus) {
        keyCatcher.forceActiveFocus()
        root.focusZone = "content"
        return
      }
      if (!backwards) {
        if (root.focusZone === "content") { root.focusZone = "actions"; root.libActionIndex = 0; return }
        if (root.focusZone === "actions") { root.focusZone = "tabs"; return }
        if (root.focusZone === "tabs") { root.focusZone = "nav"; return }
        root.focusZone = "content"
        searchField.input.forceActiveFocus()
        return
      }
      if (root.focusZone === "nav") { root.focusZone = "tabs"; return }
      if (root.focusZone === "tabs") { root.focusZone = "actions"; return }
      if (root.focusZone === "actions") { root.focusZone = "content"; return }
      root.focusZone = "nav"
      return
    }
    if (root.view === "home") {
      if (root.focusZone === "nav") {
        root.focusZone = "content"
        root.homeRow = 0
        return
      }
      var maxRow = featuredItems.count > 0 ? 2 : (games.count > 0 ? 1 : 0)
      if (!backwards) {
        if (root.homeRow < maxRow) {
          root.homeRow++
          if (root.homeRow === 1 && games.count === 0) root.homeRow = maxRow
          root.homeCol = 0
        } else {
          root.focusZone = "nav"
        }
      } else {
        if (root.homeRow > 0) {
          root.homeRow--
          if (root.homeRow === 1 && games.count === 0) root.homeRow = 0
          root.homeCol = 0
        } else {
          root.focusZone = "nav"
        }
      }
      return
    }
    root.focusZone = root.focusZone === "nav" ? "content" : "nav"
  }

  function activateFocused() {
    if (root.resMenuOpen) {
      if (root.resolutions.length > 0) {
        var rIdx = Math.max(0, Math.min(root.resolutions.length - 1, root.resMenuIndex))
        root.resMenuOpen = false
        root.update({ resolution: root.resolutions[rIdx] })
      } else {
        root.resMenuOpen = false
      }
      return
    }
    if (root.focusZone === "nav") {
      root.focusZone = "content"
      return
    }
    if (root.view === "home") {
      if (root.homeRow === 0) {
        var hero = root.heroGame()
        var act = root.heroActionId()
        if (!hero || act === "store") root.view = "store"
        else if (hero.installing) return
        else if (act === "play") hero.running ? root.dismiss() : root.play(hero.id)
        else if (act === "details") root.selectGame(hero.id)
        else if (act === "quit") root.run("stop", { id: hero.id })
        else if (act === "kill") root.run("kill", { id: hero.id })
      } else if (root.homeRow === 1 && games.count >= 0) {
        if (root.homeCol >= games.count) {
          root.view = "store"
          root.focusZone = "content"
        } else if (games.count > 0) {
          var gIdx = Math.max(0, Math.min(games.count - 1, root.homeCol))
          root.selectGame(games.get(gIdx).gameId)
        }
      } else if (root.homeRow === 2 && featuredItems.count > 0) {
        var fIdx = Math.max(0, Math.min(featuredItems.count - 1, root.homeCol))
        root.view = "store"
        root.openStoreGame(featuredItems.get(fIdx).slug)
        root.focusZone = "detail"
      }
      return
    }
    if (root.view === "library") {
      var cur = root.current()
      if (!cur) return
      if (root.focusZone === "actions") {
        var libAct = root.libraryActionId()
        if (libAct === "play") {
          if (!cur.installing) cur.running ? root.dismiss() : root.play(cur.id)
        }
        else if (libAct === "quit" && cur.running) root.run("stop", { id: root.selectedId })
        else if (libAct === "kill" && cur.running) root.run("kill", { id: root.selectedId })
        else if (libAct === "fullscreen") root.update({ fullscreen: !cur.fullscreen })
        else if (libAct === "res") root.resMenuOpen ? root.resMenuOpen = false : root.openResMenu(resChip)
        else if (libAct === "gpu") root.nextGpu()
        else if (libAct === "screen") root.nextMonitor()
        else if (libAct === "doctor") root.run("doctor", { id: root.selectedId, fix: true })
        return
      }
      if (!cur.installing) cur.running ? root.dismiss() : root.play(cur.id)
      return
    }
    if (root.view === "store") {
      if (root.focusZone === "detail" && root.storeDetail) {
        var owned = root.installedId(root.storeSelected)
        if (owned !== "") {
          root.play(owned)
          return
        }
        var job = root.jobFor(root.storeSelected)
        var working = !!job && job.state !== "done" && job.state !== "error" && job.state !== "cancelled"
        if (!working && root.storeDetail.files && root.storeDetail.files.length > 0) {
          root.run("install", { slug: root.storeSelected, file: root.storePick })
        }
        return
      }
      if (storeItems.count > 0) {
        var sIdx = Math.max(0, Math.min(storeItems.count - 1, root.storeIndex))
        root.openStoreGame(storeItems.get(sIdx).slug)
        root.focusZone = "detail"
      }
      return
    }
    if (root.view === "downloads" && jobsModel.count > 0) {
      var dIdx = Math.max(0, Math.min(jobsModel.count - 1, root.downloadIndex))
      var dJob = jobsModel.get(dIdx)
      if (dJob.phase === "done" && dJob.gameId !== "") root.play(dJob.gameId)
      else if (dJob.phase === "error" || dJob.phase === "cancelled") root.run("install", { slug: dJob.slug })
      else if (dJob.phase === "downloading" || dJob.phase === "queued" || dJob.phase === "resolving") root.run("cancel", { slug: dJob.slug })
    }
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

  NumberAnimation { id: revealAnim; target: root; property: "reveal" }
  NumberAnimation {
    id: toastAnim
    target: root
    property: "toastReveal"
    onStopped: {
      if (root.toastReveal <= 0 && root.toastQueue.length > 0) {
        var nextToast = root.toastQueue.shift()
        root.displayToast(nextToast)
      }
    }
  }

  Timer {
    id: toastTimer
    interval: 3600
    onTriggered: {
      toastAnim.stop()
      toastAnim.to = 0
      toastAnim.duration = 240
      toastAnim.easing.type = Easing.InCubic
      toastAnim.start()
    }
  }

  Timer {
    id: bgStatusTimer
    // 5 s while the window is open, 15 s while it is closed (background download toasts).
    interval: root.opened ? 5000 : 15000
    repeat: true
    running: root.settings.notifications !== false
    onTriggered: {
      if (!bgStatusProc.running) bgStatusProc.running = true
    }
  }

  Process {
    id: bgStatusProc
    command: ["python3", root.py, "api", "status", "{}"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var data = {}
        try { data = JSON.parse(text || "{}") } catch (e) { return }
        var recent = data.recentJobs || []
        for (var i = 0; i < recent.length; i++) {
          var job = recent[i]
          var key = job.slug + ":" + job.state
          if (root.seenJobToasts[key]) continue
          root.seenJobToasts[key] = true
          if (job.state === "done") {
            root.showToast("\uf00c", job.title, job.message || "Ready to play", "READY TO PLAY", job.cover || "", false)
            root.refresh()
            root.refreshStore(false, true)
          } else if (job.state === "error") {
            root.showToast("\uf071", job.title, job.message || "Install failed", "INSTALL FAILED", job.cover || "", true)
            root.refreshStore(false, true)
          }
        }
      }
    }
  }

  Process {
    id: pauseProc
    command: ["python3", root.py, "api", "pause", "{}"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var data = {}
        try { data = JSON.parse(text || "{}") } catch (e) { return }
        var names = data.games || []
        if (!names.length) return
        if (!root.opened) {
          resumeProc.running = true
          return
        }
        root.pausedByUs = true
        root.pausedNames = names.join(", ")
        root.showToast("\uf04c", root.pausedNames, "Paused while Game Manager is open", "GAME PAUSED")
        root.refresh()
        Qt.callLater(function() { keyCatcher.forceActiveFocus() })
      }
    }
  }

  Process {
    id: soundProc
    command: []
  }

  Process {
    id: navSoundProc
    command: []
  }

  Process {
    id: apsaraProc
    command: []
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root.apsaraBusy = false
        var data = {}
        try { data = JSON.parse(text || "{}") } catch (e) { data = { ok: false, error: "Invalid response from Apsara" } }
        if (!data.ok) {
          apsaraMessages.append({ role: "model", text: data.error || "Apsara hit an error.", model: root.apsaraModel, tools: "" })
          return
        }
        var toolsList = []
        var used = data.toolsUsed || []
        for (var i = 0; i < used.length; i++) {
          if (toolsList.indexOf(used[i].name) === -1) toolsList.push(used[i].name)
        }
        apsaraMessages.append({
          role: "model",
          text: data.reply || "Done.",
          model: data.model || root.apsaraModel,
          tools: toolsList.join(" · ")
        })
        root.playLocalSound("toast", false)
        if (used.length > 0) root.refresh()
      }
    }
  }

  Process {
    id: apsaraVoiceCtrlProc
    command: []
  }

  Process {
    id: apsaraVoicePollProc
    command: ["python3", root.apsaraPy, "voice-status"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var data = {}
        try { data = JSON.parse(text || "{}") } catch (e) { return }
        root.apsaraVoiceActive = !!data.active
        root.apsaraMuted = !!data.muted
        root.apsaraVoiceState = String(data.state || (data.active ? (data.muted ? "muted" : "listening") : "idle"))
        root.apsaraTranscript = String(data.transcript || "")
        root.apsaraActivity = String(data.activity || "")
      }
    }
  }

  Timer {
    interval: 600
    repeat: true
    running: root.opened && (root.apsaraOpen || root.apsaraVoiceActive)
    onTriggered: if (!apsaraVoicePollProc.running) apsaraVoicePollProc.running = true
  }

  Process {
    id: resumeProc
    command: ["python3", root.py, "api", "resume", JSON.stringify({ focus: true })]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var data = {}
        try { data = JSON.parse(text || "{}") } catch (e) { return }
        var names = data.games || []
        if (names.length) root.showToast("\uf04b", names.join(", "), "Returning to game", "RESUMED")
        root.pausedNames = ""
      }
    }
  }

  Process {
    id: settingsProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var data = {}
        try { data = JSON.parse(text || "{}") } catch (e) { return }
        if (!data.ok) {
          root.notice = data.error || "Could not save the setting"
          root.noticeError = true
          return
        }
        if (data.settings) root.settings = data.settings
        root.notice = "Saved"
        root.noticeError = false
      }
    }
  }

  Process {
    id: logsProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var data = {}
        try { data = JSON.parse(text || "{}") } catch (e) { return }
        if (!data.ok) {
          root.logLines = [data.error || "Could not read the log"]
          return
        }
        var atEnd = logList.atYEnd || logList.count === 0
        root.logLines = data.lines || []
        root.logPath = data.path || ""
        if (atEnd) Qt.callLater(function() { logList.positionViewAtEnd() })
      }
    }
  }

  Process { id: copyProc }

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
      if (root.pending === "install" || root.pending === "cancel" || root.pending === "remove") root.refreshStore(false, true)
    }
  }

  Timer {
    interval: 2000
    repeat: true
    running: root.opened
    onTriggered: {
      if (!root.busy) root.refresh()
      if (root.view === "library" && root.page === "log") root.fetchLogs()
      var syncing = root.storeSync.phase === "list" || root.storeSync.phase === "details"
      if (root.activeJobs() > 0 || syncing || root.view === "downloads") root.refreshStore(false, true)
    }
  }

  Timer {
    id: searchDelay
    interval: 280
    onTriggered: {
      root.storeIndex = 0
      root.refreshStore(false)
    }
  }

  FloatingWindow {
    id: panel
    visible: !root.overlayActive && (root.opened || root.reveal > 0)
    title: "Game Manager"
    color: root.steamBg
    implicitWidth: Style.space(1320)
    implicitHeight: Style.space(840)
    minimumSize: Qt.size(Style.space(800), Style.space(520))
    onVisibleChanged: {
      if (!visible && !root.overlayActive && root.opened) root.dismiss()
    }
    Item { id: floatingHost; anchors.fill: parent }
  }

  PanelWindow {
    id: overlayPanel
    visible: root.overlayActive && (root.opened || root.reveal > 0)
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    WlrLayershell.namespace: "game-manager"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    exclusionMode: ExclusionMode.Ignore
    Rectangle { anchors.fill: parent; color: Color.menu.scrim; opacity: root.reveal }
    MouseArea { anchors.fill: parent; onClicked: root.dismiss() }
    Item { id: overlayHost; anchors.fill: parent }
  }

  Rectangle {
    id: window
    parent: root.overlayActive ? overlayHost : floatingHost
    anchors.centerIn: parent
    width: root.overlayActive ? Math.min(parent.width - Style.space(48), Style.space(1720)) : parent.width
    height: root.overlayActive ? Math.min(parent.height - Style.space(40), Style.space(1040)) : parent.height
    opacity: root.reveal
    scale: root.overlayActive ? (0.94 + 0.06 * root.reveal) : 1
    radius: root.overlayActive ? root.steamRadius + Style.space(4) : 0
    border.width: root.overlayActive ? 1 : 0
    border.color: root.steamLine
    color: root.steamBg
    clip: true

      MouseArea { anchors.fill: parent; onClicked: root.resMenuOpen = false }
      FocusScope {
        id: keyCatcher
        anchors.fill: parent
        focus: true
        Keys.priority: Keys.BeforeItem
        Keys.onEscapePressed: function(event) {
          if (root.lightbox !== "") root.lightbox = ""
          else if (root.resMenuOpen) root.resMenuOpen = false
          else if (root.view === "store" && root.storeSelected !== "") {
            root.storeSelected = ""
            root.focusZone = "content"
          } else if (root.view === "store" && root.storeQuery !== "") {
            storeSearch.text = ""
            root.storeQuery = ""
            root.refreshStore(false)
          } else if (root.view === "library" && root.filterText !== "") {
            searchField.text = ""
            root.filterText = ""
          } else root.dismiss()
          event.accepted = true
        }
        Keys.onPressed: function(event) {
          var inputFocused = searchField.input.activeFocus || storeSearch.input.activeFocus || pathField.input.activeFocus || dllField.activeFocus || fileField.input.activeFocus
          if ((event.modifiers & Qt.AltModifier)) {
            if (event.key === Qt.Key_1) root.view = "home"
            else if (event.key === Qt.Key_2) root.view = "library"
            else if (event.key === Qt.Key_3) root.view = "store"
            else if (event.key === Qt.Key_4) root.view = "downloads"
            else if (event.key === Qt.Key_5) root.view = "settings"
            else return
            root.focusZone = "content"
            keyCatcher.forceActiveFocus()
            event.accepted = true
            return
          }
          if ((event.modifiers & Qt.ControlModifier) && (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab)) {
            root.stepView((event.key === Qt.Key_Backtab || (event.modifiers & Qt.ShiftModifier)) ? -1 : 1)
            event.accepted = true
            return
          }
          if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_F) {
            if (root.view === "library") searchField.input.forceActiveFocus()
            else {
              root.view = "store"
              storeSearch.input.forceActiveFocus()
            }
            event.accepted = true
            return
          }
          if (inputFocused) return

          if (root.resMenuOpen) {
            if (event.key === Qt.Key_Up) {
              root.resMenuIndex = Math.max(0, root.resMenuIndex - 1)
              event.accepted = true
              return
            }
            if (event.key === Qt.Key_Down) {
              root.resMenuIndex = Math.min(Math.max(0, root.resolutions.length - 1), root.resMenuIndex + 1)
              event.accepted = true
              return
            }
            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
              root.activateFocused()
              event.accepted = true
              return
            }
          }
          if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
            root.cycleFocus((event.key === Qt.Key_Backtab) || !!(event.modifiers & Qt.ShiftModifier))
            event.accepted = true
            return
          }
          if (root.focusZone === "nav") {
            if (event.key === Qt.Key_Left) { root.stepView(-1); root.focusZone = "nav"; event.accepted = true; return }
            if (event.key === Qt.Key_Right) { root.stepView(1); root.focusZone = "nav"; event.accepted = true; return }
            if (event.key === Qt.Key_Down || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
              root.focusZone = "content"
              event.accepted = true
              return
            }
          }
          if (event.key === Qt.Key_Slash) {
            if (root.view === "library") searchField.input.forceActiveFocus()
            else {
              root.view = "store"
              storeSearch.input.forceActiveFocus()
            }
            event.accepted = true
            return
          }
          if (event.key === Qt.Key_Backspace) {
            if (root.view === "library" && searchField.text.length > 0) {
              searchField.text = searchField.text.slice(0, -1)
              root.filterText = searchField.text
              event.accepted = true
              return
            }
            if (root.view === "store" && storeSearch.text.length > 0) {
              storeSearch.text = storeSearch.text.slice(0, -1)
              root.storeQuery = storeSearch.text
              searchDelay.restart()
              event.accepted = true
              return
            }
          }
          if (event.text && event.text.length > 0 && !(event.modifiers & (Qt.ControlModifier | Qt.MetaModifier)) && event.text.charCodeAt(0) >= 32) {
            if (root.view === "library") {
              searchField.input.forceActiveFocus()
              searchField.text += event.text
              root.filterText = searchField.text
            } else {
              root.view = "store"
              root.focusZone = "content"
              storeSearch.input.forceActiveFocus()
              storeSearch.text += event.text
              root.storeQuery = storeSearch.text
              searchDelay.restart()
            }
            event.accepted = true
            return
          }
          if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            root.activateFocused()
            event.accepted = true
            return
          }
          if (root.view === "library") {
            var curLib = root.current()
            var libActs = root.libraryActions(curLib)
            if (root.focusZone === "actions") {
              if (event.key === Qt.Key_Up) { root.focusZone = "nav"; event.accepted = true; return }
              if (event.key === Qt.Key_Down) { root.focusZone = "tabs"; event.accepted = true; return }
              if (event.key === Qt.Key_Left) {
                if (root.libActionIndex > 0) root.libActionIndex--
                else root.focusZone = "content"
                event.accepted = true
                return
              }
              if (event.key === Qt.Key_Right && libActs.length > 0) {
                root.libActionIndex = Math.min(libActs.length - 1, root.libActionIndex + 1)
                event.accepted = true
                return
              }
            }
            if (root.focusZone === "tabs") {
              var libTabs = ["overview", "settings", "files", "log"]
              if (event.key === Qt.Key_Up) { root.focusZone = "actions"; event.accepted = true; return }
              if (event.key === Qt.Key_Left) {
                if (libTabs.indexOf(root.page) <= 0) root.focusZone = "content"
                else root.stepLibraryTab(-1)
                event.accepted = true
                return
              }
              if (event.key === Qt.Key_Right) { root.stepLibraryTab(1); event.accepted = true; return }
            }
            if (event.key === Qt.Key_Up) {
              if (!root.stepLibrary(-1)) root.focusZone = "nav"
              event.accepted = true
              return
            }
            if (event.key === Qt.Key_Down) { root.stepLibrary(1); event.accepted = true; return }
            if (event.key === Qt.Key_Right) {
              if (libActs.length > 0) {
                root.focusZone = "actions"
                root.libActionIndex = 0
              } else {
                root.stepLibraryTab(1)
              }
              event.accepted = true
              return
            }
            if (event.key === Qt.Key_Left) { root.stepLibraryTab(-1); event.accepted = true; return }
          }
          if (root.view === "store") {
            if (root.focusZone === "detail") {
              if (event.key === Qt.Key_Left) {
                root.focusZone = "content"
                event.accepted = true
                return
              }
              var dStep = event.key === Qt.Key_Down ? 0.25 : (event.key === Qt.Key_Up ? -0.25 : 0)
              if (dStep !== 0) {
                var dLimit = Math.max(0, storeDetailFlick.contentHeight - storeDetailFlick.height)
                storeDetailFlick.contentY = Math.max(0, Math.min(dLimit, storeDetailFlick.contentY + dStep * storeDetailFlick.height))
                event.accepted = true
                return
              }
            }
            if (storeItems.count > 0) {
              var cols = Math.max(1, storeGrid.columns)
              if (event.key === Qt.Key_Up && root.storeIndex < cols) {
                root.focusZone = "nav"
                event.accepted = true
                return
              }
              var next = root.storeIndex
              if (event.key === Qt.Key_Right) next = Math.min(storeItems.count - 1, root.storeIndex + 1)
              else if (event.key === Qt.Key_Left) next = Math.max(0, root.storeIndex - 1)
              else if (event.key === Qt.Key_Down) next = Math.min(storeItems.count - 1, root.storeIndex + cols)
              else if (event.key === Qt.Key_Up) next = Math.max(0, root.storeIndex - cols)
              else next = -1
              if (next >= 0) {
                root.storeIndex = next
                storeGrid.positionViewAtIndex(next, GridView.Contain)
                if (next >= storeItems.count - cols * 2 && storeItems.count < root.storeTotal && !storeProc.running) {
                  root.refreshStore(true)
                }
                event.accepted = true
                return
              }
            } else if (event.key === Qt.Key_Up) {
              root.focusZone = "nav"
              event.accepted = true
              return
            }
          }
          if (root.view === "home") {
            var maxRow = featuredItems.count > 0 ? 2 : (games.count > 0 ? 1 : 0)
            if (event.key === Qt.Key_Down && root.homeRow < maxRow) {
              root.homeRow++
              if (root.homeRow === 1 && games.count === 0) root.homeRow = maxRow
              root.homeCol = 0
              homeView.contentY = root.homeRow === 1 ? Math.min(Math.max(0, homeView.contentHeight - homeView.height), Style.space(340)) : Math.max(0, homeView.contentHeight - homeView.height)
              event.accepted = true
              return
            }
            if (event.key === Qt.Key_Up) {
              if (root.homeRow === 0) {
                root.focusZone = "nav"
              } else {
                root.homeRow--
                if (root.homeRow === 1 && games.count === 0) root.homeRow = 0
                root.homeCol = 0
                homeView.contentY = root.homeRow === 0 ? 0 : Math.min(Math.max(0, homeView.contentHeight - homeView.height), Style.space(340))
              }
              event.accepted = true
              return
            }
            if (root.homeRow === 0 && (event.key === Qt.Key_Left || event.key === Qt.Key_Right)) {
              var hActs = root.heroActions(root.heroGame())
              if (hActs.length > 0) {
                root.homeCol = Math.max(0, Math.min(hActs.length - 1, root.homeCol + (event.key === Qt.Key_Right ? 1 : -1)))
              }
              event.accepted = true
              return
            }
            if (root.homeRow === 1 && (event.key === Qt.Key_Left || event.key === Qt.Key_Right)) {
              root.homeCol = Math.max(0, Math.min(games.count, root.homeCol + (event.key === Qt.Key_Right ? 1 : -1)))
              if (root.homeCol < games.count) yourGamesList.positionViewAtIndex(root.homeCol, ListView.Contain)
              else yourGamesList.positionViewAtEnd()
              event.accepted = true
              return
            }
            if (root.homeRow === 2 && featuredItems.count > 0 && (event.key === Qt.Key_Left || event.key === Qt.Key_Right)) {
              root.homeCol = Math.max(0, Math.min(featuredItems.count - 1, root.homeCol + (event.key === Qt.Key_Right ? 1 : -1)))
              featuredList.positionViewAtIndex(root.homeCol, ListView.Contain)
              event.accepted = true
              return
            }
          }
          if (root.view === "downloads") {
            if (event.key === Qt.Key_Down && jobsModel.count > 0) { root.downloadIndex = Math.min(jobsModel.count - 1, root.downloadIndex + 1); event.accepted = true; return }
            if (event.key === Qt.Key_Up) {
              if (root.downloadIndex <= 0 || jobsModel.count === 0) root.focusZone = "nav"
              else root.downloadIndex = Math.max(0, root.downloadIndex - 1)
              event.accepted = true
              return
            }
          }
          if (root.view === "settings" && event.key === Qt.Key_Up && prefsView.contentY <= 2) {
            root.focusZone = "nav"
            event.accepted = true
            return
          }
          var flick = root.view === "home" ? homeView : (root.view === "settings" ? prefsView : null)
          var step = 0
          if (event.key === Qt.Key_PageDown) step = 0.85
          else if (event.key === Qt.Key_PageUp) step = -0.85
          else if (event.key === Qt.Key_Down) step = 0.15
          else if (event.key === Qt.Key_Up) step = -0.15
          if (flick && step !== 0) {
            var limit = Math.max(0, flick.contentHeight - flick.height)
            flick.contentY = Math.max(0, Math.min(limit, flick.contentY + step * flick.height))
            event.accepted = true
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
              border.width: root.focusZone === "nav" && root.view === "home" ? 2 : 0
              border.color: root.steamText
              onClicked: { root.view = "home"; root.focusZone = "content"; keyCatcher.forceActiveFocus() }
            }
            NavPill {
              caption: "Library"
              glyph: "\uf009"
              active: root.view === "library"
              badge: root.gamesRaw.length > 0 ? String(root.gamesRaw.length) : ""
              border.width: root.focusZone === "nav" && root.view === "library" ? 2 : 0
              border.color: root.steamText
              onClicked: { root.view = "library"; root.focusZone = "content"; keyCatcher.forceActiveFocus() }
            }
            NavPill {
              caption: "Store"
              glyph: "\uf07a"
              active: root.view === "store"
              border.width: root.focusZone === "nav" && root.view === "store" ? 2 : 0
              border.color: root.steamText
              onClicked: { root.view = "store"; root.focusZone = "content"; keyCatcher.forceActiveFocus() }
            }
            NavPill {
              caption: "Downloads"
              glyph: "\uf019"
              active: root.view === "downloads"
              badge: root.activeJobs() > 0 ? String(root.activeJobs()) : ""
              border.width: root.focusZone === "nav" && root.view === "downloads" ? 2 : 0
              border.color: root.steamText
              onClicked: {
                root.view = "downloads"
                root.focusZone = "content"
                keyCatcher.forceActiveFocus()
                root.refreshStore()
              }
            }
            Item { Layout.fillWidth: true }
            Rectangle {
              visible: root.pausedByUs
              Layout.preferredHeight: Style.space(30)
              Layout.preferredWidth: pausedRow.implicitWidth + Style.space(22)
              radius: height / 2
              color: Util.alpha(root.steamBlue, 0.16)
              border.width: 1
              border.color: root.steamBlue
              Row {
                id: pausedRow
                anchors.centerIn: parent
                spacing: Style.space(8)
                Text {
                  text: "\uf04c"
                  color: root.steamBlue
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.bodySmall
                  anchors.verticalCenter: parent.verticalCenter
                  SequentialAnimation on opacity {
                    running: root.pausedByUs
                    loops: Animation.Infinite
                    NumberAnimation { to: 0.35; duration: 700; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 1; duration: 700; easing.type: Easing.InOutSine }
                  }
                }
                Text {
                  text: "PAUSED  ·  " + root.pausedNames
                  color: root.steamText
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.caption
                  font.bold: true
                  font.letterSpacing: 0.8
                  elide: Text.ElideRight
                  width: Math.min(implicitWidth, Style.space(220))
                  anchors.verticalCenter: parent.verticalCenter
                }
              }
            }
            Text {
              visible: !root.protonReady
              text: "\uf071  Proton missing"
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
              Layout.preferredWidth: apsaraBtnRow.implicitWidth + Style.space(18)
              Layout.preferredHeight: Style.space(34)
              radius: height / 2
              color: root.apsaraOpen ? root.steamBlue : (apsaraBtnMouse.containsMouse ? root.steamHover : root.steamCard)
              border.width: 1
              border.color: root.apsaraOpen ? root.steamBlue : root.steamLine
              Row {
                id: apsaraBtnRow
                anchors.centerIn: parent
                spacing: Style.space(6)
                ApsaraRobot {
                  scaleFactor: 0.30
                  animateFloat: false
                  state: root.apsaraBusy ? "thinking" : (root.apsaraVoiceActive ? root.apsaraVoiceState : "idle")
                  anchors.verticalCenter: parent.verticalCenter
                }
                Text {
                  text: "Apsara"
                  color: root.apsaraOpen ? root.steamOnAccent : root.steamText
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.bodySmall
                  font.bold: true
                  anchors.verticalCenter: parent.verticalCenter
                }
              }
              MouseArea {
                id: apsaraBtnMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: root.playNavSound()
                onClicked: {
                  root.playLocalSound("tab", false)
                  root.toggleApsaraVoice()
                }
              }
            }
            Rectangle {
              Layout.preferredWidth: Style.space(36)
              Layout.preferredHeight: Style.space(36)
              radius: height / 2
              color: root.view === "settings" ? root.steamBlue : (gearMouse.containsMouse ? root.steamHover : "transparent")
              border.width: root.focusZone === "nav" && root.view === "settings" ? 2 : 0
              border.color: root.steamText
              Text {
                anchors.centerIn: parent
                text: "\uf013"
                color: root.view === "settings" ? root.steamOnAccent : root.steamText
                font.family: root.fontFamily
                font.pixelSize: Style.font.title
                rotation: gearMouse.containsMouse ? 60 : 0
                Behavior on rotation { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
              }
              MouseArea {
                id: gearMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: root.playNavSound()
                onClicked: {
                  root.playLocalSound("tab", false)
                  root.view = "settings"
                }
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
                onEntered: root.playNavSound()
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
                    focused: root.view === "home" && root.focusZone === "content" && root.homeRow === 0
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
                      text: parent.hero && parent.hero.installing ? "\uf019  INSTALLING" : (parent.hero && parent.hero.running ? (parent.hero.paused ? "\uf04c  PAUSED" : "\uf111  NOW PLAYING") : (parent.hero && parent.hero.lastPlayed ? "CONTINUE PLAYING" : "READY TO PLAY"))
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
                      text: parent.hero && parent.hero.about ? (Array.isArray(parent.hero.about) ? (parent.hero.about[0] || "") : String(parent.hero.about)) : ""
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
                        caption: hero && hero.installing ? "INSTALLING…" : (hero && hero.running ? "RESUME" : "PLAY")
                        glyph: hero && hero.installing ? "\uf110" : "\uf04b"
                        enabled: !root.busy && !!hero && !hero.installing
                        focused: root.view === "home" && root.focusZone === "content" && root.homeRow === 0 && root.heroActionId() === "play"
                        onClicked: if (!hero.installing) (hero.running ? root.dismiss() : root.play(hero.id))
                      }
                      PlayButton {
                        property var hero: parent.parent.hero
                        caption: "DETAILS"
                        glyph: "\uf05a"
                        primary: false
                        focused: root.view === "home" && root.focusZone === "content" && root.homeRow === 0 && root.heroActionId() === "details"
                        onClicked: root.selectGame(hero.id)
                      }
                      PlayButton {
                        property var hero: parent.parent.hero
                        visible: !!hero && hero.running
                        caption: "QUIT"
                        glyph: "\uf00d"
                        primary: false
                        focused: root.view === "home" && root.focusZone === "content" && root.homeRow === 0 && root.heroActionId() === "quit"
                        onClicked: root.run("stop", { id: hero.id })
                      }
                      PlayButton {
                        property var hero: parent.parent.hero
                        visible: !!hero && hero.running
                        caption: "FORCE CLOSE"
                        glyph: "\uf0e7"
                        primary: false
                        focused: root.view === "home" && root.focusZone === "content" && root.homeRow === 0 && root.heroActionId() === "kill"
                        onClicked: root.run("kill", { id: hero.id })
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
                  id: yourGamesList
                  width: parent.width
                  height: Style.space(176) * 1.5 + Style.space(56)
                  orientation: ListView.Horizontal
                  spacing: Style.space(18)
                  clip: false
                  model: games
                  delegate: CoverTile {
                    required property int index
                    required property string gameId
                    required property string gameName
                    required property string cover
                    required property bool running
                    required property bool installing
                    required property string genres
                    width: Style.space(176)
                    label: gameName
                    subtitle: installing ? "Installing…" : (running ? "Playing now" : genres)
                    art: cover
                    selected: root.view === "home" && root.homeRow === 1 && root.homeCol === index
                    badge: installing ? "INSTALLING" : (running ? "PLAYING" : "")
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
                      property bool tileFocused: root.view === "home" && root.focusZone === "content" && root.homeRow === 1 && root.homeCol === games.count
                      color: (addTileMouse.containsMouse || tileFocused) ? root.steamHover : root.steamCard
                      border.width: tileFocused ? 2 : 1
                      border.color: (addTileMouse.containsMouse || tileFocused) ? root.steamBlue : root.steamLine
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
                        onEntered: root.playNavSound()
                        onClicked: {
                          root.playLocalSound("tab", false)
                          root.view = "store"
                        }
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
                      onEntered: root.playNavSound()
                      onClicked: {
                        root.playLocalSound("tab", false)
                        root.view = "store"
                      }
                    }
                  }
                }
                ListView {
                  id: featuredList
                  width: parent.width
                  height: Style.space(150) * 1.5 + Style.space(56)
                  orientation: ListView.Horizontal
                  spacing: Style.space(16)
                  model: featuredItems
                  delegate: CoverTile {
                    required property int index
                    required property string slug
                    required property string title
                    required property string cover
                    required property string year
                    required property string size
                    required property string installed
                    required property string edition
                    width: Style.space(150)
                    label: title
                    tag: edition
                    art: cover
                    selected: root.view === "home" && root.homeRow === 2 && root.homeCol === index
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
                  onEscaped: {
                    if (text !== "") { text = ""; root.filterText = "" }
                    else keyCatcher.forceActiveFocus()
                  }
                  onDownPressed: { keyCatcher.forceActiveFocus(); root.focusZone = "content"; root.stepLibrary(1) }
                  onUpPressed: { keyCatcher.forceActiveFocus(); root.focusZone = "nav" }
                  onAccepted: { keyCatcher.forceActiveFocus(); root.activateFocused() }
                  onTabPressed: function(backwards) { keyCatcher.forceActiveFocus(); root.cycleFocus(backwards) }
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
                          onEntered: root.playNavSound()
                          onClicked: {
                            root.playLocalSound("select", false)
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
                          onEntered: root.playNavSound()
                          onClicked: {
                            root.playLocalSound("select", false)
                            root.run("add", { name: gameName, exe: exe })
                          }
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
                      onEntered: root.playNavSound()
                      onClicked: {
                        root.playLocalSound("select", false)
                        root.run("scan", {})
                      }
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
                      onEntered: root.playNavSound()
                      onClicked: {
                        root.playLocalSound("tab", false)
                        root.view = "store"
                      }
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
                id: libraryHero
                property bool compact: root.page !== "overview"
                Layout.fillWidth: true
                Layout.preferredHeight: compact ? Style.space(160) : Style.space(300)
                Behavior on Layout.preferredHeight { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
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
                    id: libraryCover
                    height: libraryHero.compact ? Style.space(108) : Style.space(225)
                    width: Math.round(height / 1.5)
                    Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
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
                    width: parent.width - libraryCover.width - Style.space(22)
                    spacing: Style.space(8)
                    Text {
                      text: root.current() && root.current().installing ? "\uf019  INSTALLING" : (root.current() && root.current().running ? "\uf111  NOW PLAYING" : "READY TO PLAY")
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
                  caption: root.current() && root.current().installing ? "INSTALLING…" : (root.current() && root.current().running ? "RESUME" : "PLAY")
                  glyph: root.current() && root.current().installing ? "\uf110" : "\uf04b"
                  enabled: !root.busy && !!root.current() && !root.current().installing
                  focused: root.view === "library" && root.focusZone === "actions" && root.libraryActionId() === "play"
                  onClicked: if (!root.current().installing) (root.current().running ? root.dismiss() : root.play(root.selectedId))
                }
                PlayButton {
                  caption: "QUIT"
                  glyph: "\uf00d"
                  primary: false
                  enabled: !root.busy && !!root.current() && root.current().running
                  focused: root.view === "library" && root.focusZone === "actions" && root.libraryActionId() === "quit"
                  onClicked: root.run("stop", { id: root.selectedId })
                }
                PlayButton {
                  visible: !!root.current() && root.current().running
                  caption: "FORCE CLOSE"
                  glyph: "\uf0e7"
                  primary: false
                  focused: root.view === "library" && root.focusZone === "actions" && root.libraryActionId() === "kill"
                  onClicked: root.run("kill", { id: root.selectedId })
                }
                Item { width: Style.space(6); height: 1 }
                Chip {
                  glyph: root.current() && root.current().fullscreen ? "\uf065" : "\uf2d0"
                  caption: root.current() && root.current().fullscreen ? "Fullscreen" : "Windowed"
                  focused: root.view === "library" && root.focusZone === "actions" && root.libraryActionId() === "fullscreen"
                  onClicked: root.update({ fullscreen: !(root.current() && root.current().fullscreen) })
                }
                Chip {
                  id: resChip
                  glyph: "\uf108"
                  caption: root.current() ? root.current().resolution : ""
                  hint: "\uf078"
                  focused: root.view === "library" && root.focusZone === "actions" && root.libraryActionId() === "res"
                  onClicked: root.resMenuOpen ? root.resMenuOpen = false : root.openResMenu(resChip)
                }
                Chip {
                  visible: root.gpus.length > 0
                  glyph: "\uf2db"
                  caption: root.current() ? root.gpuName(root.current().gpu) : ""
                  hint: root.gpus.length > 1 ? "\uf021" : ""
                  focused: root.view === "library" && root.focusZone === "actions" && root.libraryActionId() === "gpu"
                  onClicked: root.nextGpu()
                }
                Chip {
                  glyph: "\uf26c"
                  caption: root.current() ? root.monitorName(root.current().monitor) : "Kogan"
                  hint: "\uf021"
                  focused: root.view === "library" && root.focusZone === "actions" && root.libraryActionId() === "screen"
                  onClicked: root.nextMonitor()
                }
                Chip {
                  glyph: "\uf0f1"
                  caption: root.busy && root.pending === "doctor" ? "Checking…" : "Check & fix"
                  focused: root.view === "library" && root.focusZone === "actions" && root.libraryActionId() === "doctor"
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
                  focused: root.view === "library" && root.focusZone === "tabs" && root.page === "overview"
                  badge: root.current() && root.current().health && root.current().health.problems && root.current().health.problems.length ? "!" : ""
                  onClicked: root.page = "overview"
                }
                TabLabel {
                  caption: "Settings"
                  active: root.page === "settings"
                  focused: root.view === "library" && root.focusZone === "tabs" && root.page === "settings"
                  onClicked: root.page = "settings"
                }
                TabLabel {
                  caption: "Files"
                  active: root.page === "files"
                  focused: root.view === "library" && root.focusZone === "tabs" && root.page === "files"
                  badge: files.count > 0 && root.missingCount() > 0 ? String(root.missingCount()) : ""
                  onClicked: root.page = "files"
                }
                TabLabel {
                  caption: "Log"
                  active: root.page === "log"
                  focused: root.view === "library" && root.focusZone === "tabs" && root.page === "log"
                  onClicked: {
                    root.page = "log"
                    root.fetchLogs()
                  }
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
                    onEntered: root.playNavSound()
                    onClicked: {
                      root.playLocalSound("select", false)
                      root.run("move", { id: root.selectedId })
                    }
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
                    onEntered: root.playNavSound()
                    onClicked: {
                      root.playLocalSound("select", false)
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
                          model: overviewColumn.game && overviewColumn.game.about ? (Array.isArray(overviewColumn.game.about) ? overviewColumn.game.about.slice(0, 4) : [String(overviewColumn.game.about)]) : []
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
                          visible: !overviewColumn.game || !overviewColumn.game.about || (Array.isArray(overviewColumn.game.about) ? overviewColumn.game.about.length === 0 : String(overviewColumn.game.about).length === 0)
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
                              rows.push(["Display", (game.fullscreen ? "Fullscreen" : "Windowed") + " · " + game.resolution + " · " + root.monitorName(game.monitor)])
                              rows.push(["Files", root.missingCount() === 0 ? "All present" : root.missingCount() + " missing"])
                              if (game.editionLabel) rows.push(["Edition", game.editionLabel])
                              if (game.source) rows.push(["Source", game.source])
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
                            onEntered: root.playNavSound()
                            onClicked: {
                              root.playLocalSound("select", false)
                              root.lightbox = modelData
                            }
                          }
                        }
                      }
                    }

                    Text {
                      width: parent.width
                      visible: !!overviewColumn.game && !!overviewColumn.game.about && (Array.isArray(overviewColumn.game.about) ? overviewColumn.game.about.length > 0 : String(overviewColumn.game.about).length > 0)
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
                    SectionTitle { text: "Screen" }
                    GridLayout {
                      width: parent.width
                      columns: 2
                      columnSpacing: Style.space(6)
                      rowSpacing: Style.space(6)
                      Repeater {
                        model: root.monitorChoices()
                        Tag {
                          required property var modelData
                          caption: modelData.name
                          active: !!root.current() && String(root.current().monitor || "kogan") === modelData.id
                          onClicked: root.update({ monitor: modelData.id, dllOverrides: dllField.text })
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
                  spacing: Style.space(10)
                  Flow {
                    Layout.fillWidth: true
                    spacing: Style.space(8)
                    SelectPill {
                      caption: "Game output"
                      active: root.logKind === "launch"
                      onClicked: { root.logKind = "launch"; root.logLines = []; root.fetchLogs() }
                    }
                    SelectPill {
                      caption: "Proton"
                      active: root.logKind === "proton"
                      onClicked: { root.logKind = "proton"; root.logLines = []; root.fetchLogs() }
                    }
                    SelectPill {
                      caption: "Activity"
                      active: root.logKind === "activity"
                      onClicked: { root.logKind = "activity"; root.logLines = []; root.fetchLogs() }
                    }
                    Item { width: Style.space(10); height: 1 }
                    Row {
                      spacing: Style.space(8)
                      height: Style.space(32)
                      Switch {
                        anchors.verticalCenter: parent.verticalCenter
                        checked: root.logErrors
                        onToggled: { root.logErrors = !root.logErrors; root.fetchLogs() }
                      }
                      Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Problems only"
                        color: root.steamText
                        font.family: root.fontFamily
                        font.pixelSize: Style.font.bodySmall
                      }
                    }
                  }
                  Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: root.steamRadius
                    color: Util.alpha("#000000", 0.28)
                    border.width: 1
                    border.color: root.steamLine
                    clip: true
                    ListView {
                      id: logList
                      anchors.fill: parent
                      anchors.margins: Style.space(12)
                      clip: true
                      model: root.logLines
                      boundsBehavior: Flickable.StopAtBounds
                      delegate: Text {
                        required property var modelData
                        width: logList.width
                        text: String(modelData)
                        wrapMode: Text.WrapAnywhere
                        color: root.lineColor(String(modelData))
                        font.family: Style.font.family
                        font.pixelSize: Style.font.bodySmall
                        topPadding: 1
                        bottomPadding: 1
                      }
                    }
                    Text {
                      anchors.centerIn: parent
                      visible: root.logLines.length === 0
                      width: parent.width - Style.space(40)
                      horizontalAlignment: Text.AlignHCenter
                      wrapMode: Text.WordWrap
                      text: root.logErrors ? "No problems logged" : (root.logKind === "proton" ? "No Proton log yet. It is written while the game runs." : (root.logKind === "activity" ? "Nothing has happened with this game yet." : "No output yet. Press Play and it shows up here."))
                      color: root.steamMuted
                      font.family: root.fontFamily
                      font.pixelSize: Style.font.body
                    }
                  }
                  RowLayout {
                    Layout.fillWidth: true
                    spacing: Style.space(8)
                    Text {
                      Layout.fillWidth: true
                      text: root.logPath.replace(/^\/home\/[^/]+/, "~")
                      elide: Text.ElideMiddle
                      color: root.steamMuted
                      font.family: root.fontFamily
                      font.pixelSize: Style.font.caption
                    }
                    Chip {
                      glyph: "\uf0c5"
                      caption: "Copy"
                      onClicked: root.copyLogs()
                    }
                    Chip {
                      glyph: "\uf07c"
                      caption: "Open folder"
                      onClicked: root.run("open", { what: "logs" })
                    }
                    Chip {
                      glyph: "\uf1f8"
                      caption: "Clear"
                      visible: root.logKind !== "activity"
                      onClicked: {
                        root.run("log", { id: root.selectedId, clear: true })
                        root.logLines = []
                      }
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

          // ---------------------------------------------------------- settings
          Flickable {
            id: prefsView
            anchors.fill: parent
            visible: root.view === "settings"
            clip: true
            contentHeight: prefsColumn.implicitHeight + Style.space(60)
            boundsBehavior: Flickable.StopAtBounds
            Column {
              id: prefsColumn
              width: Math.min(prefsView.width - Style.space(60), Style.space(980))
              x: (prefsView.width - width) / 2
              y: Style.space(30)
              spacing: Style.space(18)

              Row {
                spacing: Style.space(16)
                Rectangle {
                  width: Style.space(58)
                  height: width
                  radius: Style.space(14)
                  color: root.steamCard
                  border.width: 1
                  border.color: root.steamLine
                  Text {
                    anchors.centerIn: parent
                    text: "\uf11b"
                    color: root.steamBlue
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.displayLarge
                  }
                }
                Column {
                  anchors.verticalCenter: parent.verticalCenter
                  spacing: Style.space(2)
                  Text {
                    text: "Settings"
                    color: root.steamText
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.displayLarge
                    font.bold: true
                  }
                  Text {
                    text: "Game Manager " + root.version + "   ·   Super + Ctrl + G opens it over any game"
                    color: root.steamMuted
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.bodySmall
                  }
                }
              }

              SettingCard {
                title: "While playing"
                glyph: "\uf04c"
                SettingRow {
                  title: "Pause the game when Game Manager opens"
                  description: "The game freezes while Game Manager is open and resumes when you close it. Time spent paused does not count as playtime."
                  Switch { checked: root.settings.pauseOnOpen !== false; onToggled: root.setSetting("pauseOnOpen", !checked) }
                }
                SettingRow {
                  title: "Notifications"
                  description: "Tell me when a download is ready to play, or when a game closes because of a problem."
                  Switch { checked: root.settings.notifications !== false; onToggled: root.setSetting("notifications", !checked) }
                }
              }

              SettingCard {
                title: "Sound"
                glyph: "\uf028"
                SettingRow {
                  title: "Sound effects"
                  description: "Play audio feedback when launching, pausing, resuming, or quitting a game."
                  Switch { checked: root.settings.soundEnabled !== false; onToggled: root.setSetting("soundEnabled", !checked) }
                }
                SettingRow {
                  title: "Sound style"
                  description: "Steam uses the official Steam Deck / Big Picture UI sound system; Chime uses synthesized tones."
                  Row {
                    spacing: Style.space(8)
                    SelectPill { caption: "Steam"; active: (root.settings.soundPack || "steam") !== "chime"; onClicked: root.setSetting("soundPack", "steam") }
                    SelectPill { caption: "Chime"; active: root.settings.soundPack === "chime"; onClicked: root.setSetting("soundPack", "chime") }
                  }
                }
                SettingRow {
                  title: "Volume"
                  description: "Playback level for Game Manager sound effects."
                  Row {
                    spacing: Style.space(8)
                    Repeater {
                      model: [0, 25, 50, 75, 100]
                      delegate: SelectPill {
                        required property int modelData
                        caption: modelData + "%"
                        active: (root.settings.soundVolume !== undefined ? Number(root.settings.soundVolume) : 80) === modelData
                        onClicked: root.setSetting("soundVolume", modelData)
                      }
                    }
                  }
                }
                SettingRow {
                  title: "On Play"
                  description: "Play a sound when starting a game."
                  Row {
                    spacing: Style.space(10)
                    Chip { caption: "Test"; glyph: "\uf04b"; onClicked: root.testSound("play") }
                    Switch { checked: root.settings.soundPlay !== false; onToggled: root.setSetting("soundPlay", !checked) }
                  }
                }
                SettingRow {
                  title: "On Pause"
                  description: "Play a sound when pausing a game."
                  Row {
                    spacing: Style.space(10)
                    Chip { caption: "Test"; glyph: "\uf04c"; onClicked: root.testSound("pause") }
                    Switch { checked: root.settings.soundPause !== false; onToggled: root.setSetting("soundPause", !checked) }
                  }
                }
                SettingRow {
                  title: "On Resume"
                  description: "Play a sound when resuming a game."
                  Row {
                    spacing: Style.space(10)
                    Chip { caption: "Test"; glyph: "\uf04b"; onClicked: root.testSound("resume") }
                    Switch { checked: root.settings.soundResume !== false; onToggled: root.setSetting("soundResume", !checked) }
                  }
                }
                SettingRow {
                  title: "On Quit"
                  description: "Play a sound when closing or force-closing a game."
                  Row {
                    spacing: Style.space(10)
                    Chip { caption: "Test"; glyph: "\uf04d"; onClicked: root.testSound("quit") }
                    Switch { checked: root.settings.soundQuit !== false; onToggled: root.setSetting("soundQuit", !checked) }
                  }
                }
                SettingRow {
                  title: "On Open"
                  description: "Play a sound when opening Game Manager."
                  Row {
                    spacing: Style.space(10)
                    Chip { caption: "Test"; glyph: "\uf04b"; onClicked: root.testSound("open") }
                    Switch { checked: root.settings.soundOpen !== false; onToggled: root.setSetting("soundOpen", !checked) }
                  }
                }
                SettingRow {
                  title: "On Close"
                  description: "Play a sound when dismissing Game Manager."
                  Row {
                    spacing: Style.space(10)
                    Chip { caption: "Test"; glyph: "\uf00d"; onClicked: root.testSound("close") }
                    Switch { checked: root.settings.soundClose !== false; onToggled: root.setSetting("soundClose", !checked) }
                  }
                }
                SettingRow {
                  title: "On Hover / Navigate"
                  description: "Play a tactile selection tick when hovering games or using arrow keys."
                  Row {
                    spacing: Style.space(10)
                    Chip { caption: "Test"; glyph: "\uf061"; onClicked: root.testSound("nav") }
                    Switch { checked: root.settings.soundNav !== false; onToggled: root.setSetting("soundNav", !checked) }
                  }
                }
                SettingRow {
                  title: "On Triggers / Tabs / Toggles"
                  description: "Play Steam activation, tab transition, and switch sounds on clicks."
                  Row {
                    spacing: Style.space(10)
                    Chip { caption: "Test"; glyph: "\uf00c"; onClicked: root.testSound("select") }
                    Switch { checked: root.settings.soundTrigger !== false; onToggled: root.setSetting("soundTrigger", !checked) }
                  }
                }
              }

              SettingCard {
                title: "New games"
                glyph: "\uf108"
                SettingRow {
                  title: "Display"
                  description: "Fullscreen scales the game over the whole monitor."
                  Row {
                    spacing: Style.space(8)
                    SelectPill { caption: "Windowed"; active: !root.settings.defaultFullscreen; onClicked: root.setSetting("defaultFullscreen", false) }
                    SelectPill { caption: "Fullscreen"; active: !!root.settings.defaultFullscreen; onClicked: root.setSetting("defaultFullscreen", true) }
                  }
                }
                Text {
                  text: "Resolution"
                  color: root.steamText
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.body
                  font.bold: true
                  topPadding: Style.space(8)
                  bottomPadding: Style.space(8)
                }
                Flow {
                  width: parent.width
                  spacing: Style.space(8)
                  bottomPadding: Style.space(10)
                  Repeater {
                    model: root.resolutions
                    delegate: SelectPill {
                      required property var modelData
                      caption: String(modelData)
                      active: root.settings.defaultResolution === modelData
                      onClicked: root.setSetting("defaultResolution", String(modelData))
                    }
                  }
                }
                SettingRow {
                  title: "Graphics card"
                  description: "Automatic picks the dedicated GPU when there is one."
                  Row {
                    spacing: Style.space(8)
                    SelectPill { caption: "Automatic"; active: (root.settings.defaultGpu || "auto") === "auto"; onClicked: root.setSetting("defaultGpu", "auto") }
                    Repeater {
                      model: root.gpus
                      delegate: SelectPill {
                        required property var modelData
                        caption: modelData.name
                        active: root.settings.defaultGpu === modelData.id
                        onClicked: root.setSetting("defaultGpu", modelData.id)
                      }
                    }
                  }
                }
                SettingRow {
                  title: "Default screen"
                  description: "Which display games open on by default."
                  Flow {
                    width: Style.space(420)
                    spacing: Style.space(8)
                    Repeater {
                      model: root.monitorChoices()
                      delegate: SelectPill {
                        required property var modelData
                        caption: modelData.name
                        active: (root.settings.defaultMonitor || "kogan") === modelData.id
                        onClicked: root.setSetting("defaultMonitor", modelData.id)
                      }
                    }
                  }
                }
              }

              SettingCard {
                title: "Compatibility"
                glyph: "\uf0ad"
                SettingRow {
                  title: "Fix problems automatically"
                  description: "After an install, or when a game closes right after it starts, add the DirectX files it needs and switch renderer if Vulkan failed."
                  Switch { checked: root.settings.autoFix !== false; onToggled: root.setSetting("autoFix", !checked) }
                }
                Text {
                  text: "Proton version"
                  color: root.steamText
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.body
                  font.bold: true
                  topPadding: Style.space(8)
                  bottomPadding: Style.space(8)
                }
                Flow {
                  width: parent.width
                  spacing: Style.space(8)
                  bottomPadding: Style.space(12)
                  SelectPill { caption: "Automatic"; active: (root.settings.proton || "auto") === "auto"; onClicked: root.setSetting("proton", "auto") }
                  Repeater {
                    model: root.protonVersions
                    delegate: SelectPill {
                      required property var modelData
                      caption: String(modelData)
                      active: root.settings.proton === modelData
                      onClicked: root.setSetting("proton", String(modelData))
                    }
                  }
                }
                Repeater {
                  model: [
                    { name: "Steam", ok: root.setup.steam !== false, what: "steam", fix: "Set up Steam" },
                    { name: "Proton", ok: root.setup.proton !== false, what: "proton", fix: "Install Proton" }
                  ].concat(root.gpus.map(function(gpu) {
                    var lib32 = root.setup.lib32 || {}
                    return { name: "32-bit driver for " + gpu.name, ok: lib32[gpu.id] !== false, what: "drivers", fix: "Install drivers" }
                  }))
                  delegate: SettingRow {
                    required property var modelData
                    title: (modelData.ok ? "\uf00c  " : "\uf071  ") + modelData.name
                    description: modelData.ok ? "Installed" : "Missing. Old games need this to start."
                    Chip {
                      visible: !modelData.ok
                      glyph: "\uf019"
                      caption: modelData.fix
                      onClicked: root.run("setup", { what: modelData.what })
                    }
                  }
                }
              }

              SettingCard {
                title: "Storage"
                glyph: "\uf07b"
                SettingRow {
                  title: "Games folder"
                  description: root.gamesDir.replace(/^\/home\/[^/]+/, "~")
                  Chip { glyph: "\uf07c"; caption: "Open"; onClicked: root.run("open", { what: "games" }) }
                }
                SettingRow {
                  title: "Delete downloads after installing"
                  description: "Keeps only the installed game. Turn off to keep the archive in ~/Games/.downloads."
                  Switch { checked: root.settings.deleteArchives !== false; onToggled: root.setSetting("deleteArchives", !checked) }
                }
                SettingRow {
                  title: "Logs"
                  description: "Game output, Proton logs and the activity log."
                  Chip { glyph: "\uf07c"; caption: "Open"; onClicked: root.run("open", { what: "logs" }) }
                }
              }

              SettingCard {
                title: "Activity"
                glyph: "\uf1da"
                SettingRow {
                  title: "Everything Game Manager did"
                  description: "Launches, installs, fixes, pauses and crashes, newest first."
                  Row {
                    spacing: Style.space(8)
                    Text {
                      anchors.verticalCenter: parent.verticalCenter
                      text: "Problems only"
                      color: root.steamMuted
                      font.family: root.fontFamily
                      font.pixelSize: Style.font.bodySmall
                    }
                    Switch { checked: root.activityErrors; onToggled: root.activityErrors = !root.activityErrors }
                  }
                }
                Rectangle {
                  width: parent.width
                  height: Math.min(Style.space(360), activityList.contentHeight + Style.space(20))
                  radius: root.steamRadius
                  color: Util.alpha("#000000", 0.22)
                  clip: true
                  ListView {
                    id: activityList
                    anchors.fill: parent
                    anchors.margins: Style.space(10)
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: root.activity.filter(function(row) { return !root.activityErrors || row.level === "warn" || row.level === "error" }).slice().reverse()
                    delegate: Row {
                      required property var modelData
                      width: activityList.width
                      spacing: Style.space(12)
                      topPadding: Style.space(3)
                      bottomPadding: Style.space(3)
                      Text {
                        width: Style.space(96)
                        text: root.when(modelData.t)
                        color: root.steamMuted
                        font.family: Style.font.family
                        font.pixelSize: Style.font.caption
                      }
                      Rectangle {
                        width: Style.space(8)
                        height: width
                        radius: width / 2
                        anchors.verticalCenter: parent.verticalCenter
                        color: modelData.level === "error" ? root.steamUrgent : (modelData.level === "warn" ? Qt.lighter(root.steamBlue, 1.3) : root.steamBlue)
                      }
                      Text {
                        width: parent.width - Style.space(140)
                        text: modelData.message
                        wrapMode: Text.WordWrap
                        color: modelData.level === "error" ? root.steamUrgent : root.steamText
                        font.family: root.fontFamily
                        font.pixelSize: Style.font.bodySmall
                      }
                    }
                    Text {
                      anchors.centerIn: parent
                      visible: activityList.count === 0
                      text: root.activityErrors ? "No problems so far" : "Nothing yet"
                      color: root.steamMuted
                      font.family: root.fontFamily
                      font.pixelSize: Style.font.body
                    }
                  }
                }
              }

              SettingCard {
                title: "About"
                glyph: "\uf05a"
                SettingRow {
                  title: "Game Manager " + root.version
                  description: "Store, library and one-click install for Windows games on Omarchy. Games in the store are highly compressed editions."
                  Row {
                    spacing: Style.space(8)
                    Chip { glyph: "\uf004"; caption: "Donate"; onClicked: Qt.openUrlExternally("https://ko-fi.com/devshubh") }
                    Chip { glyph: "\uf09b"; caption: "GitHub"; onClicked: Qt.openUrlExternally("https://github.com/shubharthaksangharsha/game-manager") }
                  }
                }
                SettingRow {
                  title: "Keyboard"
                  description: "Super + Ctrl + G open or close   ·   Type anywhere to search   ·   Tab / Shift+Tab switch focus   ·   Ctrl+Tab / Alt+1..5 switch pages   ·   Arrows navigate, Enter plays/opens   ·   Esc back"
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
                  text: "Sources"
                }
                Column {
                  Layout.fillWidth: true
                  Repeater {
                    model: [{ id: "", name: "All sources" }].concat(root.storeSources)
                    Rectangle {
                      required property var modelData
                      width: parent ? parent.width : 0
                      height: Style.space(32)
                      color: root.storeSource === modelData.id ? root.steamSelected : (srcMouse.containsMouse ? root.steamHover : "transparent")
                      Rectangle {
                        width: 3
                        height: parent.height
                        color: root.storeSource === modelData.id ? root.steamBlue : "transparent"
                      }
                      Text {
                        anchors.verticalCenter: parent.verticalCenter
                        x: Style.space(18)
                        text: modelData.name
                        color: root.storeSource === modelData.id ? root.steamText : root.steamMuted
                        font.family: root.fontFamily
                        font.pixelSize: Style.font.bodySmall
                        font.bold: root.storeSource === modelData.id
                      }
                      MouseArea {
                        id: srcMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: root.playNavSound()
                        onClicked: {
                          root.playLocalSound("select", false)
                          root.storeSource = modelData.id
                          root.storeIndex = 0
                          root.refreshStore(false)
                          storeGrid.positionViewAtBeginning()
                        }
                      }
                    }
                  }
                }
                SectionTitle {
                  Layout.leftMargin: Style.space(18)
                  Layout.topMargin: Style.space(14)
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
                          onEntered: root.playNavSound()
                          onClicked: {
                            root.playLocalSound("select", false)
                            root.storeGenre = modelData
                            root.storeIndex = 0
                            root.refreshStore(false)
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
                      return "Highly compressed editions"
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
                      onEntered: root.playNavSound()
                      onClicked: {
                        root.playLocalSound("select", false)
                        root.run("store_sync", {})
                      }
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
                  onEscaped: {
                    if (text !== "") { text = ""; root.storeQuery = ""; root.refreshStore(false) }
                    else keyCatcher.forceActiveFocus()
                  }
                  onDownPressed: {
                    keyCatcher.forceActiveFocus()
                    root.focusZone = "content"
                    if (storeItems.count > 0 && root.storeIndex < 0) root.storeIndex = 0
                  }
                  onUpPressed: {
                    keyCatcher.forceActiveFocus()
                    root.focusZone = "nav"
                  }
                  onAccepted: {
                    keyCatcher.forceActiveFocus()
                    root.focusZone = "content"
                    if (storeItems.count > 0 && root.storeIndex < 0) root.storeIndex = 0
                    root.refreshStore(false)
                  }
                  onTabPressed: function(backwards) { keyCatcher.forceActiveFocus(); root.cycleFocus(backwards) }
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
                  if (atYEnd && storeItems.count < root.storeTotal && !storeProc.running) {
                    root.refreshStore(true)
                  }
                }
                delegate: Item {
                  required property int index
                  required property string slug
                  required property string title
                  required property string cover
                  required property string year
                  required property string size
                  required property string installed
                  required property string job
                  required property real progress
                  required property bool purchase
                  required property real semanticScore
                  required property string edition
                  width: storeGrid.cellWidth
                  height: storeGrid.cellHeight
                  CoverTile {
                    width: parent.width - Style.space(18)
                    y: Style.space(6)
                    label: parent.title
                    tag: parent.edition
                    art: parent.cover
                    selected: root.storeSelected === parent.slug || (root.view === "store" && root.focusZone === "content" && root.storeIndex === parent.index)
                    subtitle: [parent.year, parent.purchase ? "Still sold" : parent.size].filter(function(part) { return part !== "" }).join("  ·  ")
                    badge: parent.installed !== "" ? "INSTALLED" : (parent.job === "downloading" || parent.job === "installing" ? Math.round(parent.progress * 100) + "%" : "")
                    progress: parent.job === "downloading" || parent.job === "installing" ? parent.progress : -1
                    onClicked: {
                      root.storeIndex = parent.index
                      root.openStoreGame(parent.slug)
                    }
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
                        onEntered: root.playNavSound()
                        onClicked: {
                          root.playLocalSound("select", false)
                          root.storeSelected = ""
                        }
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
                  Row {
                    x: Style.space(20)
                    spacing: Style.space(8)
                    visible: !!storeDetailColumn.game && (!!storeDetailColumn.game.editionLabel || !!storeDetailColumn.game.source)
                    Rectangle {
                      visible: !!storeDetailColumn.game && !!storeDetailColumn.game.editionLabel
                      width: editionRow.implicitWidth + Style.space(18)
                      height: Style.space(26)
                      radius: Style.space(6)
                      color: Util.alpha(root.steamBlue, 0.14)
                      border.width: 1
                      border.color: Util.alpha(root.steamBlue, 0.6)
                      Row {
                        id: editionRow
                        anchors.centerIn: parent
                        spacing: Style.space(6)
                        Text {
                          text: "\uf1c6"
                          color: root.steamBlue
                          font.family: root.fontFamily
                          font.pixelSize: Style.font.caption
                          anchors.verticalCenter: parent.verticalCenter
                        }
                        Text {
                          text: storeDetailColumn.game ? String(storeDetailColumn.game.editionLabel || "").toUpperCase() : ""
                          color: root.steamBlue
                          font.family: root.fontFamily
                          font.pixelSize: Style.font.caption
                          font.bold: true
                          font.letterSpacing: 0.8
                          anchors.verticalCenter: parent.verticalCenter
                        }
                      }
                    }
                    Rectangle {
                      visible: !!storeDetailColumn.game && !!storeDetailColumn.game.source
                      width: sourceBadgeText.implicitWidth + Style.space(18)
                      height: Style.space(26)
                      radius: Style.space(6)
                      color: root.steamCard
                      border.width: 1
                      border.color: root.steamLine
                      Text {
                        id: sourceBadgeText
                        anchors.centerIn: parent
                        text: storeDetailColumn.game ? ("SOURCE · " + String(storeDetailColumn.game.source || "").toUpperCase()) : ""
                        color: root.steamText
                        font.family: root.fontFamily
                        font.pixelSize: Style.font.caption
                        font.bold: true
                        font.letterSpacing: 0.8
                      }
                    }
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
                      focused: root.view === "store" && root.focusZone === "detail"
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
                      property var job: storeDetailColumn.job
                      property bool working: !!job && job.state !== "done" && job.state !== "error" && job.state !== "cancelled"
                      visible: storeDetailColumn.owned !== "" && !working
                      focused: root.view === "store" && root.focusZone === "detail"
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
                              onEntered: root.playNavSound()
                              onClicked: {
                                root.playLocalSound("select", false)
                                root.run("cancel", { slug: root.storeSelected })
                              }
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
                          onEntered: root.playNavSound()
                          onClicked: {
                            root.playLocalSound("select", false)
                            root.storePick = modelData.name
                          }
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
                            onEntered: root.playNavSound()
                            onClicked: {
                              root.playLocalSound("select", false)
                              root.lightbox = modelData
                            }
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
                        onEntered: root.playNavSound()
                        onClicked: {
                          root.playLocalSound("select", false)
                          root.run("cancel", { slug: slug, forget: true })
                        }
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
              required property int index
              required property string modelData
              width: resColumn.width
              height: Style.space(32)
              radius: root.steamRadius + 2
              property bool chosen: !!root.current() && root.current().resolution === modelData
              property bool highlighted: root.resMenuIndex === index
              color: chosen ? root.steamSelected : ((resMouse.containsMouse || highlighted) ? root.steamHover : "transparent")
              border.width: highlighted ? 1 : 0
              border.color: root.steamBlue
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
                onEntered: root.playNavSound()
                onClicked: {
                  root.playLocalSound("select", false)
                  root.resMenuOpen = false
                  root.update({ resolution: modelData })
                }
              }
            }
          }
        }
      }

      // -------------------------------------------------------------- Floating Apsara Robot + Transcript Above + Mute
      Column {
        id: apsaraFloating
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: Style.space(22)
        anchors.bottomMargin: Style.space(18)
        spacing: Style.space(8)
        z: 50

        // Input Transcription / Activity Pill going UP above the robot
        Rectangle {
          visible: root.apsaraVoiceActive && (root.apsaraActivity !== "" || root.apsaraTranscript !== "")
          anchors.right: parent.right
          width: Math.min(Style.space(320), chipRowApsara.implicitWidth + Style.space(24))
          height: Math.max(Style.space(32), trText.implicitHeight + Style.space(14))
          radius: Style.space(14)
          color: Util.alpha(root.steamBg, 0.94)
          border.width: 1
          border.color: root.apsaraVoiceState === "thinking" ? root.steamBlue : root.steamLine
          Row {
            id: chipRowApsara
            anchors.centerIn: parent
            spacing: Style.space(8)
            Rectangle {
              width: 7; height: 7; radius: 4
              anchors.verticalCenter: parent.verticalCenter
              color: root.apsaraVoiceState === "thinking" ? "#F59E0B" : (root.apsaraMuted ? root.steamUrgent : "#10B981")
              SequentialAnimation on opacity {
                loops: Animation.Infinite
                running: root.apsaraVoiceState === "thinking" || root.apsaraVoiceState === "listening"
                NumberAnimation { to: 0.35; duration: 400 }
                NumberAnimation { to: 1.0; duration: 400 }
              }
            }
            Text {
              id: trText
              text: root.apsaraActivity !== "" ? root.apsaraActivity : root.apsaraTranscript
              color: root.steamText
              font.family: root.fontFamily
              font.pixelSize: Style.font.caption
              wrapMode: Text.Wrap
              maximumLineCount: 2
              elide: Text.ElideLeft
              width: Math.min(implicitWidth, Style.space(270))
            }
          }
        }

        Row {
          anchors.right: parent.right
          spacing: Style.space(10)

          // Mute / Unmute Pill (when connected)
          Chip {
            visible: root.apsaraVoiceActive
            anchors.verticalCenter: parent.verticalCenter
            caption: root.apsaraMuted ? "Unmute" : "Mute"
            glyph: root.apsaraMuted ? "\uf131" : "\uf130"
            onClicked: root.toggleApsaraMute()
          }

          // Floating Light-Mode Apsara Robot
          Item {
            width: 72
            height: 82
            scale: apsaraFloatMouse.pressed ? 0.92 : (apsaraFloatMouse.containsMouse || root.apsaraVoiceActive ? 1.08 : 1.0)
            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }

            ApsaraRobot {
              anchors.centerIn: parent
              scaleFactor: 1.0
              state: root.apsaraBusy ? "thinking" : (root.apsaraVoiceActive ? root.apsaraVoiceState : "idle")
              waving: apsaraFloatMouse.containsMouse && !root.apsaraVoiceActive
              bubbleText: root.apsaraVoiceActive
                ? (root.apsaraMuted ? "SHH · MUTED" : (root.apsaraVoiceState === "connecting" ? "CONNECTING" : root.apsaraVoiceState.toUpperCase()))
                : (apsaraFloatMouse.containsMouse ? "TALK TO APSARA" : "")
            }
            MouseArea {
              id: apsaraFloatMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onEntered: root.playNavSound()
              onClicked: root.toggleApsaraVoice()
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

  PanelWindow {
    id: toastPanel
    visible: root.toastReveal > 0
    anchors.top: true
    implicitWidth: Style.space(520)
    implicitHeight: Style.space(128)
    color: "transparent"
    WlrLayershell.namespace: "game-manager-toast"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    mask: Region {}

    Rectangle {
      id: toastCard
      anchors.horizontalCenter: parent.horizontalCenter
      y: Style.space(22) - (1 - root.toastReveal) * Style.space(46)
      opacity: Math.max(0, Math.min(1, root.toastReveal))
      scale: 0.92 + 0.08 * root.toastReveal
      width: Math.min(parent.width - Style.space(20), Math.max(Style.space(320), toastRow.implicitWidth + Style.space(40)))
      height: Style.space(76)
      radius: height / 2
      color: Util.alpha(root.steamBg, 0.96)
      border.width: 2
      border.color: root.toastUrgent ? root.steamUrgent : root.steamBlue
      Row {
        id: toastRow
        anchors.verticalCenter: parent.verticalCenter
        x: Style.space(14)
        spacing: Style.space(14)
        Rectangle {
          width: Style.space(48)
          height: width
          radius: width / 2
          color: root.toastUrgent ? root.steamUrgent : root.steamBlue
          clip: true
          anchors.verticalCenter: parent.verticalCenter
          Image {
            anchors.fill: parent
            visible: root.toastCover !== ""
            source: root.toastCover !== "" ? root.img(root.toastCover) : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
          }
          Text {
            visible: root.toastCover === ""
            anchors.centerIn: parent
            text: root.toastGlyph
            color: root.steamOnAccent
            font.family: root.fontFamily
            font.pixelSize: Style.font.title
          }
        }
        Column {
          anchors.verticalCenter: parent.verticalCenter
          spacing: 2
          Text {
            visible: root.toastTag !== ""
            text: root.toastTag
            color: root.toastUrgent ? root.steamUrgent : root.steamBlue
            font.family: root.fontFamily
            font.pixelSize: Style.font.caption
            font.bold: true
            font.letterSpacing: 1.4
          }
          Text {
            text: root.toastTitle
            color: root.steamText
            font.family: root.fontFamily
            font.pixelSize: Style.font.subtitle
            font.bold: true
            elide: Text.ElideRight
            width: Math.min(implicitWidth, Style.space(380))
          }
          Text {
            visible: root.toastText !== ""
            text: root.toastText
            color: root.steamMuted
            font.family: root.fontFamily
            font.pixelSize: Style.font.bodySmall
            elide: Text.ElideRight
            width: Math.min(implicitWidth, Style.space(380))
          }
        }
      }
    }
  }
}
