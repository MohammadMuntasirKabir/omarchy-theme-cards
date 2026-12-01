import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "CardsModel.js" as CardsModel

// A unified theme + wallpaper picker. Each card is one theme/wallpaper pair,
// so every background of every theme is selectable. The chosen wallpaper is
// previewed full-screen, a panel shows the theme's GUI preview (terminal
// and other GUIs), and the cards fan out along the bottom like a held hand.
Item {
  id: root

  property var shell: null
  readonly property string home: Quickshell.env("HOME")

  // `opened` is the logical state the shell host reads. `fadingOut` keeps the
  // window alive just long enough for the surface to fade before it hides.
  property bool opened: false
  property bool fadingOut: false
  readonly property bool windowShown: opened || fadingOut
  property real surfaceOpacity: opened ? 1 : 0

  property var cards: []
  property int selectedIndex: 0
  property string filterText: ""
  property string currentThemeName: ""
  property bool applying: false
  property int listSerial: 0
  property bool didSelectCurrent: false
  // The GUI preview is opt-in: by default the wallpaper preview is unobstructed.
  property bool showGuiPreview: false
  property string applyingName: ""
  property string applyingBackground: ""

  // Two layers let the full-screen wallpaper preview cross-fade on selection.
  property string previewA: ""
  property string previewB: ""
  property bool showingA: true
  property string visiblePreview: ""

  // The tiled GUI preview is painted from the selected theme's own palette.
  property var palette: ({})
  property string guiThemeName: ""
  property string paletteLoadedFor: ""

  readonly property var matchingIndices: CardsModel.matching(cards, filterText)
  // Nine masked cards is plenty for the fan and keeps layer effects bounded.
  readonly property int previewRadius: Math.max(1, Math.min(4, Math.floor((fan.width - 360) / 150)))

  Commons.Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  function scriptPath(name) {
    return String(Qt.resolvedUrl(name)).replace(/^file:\/\//, "")
  }

  function currentName() {
    var card = cards[selectedIndex]
    return card ? card.name : ""
  }

  function currentPreview() {
    return CardsModel.backgroundFor(cards, selectedIndex)
  }

  // ------------------------------------------------------------ lifecycle

  function open(payload) {
    fadeOutTimer.stop()
    fadingOut = false
    opened = true
    // If an apply is still running, keep its guard and captured arguments.
    showGuiPreview = false
    filterText = ""
    cards = []
    visibleCards.clear()
    selectedIndex = 0
    previewA = ""
    previewB = ""
    visiblePreview = ""
    showingA = true
    aImage.opacity = 0
    bImage.opacity = 0
    guiThemeName = ""
    listSerial += 1
    didSelectCurrent = false
    if (!applying) {
      applyingName = ""
      applyingBackground = ""
    }
    currentThemeProc.running = true
    startList(listSerial)
    Qt.callLater(function() {
      if (root.opened) carousel.forceActiveFocus()
    })
  }

  function close() {
    if (!opened && !fadingOut) return
    opened = false
    filterText = ""
    fadeOutTimer.restart()
  }

  // ------------------------------------------------------------ data

  function loadCards(text) {
    cards = CardsModel.parse(text)
    selectCurrentTheme()
    syncVisible()
    if (cards.length > 0) {
      updatePreview(currentPreview())
      syncThemeExtras()
    }
    Qt.callLater(function() {
      if (root.opened) carousel.forceActiveFocus()
    })
  }

  function selectCurrentTheme() {
    if (root.didSelectCurrent) return
    var name = root.currentThemeName
    if (!name) return
    for (var i = 0; i < cards.length; i++) {
      if (cards[i].name === name) {
        selectedIndex = i
        root.didSelectCurrent = true
        return
      }
    }
  }

  function select(index) {
    if (index < 0 || index >= cards.length || index === selectedIndex) return
    selectedIndex = index
    syncVisible()
    updatePreview(currentPreview())
    syncThemeExtras()
  }

  // Select an exact card, handy for scripts and for verifying a specific
  // theme/background pair rather than relying on relative navigation.
  function selectCard(spec) {
    var parts = String(spec || "").split("|")
    var name = parts[0]
    var label = parts.length > 1 ? parts[1] : ""
    for (var i = 0; i < cards.length; i++) {
      var card = cards[i]
      if (card.name === name && (!label || card.backgroundLabel === label)) {
        select(i)
        return true
      }
    }
    return false
  }

  function selectAdjacent(direction) {
    direction = Number(direction)
    var matches = matchingIndices
    if (matches.length === 0) return
    var pos = matches.indexOf(selectedIndex)
    if (pos < 0) pos = 0
    select(matches[(pos + direction + matches.length) % matches.length])
  }

  function updateFilter(next) {
    filterText = next
    var matches = matchingIndices
    if (matches.indexOf(selectedIndex) === -1) {
      selectedIndex = matches.length > 0 ? matches[0] : 0
    }
    syncVisible()
    if (matches.length === 0) {
      clearPreview()
    } else {
      updatePreview(currentPreview())
      syncThemeExtras()
    }
  }

  // Keep the ListModel stable so delegates animate when their relative slot
  // changes instead of being torn down and rebuilt on every keystroke.
  function syncVisible() {
    var matches = matchingIndices
    var pos = matches.indexOf(selectedIndex)
    if (pos < 0) pos = 0
    var start = Math.max(0, pos - previewRadius)
    var end = Math.min(matches.length - 1, pos + previewRadius)
    var wanted = []
    for (var i = start; i <= end; i++) wanted.push(matches[i])

    while (visibleCards.count > wanted.length)
      visibleCards.remove(visibleCards.count - 1)

    for (var j = 0; j < wanted.length; j++) {
      var index = wanted[j]
      var rel = index - selectedIndex
      var row = j < visibleCards.count ? visibleCards.get(j) : null
      if (!row || row.cardIndex !== index || row.rel !== rel)
        visibleCards.set(j, { cardIndex: index, rel: rel })
    }
  }

  function updatePreview(path) {
    if (!path || path === visiblePreview) return
    visiblePreview = path
    if (showingA) {
      previewB = path
      bImage.opacity = 1
      aImage.opacity = 0
    } else {
      previewA = path
      aImage.opacity = 1
      bImage.opacity = 0
    }
    showingA = !showingA
  }

  function clearPreview() {
    previewA = ""
    previewB = ""
    visiblePreview = ""
    showingA = true
    aImage.opacity = 0
    bImage.opacity = 0
  }

  // If a wallpaper disappears or is corrupt after listing, fall back to the
  // theme preview instead of leaving a black full-screen image.
  function previewImageFailed(path) {
    if (!path || path !== visiblePreview) return
    var card = cards[selectedIndex]
    if (!card || !card.preview || card.preview === path) return
    if (path === previewA) previewA = card.preview
    else if (path === previewB) previewB = card.preview
    else return
    visiblePreview = card.preview
  }

  // Repaint the GUI preview only when the theme (and therefore the palette)
  // actually changes; browsing wallpapers inside one theme keeps it steady.
  function syncThemeExtras() {
    var name = currentName()
    if (!name || name === guiThemeName) return
    guiThemeName = name
    // Do no colour-file work at all while the preview is hidden.
    if (!root.showGuiPreview) return
    loadPalette(name)
    guiPop.restart()
    guiFade.restart()
  }

  function toggleGuiPreview() {
    root.showGuiPreview = !root.showGuiPreview
    if (!root.showGuiPreview) return
    if (paletteLoadedFor !== guiThemeName) loadPalette(guiThemeName)
    guiPop.restart()
  }

  function guiPreviewVisible() {
    return root.showGuiPreview
  }

  function loadPalette(name) {
    startColors(name)
  }

  function startColors(name) {
    if (!name) return
    if (colorsProc.running) {
      colorsProc.queuedTheme = name
      return
    }
    colorsProc.theme = name
    colorsProc.queuedTheme = ""
    colorsProc.command = [root.scriptPath("theme-colors.sh"), name]
    colorsProc.running = true
  }

  // Apply the exact wallpaper of the chosen card and remember it for this
  // theme, so future theme switches restore it instead of cycling to another.
  function backgroundCommand(name, background) {
    var stateDir = home + "/.local/state/omarchy/theme-backgrounds"
    return ["bash", "-c",
      "omarchy-theme-bg-set " + Util.shellQuote(background) + " && " +
      "mkdir -p " + Util.shellQuote(stateDir) + " && " +
      "printf '%s\\n' " + Util.shellQuote(background) + " > " + Util.shellQuote(stateDir + "/" + name)]
  }

  function finishApply(code) {
    root.applying = false
    root.close()
  }

  function applySelected() {
    var card = cards[selectedIndex]
    var name = card ? card.name : ""
    var background = card ? card.background : ""
    if (applying || !name || !background) return
    if (!CardsModel.validThemeName(name)) return

    applying = true
    applyingName = name
    applyingBackground = background

    // The overlay stays up while the desktop changes, so the intermediate
    // wallpaper theme-set may pick is never seen; fading out reveals the
    // chosen one directly.
    if (name === currentThemeName) {
      setBackgroundProc.command = backgroundCommand(name, background)
      setBackgroundProc.running = true
    } else {
      applyThemeProc.command = ["omarchy-theme-set", name]
      applyThemeProc.running = true
    }
  }

  function startList(serial) {
    if (listProc.running) {
      listProc.queuedSerial = serial
      return
    }
    listProc.activeSerial = serial
    listProc.queuedSerial = 0
    listProc.running = true
  }

  // ------------------------------------------------------------ processes

  Process {
    id: currentThemeProc
    command: ["cat", root.home + "/.local/state/omarchy/current/theme.name"]
    stdout: StdioCollector {
      onStreamFinished: {
        root.currentThemeName = String(text || "").trim()
        if (root.opened) {
          root.selectCurrentTheme()
          root.syncVisible()
          root.updatePreview(root.currentPreview())
          root.syncThemeExtras()
        }
      }
    }
  }

  Process {
    id: listProc
    property int activeSerial: 0
    property int queuedSerial: 0
    command: [root.scriptPath("list-cards.sh")]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        if (root.opened && listProc.activeSerial === root.listSerial)
          root.loadCards(String(text || ""))
      }
    }
    onExited: {
      var serial = listProc.queuedSerial
      listProc.activeSerial = 0
      listProc.queuedSerial = 0
      if (serial > 0 && serial === root.listSerial)
        root.startList(serial)
    }
  }

  Process {
    id: colorsProc
    property string theme: ""
    property string queuedTheme: ""
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        // A faster later selection wins over a slower earlier colour lookup.
        if (colorsProc.theme !== root.guiThemeName) return
        var result = {}
        var lines = String(text || "").split("\n")
        for (var i = 0; i < lines.length; i++) {
          var columns = lines[i].split("\t")
          if (columns.length >= 2 && columns[0]) result[columns[0]] = columns[1]
        }
        root.palette = result
        root.paletteLoadedFor = colorsProc.theme
      }
    }
    onExited: {
      var next = colorsProc.queuedTheme
      colorsProc.queuedTheme = ""
      if (next && next === root.guiThemeName) root.startColors(next)
    }
  }

  Process {
    id: applyThemeProc
    onExited: function(code) {
      if (code === 0) {
        setBackgroundProc.command = root.backgroundCommand(root.applyingName, root.applyingBackground)
        setBackgroundProc.running = true
      } else {
        root.finishApply(code)
      }
    }
  }

  Process {
    id: setBackgroundProc
    onExited: function(code) { root.finishApply(code) }
  }

  Timer {
    id: fadeOutTimer
    interval: 140
    onTriggered: {
      root.fadingOut = false
      // The overlay is gone: drop decoded wallpapers and card rows so the
      // long-lived plugin instance stays close to zero idle cost.
      root.previewA = ""
      root.previewB = ""
      root.visiblePreview = ""
      aImage.opacity = 0
      bImage.opacity = 0
      root.cards = []
      visibleCards.clear()
      root.palette = ({})
      root.paletteLoadedFor = ""
      root.showGuiPreview = false
    }
  }

  ListModel {
    id: visibleCards
  }

  Behavior on surfaceOpacity {
    NumberAnimation {
      duration: Style.duration(root.opened ? 180 : 120)
      easing.type: Easing.OutCubic
    }
  }

  // A small pop when the GUI preview repaints for a new theme.
  NumberAnimation {
    id: guiPop
    target: guiPreviewStage
    property: "scale"
    from: 0.97
    to: 1
    duration: Style.duration(240)
    easing.type: Easing.Bezier
    easing.bezierCurve: Style.easeOut
  }
  NumberAnimation {
    id: guiFade
    target: guiPreviewStage
    property: "opacity"
    from: 0.35
    to: 1
    duration: Style.duration(200)
    easing.type: Easing.OutCubic
  }

  OverlayWindow {
    id: panel
    shown: root.windowShown
    shownKeyboardFocus: root.opened ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "rownak-theme-cards"

    // OverlayWindow has no opacity of its own; fade the whole surface here.
    Item {
      id: surface
      anchors.fill: parent
      opacity: root.surfaceOpacity

    MouseArea {
      anchors.fill: parent
      z: -1
      enabled: root.opened
      onClicked: root.close()
    }

    // Base so a cross-fade never dips to a transparent desktop.
    Rectangle {
      anchors.fill: parent
      color: Commons.Color.background
    }

    // Full-screen live preview of the wallpaper that would be applied.
    Item {
      anchors.fill: parent
      clip: true

      Image {
        id: aImage
        anchors.fill: parent
        source: root.previewA ? Util.fileUrl(root.previewA) : ""
        sourceSize.width: Math.ceil(panel.width * Screen.devicePixelRatio)
        sourceSize.height: Math.ceil(panel.height * Screen.devicePixelRatio)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
        smooth: true
        opacity: 0
        onStatusChanged: if (status === Image.Error) root.previewImageFailed(root.previewA)
        Behavior on opacity {
          NumberAnimation {
            duration: Style.duration(260)
            easing.type: Easing.OutCubic
          }
        }
      }

      Image {
        id: bImage
        anchors.fill: parent
        source: root.previewB ? Util.fileUrl(root.previewB) : ""
        sourceSize.width: Math.ceil(panel.width * Screen.devicePixelRatio)
        sourceSize.height: Math.ceil(panel.height * Screen.devicePixelRatio)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
        smooth: true
        opacity: 0
        onStatusChanged: if (status === Image.Error) root.previewImageFailed(root.previewB)
        Behavior on opacity {
          NumberAnimation {
            duration: Style.duration(260)
            easing.type: Easing.OutCubic
          }
        }
      }

      // Dim overall, then darken toward the bottom so the cards read clearly.
      Rectangle {
        anchors.fill: parent
        color: Util.alpha(Commons.Color.background, 0.24)
      }

      Rectangle {
        anchors.fill: parent
        gradient: Gradient {
          GradientStop { position: 0.0; color: "transparent" }
          GradientStop { position: 0.55; color: Util.alpha(Commons.Color.background, 0.10) }
          GradientStop { position: 1.0; color: Util.alpha(Commons.Color.background, 0.82) }
        }
      }
    }

    Text {
      id: hint
      textFormat: Text.PlainText
      anchors.horizontalCenter: parent.horizontalCenter
      anchors.top: parent.top
      anchors.topMargin: Style.space(24)
      text: root.filterText
        ? strings.t("themeCards.filter").arg(root.filterText)
        : strings.t("themeCards.hint")
      color: Commons.Color.imagePicker.text
      opacity: 0.85
      font.pixelSize: Style.font.body
      font.family: Style.font.family
      style: Text.Outline
      styleColor: Util.alpha(Commons.Color.background, 0.7)
    }

    // Four tiled GUI preview apps, painted with the selected theme's real palette.
    Item {
      id: guiPreviewStage
      anchors.horizontalCenter: parent.horizontalCenter
      anchors.top: parent.top
      anchors.topMargin: Style.space(52)
      width: Math.min(1120, panel.width - 120)
      height: width * 0.58
      visible: opacity > 0.001
      opacity: root.showGuiPreview ? 1 : 0
      scale: 1

      Behavior on opacity {
        NumberAnimation {
          duration: Style.duration(root.showGuiPreview ? 180 : 120)
          easing.type: Easing.OutCubic
        }
      }

      Rectangle {
        anchors.fill: parent
        radius: 12
        color: Util.alpha(Commons.Color.background, 0.86)
        border.color: Util.alpha(Commons.Color.accent, 0.45)
        border.width: 1

        Text {
          id: guiPreviewHeader
          textFormat: Text.PlainText
          anchors.left: parent.left
          anchors.leftMargin: 12
          anchors.top: parent.top
          anchors.topMargin: 8
          text: strings.t("themeCards.guiPreview").arg(CardsModel.label(root.guiThemeName))
          color: Commons.Color.imagePicker.text
          font.pixelSize: Style.font.caption
          font.family: Style.font.family
          opacity: 0.85
        }

        GuiPreview {
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.top: guiPreviewHeader.bottom
          anchors.bottom: parent.bottom
          anchors.leftMargin: 10
          anchors.rightMargin: 10
          anchors.topMargin: 6
          anchors.bottomMargin: 10
          palette: root.palette
          themeName: root.guiThemeName
          active: root.showGuiPreview && root.opened
        }
      }
    }

    Text {
      textFormat: Text.PlainText
      visible: root.applying
      anchors.horizontalCenter: parent.horizontalCenter
      anchors.top: hint.bottom
      anchors.topMargin: Style.space(8)
      text: strings.t("themeCards.applying").arg(root.applyingName)
      color: Commons.Color.imagePicker.text
      font.pixelSize: Style.font.body
      font.family: Style.font.family
      style: Text.Outline
      styleColor: Util.alpha(Commons.Color.background, 0.8)
    }

    Text {
      textFormat: Text.PlainText
      visible: root.cards.length === 0 && root.opened
      anchors.horizontalCenter: parent.horizontalCenter
      anchors.verticalCenter: parent.verticalCenter
      text: strings.t("themeCards.empty")
      color: Commons.Color.imagePicker.text
      font.pixelSize: Style.font.heading
      font.family: Style.font.family
    }

    Item {
      id: carousel
      anchors.fill: parent
      focus: false

      Keys.priority: Keys.BeforeItem
      Keys.onPressed: function(event) {
        if (event.isAutoRepeat) return
        if (event.key === Qt.Key_Escape) {
          root.close()
          event.accepted = true
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
          root.applySelected()
          event.accepted = true
        } else if (Util.readingKey(event) === Qt.Key_Left
                   || (event.key === Qt.Key_Tab && event.modifiers & Qt.ShiftModifier)
                   || event.key === Qt.Key_Backtab) {
          root.selectAdjacent(-1)
          event.accepted = true
        } else if (Util.readingKey(event) === Qt.Key_Right || event.key === Qt.Key_Tab) {
          root.selectAdjacent(1)
          event.accepted = true
        } else if (event.key === Qt.Key_G && event.modifiers === Qt.NoModifier) {
          root.toggleGuiPreview()
          event.accepted = true
        } else if (event.key === Qt.Key_Backspace) {
          if (root.filterText.length > 0) {
            root.updateFilter(root.filterText.slice(0, -1))
            event.accepted = true
          }
        } else if (event.text && event.text.length === 1
                   && event.text.charCodeAt(0) >= 32
                   && event.text.charCodeAt(0) !== 127
                   && (event.modifiers === Qt.NoModifier || event.modifiers === Qt.ShiftModifier)) {
          root.updateFilter(root.filterText + event.text)
          event.accepted = true
        }
      }

      Text {
        textFormat: Text.PlainText
        visible: root.cards.length > 0 && !root.filterText
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: fan.top
        anchors.bottomMargin: Style.space(14)
        text: CardsModel.label(root.currentName())
              + (cards[selectedIndex] && cards[selectedIndex].backgroundLabel
                 ? " · " + cards[selectedIndex].backgroundLabel : "")
        color: Commons.Color.imagePicker.text
        font.pixelSize: Style.font.display
        font.family: Style.font.family
        font.weight: Font.DemiBold
        style: Text.Outline
        styleColor: Util.alpha(Commons.Color.background, 0.8)
      }

      Item {
        id: fan
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Style.space(26)
        width: Math.min(parent.width - 60, 1500)
        height: 220

        // Soft shadow beneath the held stack.
        Rectangle {
          anchors.horizontalCenter: parent.horizontalCenter
          anchors.bottom: parent.bottom
          width: Math.min(parent.width, 1120)
          height: 64
          radius: height / 2
          color: Util.alpha(Commons.Color.background, 0.5)
        }

        Repeater {
          id: cardsRepeater
          model: visibleCards

          delegate: Item {
            id: card
            required property int cardIndex
            required property int rel

            readonly property var cardData: root.cards[cardIndex]
            readonly property bool selected: cardIndex === root.selectedIndex
            readonly property real dist: Math.abs(rel)
            readonly property real cardScale: selected ? 1 : Math.max(0.44, 0.62 - (dist - 1) * 0.03)
            readonly property real topLeft: 16
            readonly property real topRight: width
            readonly property real bottomRight: width - 16
            readonly property real bottomLeft: 0

            width: 300
            height: 176
            z: selected ? 100 : 50 - Math.min(dist, 12)
            x: fan.width / 2 - (width * cardScale) / 2 + rel * 136
            y: selected ? 0 : Math.min(dist, 6) * 11
            scale: cardScale
            rotation: selected ? 0 : rel * 5.5
            transformOrigin: Item.Bottom

            Behavior on x {
              NumberAnimation {
                duration: Style.duration(220)
                easing.type: Easing.Bezier
                easing.bezierCurve: Style.easeOut
              }
            }
            Behavior on y {
              NumberAnimation {
                duration: Style.duration(220)
                easing.type: Easing.Bezier
                easing.bezierCurve: Style.easeOut
              }
            }
            Behavior on scale {
              NumberAnimation {
                duration: Style.duration(220)
                easing.type: Easing.Bezier
                easing.bezierCurve: Style.easeOut
              }
            }
            Behavior on rotation {
              NumberAnimation {
                duration: Style.duration(220)
                easing.type: Easing.Bezier
                easing.bezierCurve: Style.easeOut
              }
            }

            Item {
              id: maskShape
              anchors.fill: parent
              visible: false
              layer.enabled: true

              Shape {
                anchors.fill: parent
                ShapePath {
                  fillColor: "white"
                  strokeColor: "transparent"
                  startX: card.topLeft; startY: 0
                  PathLine { x: card.topRight; y: 0 }
                  PathLine { x: card.bottomRight; y: card.height }
                  PathLine { x: card.bottomLeft; y: card.height }
                  PathLine { x: card.topLeft; y: 0 }
                }
              }
            }

            Item {
              anchors.fill: parent
              layer.enabled: true
              layer.smooth: true
              layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: maskShape
                maskThresholdMin: 0.3
                maskSpreadAtMin: 0.3
              }

              Rectangle {
                anchors.fill: parent
                color: Commons.Color.background
              }

              Image {
                anchors.fill: parent
                source: CardsModel.previewFor(card.cardData) ? Util.fileUrl(CardsModel.previewFor(card.cardData)) : ""
                sourceSize.width: Math.ceil(card.width * Screen.devicePixelRatio)
                sourceSize.height: Math.ceil(card.height * Screen.devicePixelRatio)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: false
                smooth: true
                opacity: status === Image.Ready ? 1 : 0
                Behavior on opacity {
                  NumberAnimation { duration: Style.duration(120) }
                }
              }

              Rectangle {
                anchors.fill: parent
                color: Util.alpha(Commons.Color.background, card.selected ? 0 : 0.46)
              }
            }

            Shape {
              anchors.fill: parent
              ShapePath {
                fillColor: "transparent"
                strokeColor: card.selected
                  ? Commons.Color.accent
                  : Util.alpha(Commons.Color.imagePicker.unselectedBorder, 0.7)
                strokeWidth: card.selected ? 3 : 1
                startX: card.topLeft; startY: 0
                PathLine { x: card.topRight; y: 0 }
                PathLine { x: card.bottomRight; y: card.height }
                PathLine { x: card.bottomLeft; y: card.height }
                PathLine { x: card.topLeft; y: 0 }
              }
            }

            MouseArea {
              anchors.fill: parent
              enabled: root.opened
              cursorShape: Qt.PointingHandCursor
              onClicked: {
                if (card.selected) root.applySelected()
                else root.select(card.cardIndex)
              }
            }
          }
        }
      }
    }
    } // surface
  }
}
