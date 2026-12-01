import QtQuick
import qs.Commons

// A themed window frame used by the tiled GUI preview. Every colour is
// animated so switching themes cross-fades the whole set instead of snapping.
Rectangle {
  id: frame

  property string windowTitle: ""
  property var palette: ({})
  readonly property int chromeHeight: 24

  function c(key, fallback) {
    var value = palette && palette[key]
    return value ? value : fallback
  }

  readonly property color bg: c("background", "#1e1e2e")
  readonly property color darker: c("darker_background", "#101019")
  readonly property color lighter: c("lighter_background", "#313244")
  readonly property color fg: c("foreground", "#cdd6f4")
  readonly property color muted: c("muted", "#585b70")
  readonly property color darkFg: c("dark_foreground", "#6c7086")
  readonly property color accent: c("accent", "#89b4fa")
  readonly property color red: c("red", "#f38ba8")
  readonly property color green: c("green", "#a6e3a1")
  readonly property color yellow: c("yellow", "#f9e2af")
  readonly property color blue: c("blue", "#89b4fa")
  readonly property color magenta: c("magenta", "#f5c2e7")
  readonly property color cyan: c("cyan", "#94e2d5")
  readonly property color orange: c("orange", "#f6b6ab")
  readonly property color selection: c("selection", "#45475a")

  radius: 7
  color: darker
  border.color: lighter
  border.width: 1
  clip: true

  Behavior on color {
    ColorAnimation { duration: Style.duration(240) }
  }
  Behavior on border.color {
    ColorAnimation { duration: Style.duration(240) }
  }

  Rectangle {
    id: titleBar
    anchors.top: parent.top
    anchors.left: parent.left
    anchors.right: parent.right
    height: chromeHeight
    color: frame.bg

    Behavior on color {
      ColorAnimation { duration: Style.duration(240) }
    }

    Row {
      anchors.left: parent.left
      anchors.leftMargin: 8
      anchors.verticalCenter: parent.verticalCenter
      spacing: 5

      Rectangle { width: 7; height: 7; radius: 3.5; color: frame.red
        Behavior on color { ColorAnimation { duration: Style.duration(240) } } }
      Rectangle { width: 7; height: 7; radius: 3.5; color: frame.yellow
        Behavior on color { ColorAnimation { duration: Style.duration(240) } } }
      Rectangle { width: 7; height: 7; radius: 3.5; color: frame.green
        Behavior on color { ColorAnimation { duration: Style.duration(240) } } }
    }

    Text {
      textFormat: Text.PlainText
      anchors.centerIn: parent
      text: frame.windowTitle
      color: frame.darkFg
      font.pixelSize: Style.font.caption
      font.family: Style.font.family
      Behavior on color { ColorAnimation { duration: Style.duration(240) } }
    }
  }
}
