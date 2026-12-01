import QtQuick
import qs.Commons

// Four tiled GUI preview applications — terminal, Neovim, file manager and browser —
// painted with the selected theme's real colour palette. Always all four are
// present, independent of whatever a shipped preview image happens to show.
Item {
  id: root

  property var palette: ({})
  property string themeName: ""
  // Only animate while actually on screen; an idle cursor timer must not keep
  // the shell repainting after the overlay closes.
  property bool active: false

  readonly property int gap: 8
  readonly property real tileWidth: (width - gap) / 2
  readonly property real tileHeight: (height - gap) / 2

  // Each tile settles in a beat after the one before it when the palette
  // changes, so a theme switch reads as a short, deliberate reveal.
  onPaletteChanged: {
    if (!active) return
    terminalAnim.restart()
    nvimAnim.restart()
    filesAnim.restart()
    browserAnim.restart()
  }

  SequentialAnimation {
    id: terminalAnim
    PauseAnimation { duration: Style.duration(0) }
    ParallelAnimation {
      NumberAnimation { target: terminal; property: "scale"; from: 0.97; to: 1
        duration: Style.duration(220); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut }
      NumberAnimation { target: terminal; property: "opacity"; from: 0.55; to: 1
        duration: Style.duration(200); easing.type: Easing.OutCubic }
    }
  }

  SequentialAnimation {
    id: nvimAnim
    PauseAnimation { duration: Style.duration(60) }
    ParallelAnimation {
      NumberAnimation { target: nvim; property: "scale"; from: 0.97; to: 1
        duration: Style.duration(220); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut }
      NumberAnimation { target: nvim; property: "opacity"; from: 0.55; to: 1
        duration: Style.duration(200); easing.type: Easing.OutCubic }
    }
  }

  SequentialAnimation {
    id: filesAnim
    PauseAnimation { duration: Style.duration(120) }
    ParallelAnimation {
      NumberAnimation { target: files; property: "scale"; from: 0.97; to: 1
        duration: Style.duration(220); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut }
      NumberAnimation { target: files; property: "opacity"; from: 0.55; to: 1
        duration: Style.duration(200); easing.type: Easing.OutCubic }
    }
  }

  SequentialAnimation {
    id: browserAnim
    PauseAnimation { duration: Style.duration(180) }
    ParallelAnimation {
      NumberAnimation { target: browser; property: "scale"; from: 0.97; to: 1
        duration: Style.duration(220); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut }
      NumberAnimation { target: browser; property: "opacity"; from: 0.55; to: 1
        duration: Style.duration(200); easing.type: Easing.OutCubic }
    }
  }

  GuiPreviewWindow {
    id: terminal
    windowTitle: "terminal — ~"
    palette: root.palette
    anchors.left: parent.left
    anchors.top: parent.top
    width: root.tileWidth
    height: root.tileHeight

    Column {
      anchors.fill: parent
      anchors.leftMargin: 10
      anchors.rightMargin: 8
      anchors.topMargin: terminal.chromeHeight + 8
      anchors.bottomMargin: 8
      spacing: 5
      clip: true

      Text {
        textFormat: Text.PlainText
        font.family: Style.font.family
        font.pixelSize: Style.font.caption
        color: terminal.accent
        text: "❯ omarchy theme list"
      }
      Text {
        textFormat: Text.PlainText
        font.family: Style.font.family
        font.pixelSize: Style.font.caption
        color: terminal.fg
        text: "  " + root.themeName + "   (current)"
      }
      Text {
        textFormat: Text.PlainText
        font.family: Style.font.family
        font.pixelSize: Style.font.caption
        color: terminal.fg
        text: "  catppuccin"
      }
      Text {
        textFormat: Text.PlainText
        font.family: Style.font.family
        font.pixelSize: Style.font.caption
        color: terminal.fg
        text: "  tokyo-night"
      }
      Text {
        textFormat: Text.PlainText
        font.family: Style.font.family
        font.pixelSize: Style.font.caption
        color: terminal.green
        text: "❯ echo $XDG_CURRENT_DESKTOP"
      }
      Text {
        textFormat: Text.PlainText
        font.family: Style.font.family
        font.pixelSize: Style.font.caption
        color: terminal.yellow
        text: "  Hyprland"
      }

      Rectangle {
        width: 7
        height: 13
        color: terminal.accent
        opacity: 1
        NumberAnimation on opacity {
          from: 1
          to: 0.15
          duration: Style.duration(700)
          loops: Animation.Infinite
          easing.type: Easing.InOutQuad
          running: active && Style.duration(700) > 0
        }
      }
    }
  }

  GuiPreviewWindow {
    id: nvim
    windowTitle: "nvim — init.lua"
    palette: root.palette
    anchors.right: parent.right
    anchors.top: parent.top
    width: root.tileWidth
    height: root.tileHeight

    Column {
      anchors.fill: parent
      anchors.leftMargin: 8
      anchors.rightMargin: 6
      anchors.topMargin: nvim.chromeHeight + 6
      anchors.bottomMargin: 6
      spacing: 3
      clip: true

      Repeater {
        model: [
          [1, "local M = {}", "muted"],
          [2, "", "fg"],
          [3, "function M.setup(opts)", "blue"],
          [4, "  vim.opt.number = true", "green"],
          [5, "  vim.opt.termguicolors", "green"],
          [6, "  return M", "magenta"],
          [7, "end", "blue"],
          [8, "", "fg"],
          [9, "return M", "cyan"]
        ]

        delegate: Row {
          spacing: 8

          Text {
            textFormat: Text.PlainText
            width: 16
            horizontalAlignment: Text.AlignRight
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
            color: nvim.muted
            text: modelData[0]
          }
          Text {
            textFormat: Text.PlainText
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
            color: nvim[modelData[2]]
            text: modelData[1]
          }
        }
      }

      Rectangle {
        width: parent.width
        height: 1
        color: nvim.lighter
      }
      Text {
        textFormat: Text.PlainText
        font.family: Style.font.family
        font.pixelSize: Style.font.caption
        color: nvim.accent
        text: "  markdown   init.lua   1:9   UTF-8"
      }
    }
  }

  GuiPreviewWindow {
    id: files
    windowTitle: "file manager — Home"
    palette: root.palette
    anchors.left: parent.left
    anchors.bottom: parent.bottom
    width: root.tileWidth
    height: root.tileHeight

    Row {
      anchors.fill: parent
      anchors.leftMargin: 6
      anchors.rightMargin: 6
      anchors.topMargin: files.chromeHeight + 6
      anchors.bottomMargin: 6
      spacing: 8
      clip: true

      Rectangle {
        width: 86
        height: parent.height
        radius: 4
        color: files.bg

        Column {
          anchors.fill: parent
          anchors.margins: 6
          spacing: 6

          Repeater {
            model: ["Home", "Documents", "Downloads", "Pictures", "Projects"]
            delegate: Rectangle {
              width: parent.width
              height: 20
              radius: 3
              color: index === 0 ? files.selection : "transparent"
              Text {
                textFormat: Text.PlainText
                anchors.left: parent.left
                anchors.leftMargin: 6
                anchors.verticalCenter: parent.verticalCenter
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
                color: index === 0 ? files.accent : files.darkFg
                text: modelData
              }
            }
          }
        }
      }

      Grid {
        columns: 3
        rows: 2
        spacing: 8

        Repeater {
          model: [
            ["~/.config", "folder"],
            ["Pictures", "folder"],
            ["README.md", "file"],
            ["notes.txt", "file"],
            ["Music", "folder"],
            ["shell.nix", "file"]
          ]

          delegate: Item {
            width: 62
            height: 52

            Rectangle {
              anchors.horizontalCenter: parent.horizontalCenter
              anchors.top: parent.top
              width: 34
              height: 26
              radius: 3
              color: modelData[1] === "folder" ? files.blue : files.lighter
              Rectangle {
                anchors.centerIn: parent
                width: 20
                height: 2
                radius: 1
                color: files.bg
                opacity: 0.45
              }
            }
            Text {
              textFormat: Text.PlainText
              anchors.horizontalCenter: parent.horizontalCenter
              anchors.bottom: parent.bottom
              font.family: Style.font.family
              font.pixelSize: 9
              color: files.fg
              text: modelData[0]
              elide: Text.ElideRight
              width: 62
              horizontalAlignment: Text.AlignHCenter
            }
          }
        }
      }
    }
  }

  GuiPreviewWindow {
    id: browser
    windowTitle: "browser — omarchy.org"
    palette: root.palette
    anchors.right: parent.right
    anchors.bottom: parent.bottom
    width: root.tileWidth
    height: root.tileHeight

    Column {
      anchors.fill: parent
      anchors.leftMargin: 8
      anchors.rightMargin: 8
      anchors.topMargin: browser.chromeHeight + 6
      anchors.bottomMargin: 8
      spacing: 6
      clip: true

      Rectangle {
        width: parent.width
        height: 18
        radius: 3
        color: browser.lighter
        Text {
          textFormat: Text.PlainText
          anchors.left: parent.left
          anchors.leftMargin: 8
          anchors.verticalCenter: parent.verticalCenter
          font.family: Style.font.family
          font.pixelSize: 9
          color: browser.darkFg
          text: "🔒  omarchy.org / manual"
        }
      }

      Rectangle {
        width: parent.width
        height: 54
        radius: 4
        color: browser.bg

        Rectangle {
          anchors.left: parent.left
          anchors.top: parent.top
          width: parent.width * 0.55
          height: parent.height
          color: browser.accent
          opacity: 0.22
        }
        Text {
          textFormat: Text.PlainText
          anchors.left: parent.left
          anchors.leftMargin: 10
          anchors.top: parent.top
          anchors.topMargin: 9
          font.family: Style.font.family
          font.pixelSize: Style.font.heading
          font.weight: Font.DemiBold
          color: browser.fg
          text: "Omarchy"
        }
        Text {
          textFormat: Text.PlainText
          anchors.left: parent.left
          anchors.leftMargin: 10
          anchors.bottom: parent.bottom
          anchors.bottomMargin: 8
          font.family: Style.font.family
          font.pixelSize: 9
          color: browser.muted
          text: "Opinionated Arch + Hyprland"
        }
      }

      Row {
        spacing: 6
        Repeater {
          model: [browser.blue, browser.green, browser.magenta]
          delegate: Rectangle {
            width: 46
            height: 30
            radius: 3
            color: modelData
            opacity: 0.75
          }
        }
      }

      Text {
        textFormat: Text.PlainText
        font.family: Style.font.family
        font.pixelSize: 9
        color: browser.darkFg
        text: "Fast, beautiful, yours.   •   Install in minutes."
      }
    }
  }
}
