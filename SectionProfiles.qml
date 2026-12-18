import QtQuick
import qs.Commons
import qs.Commons as Commons

// Seção Profiles: perfis disponíveis (dados) e o perfil ativo.
Column {
  id: root

  property var backend: null
  property var strings: null

  function t(key) { return root.strings ? root.strings.t(key) : key }
  readonly property var activeProfile: root.backend ? root.backend.profile : null

  width: parent ? parent.width : 0
  spacing: Style.space(10)

  Text {
    textFormat: Text.PlainText
    text: root.t("profiles.title")
    color: Commons.Color.foreground
    font.family: Style.font.family
    font.pixelSize: Style.font.subtitle
    font.bold: true
  }
  Text {
    width: parent.width
    textFormat: Text.PlainText
    wrapMode: Text.WordWrap
    text: root.t("profiles.subtitle")
    color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.55)
    font.family: Style.font.family
    font.pixelSize: Style.font.bodySmall
  }

  Repeater {
    model: root.backend ? root.backend.profiles : []
    delegate: Rectangle {
      property var entry: modelData
      property bool active: root.backend && root.backend.activeProfileId === entry.id

      width: root.width
      implicitHeight: entryColumn.implicitHeight + Style.space(16)
      radius: Style.cornerRadius
      color: active
        ? Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.12)
        : Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.04)
      border.width: active ? 2 : 1
      border.color: active
        ? Commons.Color.accent
        : Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.15)

      Column {
        id: entryColumn
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Style.space(8)
        spacing: Style.space(2)

        Text {
          textFormat: Text.PlainText
          text: entry.vendor + "  ·  " + entry.model + (active ? "  ·  " + root.t("profiles.active") : "")
          color: Commons.Color.foreground
          font.family: Style.font.family
          font.pixelSize: Style.font.body
          font.bold: true
        }
        Text {
          textFormat: Text.PlainText
          text: entry.id + "  ·  " + (entry.layout || "-") + "  ·  " + ((entry.transport || []).join(", ") || "-")
          color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.7)
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
        }
        Text {
          width: parent.width
          textFormat: Text.PlainText
          elide: Text.ElideMiddle
          text: entry.file || ""
          color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.4)
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
        }
      }

      MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: if (root.backend) root.backend.loadProfile(entry.id)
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
    text: root.t("profiles.verification")
    color: Commons.Color.foreground
    font.family: Style.font.family
    font.pixelSize: Style.font.body
    font.bold: true
  }

  Repeater {
    model: root.activeProfile ? (root.activeProfile.verification || []) : []
    delegate: Text {
      width: root.width
      textFormat: Text.PlainText
      wrapMode: Text.WordWrap
      text: "•  " + modelData
      color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.7)
      font.family: Style.font.family
      font.pixelSize: Style.font.bodySmall
    }
  }

  Text {
    width: parent.width
    textFormat: Text.PlainText
    wrapMode: Text.WordWrap
    text: root.t("profiles.overrides")
    color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.45)
    font.family: Style.font.family
    font.pixelSize: Style.font.bodySmall
    font.italic: true
  }
}
