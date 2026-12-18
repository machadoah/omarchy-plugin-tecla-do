import QtQuick
import qs.Commons
import qs.Commons as Commons
import "models/KeyboardModel.js" as KeyboardModel

// Seção Functions: o que cada função do teclado é hoje, o que pode ser
// remapeado e o que o hardware/firmware limita.
Column {
  id: root

  property var backend: null
  property var strings: null

  function t(key) { return root.strings ? root.strings.t(key) : key }
  readonly property var profile: root.backend ? root.backend.profile : null
  readonly property var compatibility: profile ? (profile.compatibility || {}) : {}

  width: parent ? parent.width : 0
  spacing: Style.space(10)

  Text {
    textFormat: Text.PlainText
    text: root.t("functions.title")
    color: Commons.Color.foreground
    font.family: Style.font.family
    font.pixelSize: Style.font.subtitle
    font.bold: true
  }
  Text {
    width: parent.width
    textFormat: Text.PlainText
    wrapMode: Text.WordWrap
    text: root.t("functions.subtitle")
    color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.55)
    font.family: Style.font.family
    font.pixelSize: Style.font.bodySmall
  }

  Repeater {
    model: [
      { key: "native", title: "functions.native", note: "functions.nativeNote", values: root.compatibility.native || [] },
      { key: "remappable", title: "functions.remappable", note: "functions.remappableNote", values: root.compatibility.remappable || [] },
      { key: "limited", title: "functions.limited", note: "functions.limitedNote", values: root.compatibility.hardwareLimited || [] }
    ]
    delegate: Rectangle {
      property var entry: modelData
      width: root.width
      implicitHeight: entryColumn.implicitHeight + Style.space(16)
      radius: Style.cornerRadius
      color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.04)
      border.width: 1
      border.color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.12)

      Column {
        id: entryColumn
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Style.space(8)
        spacing: Style.space(2)

        Text {
          textFormat: Text.PlainText
          text: root.t(entry.title)
          color: Commons.Color.foreground
          font.family: Style.font.family
          font.pixelSize: Style.font.body
          font.bold: true
        }
        Text {
          width: parent.width
          textFormat: Text.PlainText
          wrapMode: Text.WordWrap
          visible: entry.values.length > 0
          text: entry.values.join("  ·  ")
          color: Commons.Color.accent
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
        }
        Text {
          width: parent.width
          textFormat: Text.PlainText
          wrapMode: Text.WordWrap
          text: root.t(entry.note)
          color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.55)
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
        }
      }
    }
  }

  Rectangle {
    width: parent.width
    height: 1
    color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.12)
  }

  Text {
    textFormat: Text.PlainText
    text: root.t("functions.specials")
    color: Commons.Color.foreground
    font.family: Style.font.family
    font.pixelSize: Style.font.body
    font.bold: true
  }

  Repeater {
    model: KeyboardModel.specialKeysOf(root.profile)
    delegate: Row {
      property var special: modelData
      width: root.width
      spacing: Style.space(8)

      Text {
        width: Style.space(24)
        textFormat: Text.PlainText
        text: special.icon
        font.family: Style.font.family
        font.pixelSize: Style.font.body
      }
      Column {
        width: parent.width - Style.space(24) - parent.spacing
        spacing: 1
        Text {
          textFormat: Text.PlainText
          text: special.name + "  ·  " + root.t(KeyboardModel.statusKey(special))
          color: Commons.Color.foreground
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
          font.bold: true
        }
        Text {
          width: parent.width
          textFormat: Text.PlainText
          wrapMode: Text.WordWrap
          text: special.observed
          color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.55)
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
        }
        Text {
          width: parent.width
          textFormat: Text.PlainText
          wrapMode: Text.WordWrap
          text: root.t("functions.desired") + ": " + special.desired
          color: Commons.Color.accent
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
        }
      }
    }
  }

  Text {
    width: parent.width
    textFormat: Text.PlainText
    wrapMode: Text.WordWrap
    visible: root.compatibility.note !== undefined
    text: root.compatibility.note || ""
    color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.45)
    font.family: Style.font.family
    font.pixelSize: Style.font.bodySmall
    font.italic: true
  }
}
