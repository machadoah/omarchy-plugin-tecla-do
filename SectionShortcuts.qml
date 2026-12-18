import QtQuick
import qs.Commons
import qs.Commons as Commons

// Seção Shortcuts: atribuições preparadas, prévia, aplicação e rollback.
Column {
  id: root

  property var backend: null
  property var strings: null

  function t(key) { return root.strings ? root.strings.t(key) : key }
  readonly property var statusColor: !backend ? Commons.Color.foreground
    : backend.statusKind === "ok" ? Commons.Color.accent
    : backend.statusKind === "error" ? Commons.Color.urgent
    : Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.7)

  width: parent ? parent.width : 0
  spacing: Style.space(10)

  Text {
    textFormat: Text.PlainText
    text: root.t("shortcuts.title")
    color: Commons.Color.foreground
    font.family: Style.font.family
    font.pixelSize: Style.font.subtitle
    font.bold: true
  }
  Text {
    width: parent.width
    textFormat: Text.PlainText
    wrapMode: Text.WordWrap
    text: root.t("shortcuts.subtitle")
    color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.55)
    font.family: Style.font.family
    font.pixelSize: Style.font.bodySmall
  }

  Text {
    width: parent.width
    textFormat: Text.PlainText
    wrapMode: Text.WordWrap
    text: root.backend && root.backend.payloadDevice
      ? root.t("shortcuts.device") + ": " + root.backend.payloadDevice
      : root.t("shortcuts.noDeviceName")
    color: root.backend && root.backend.payloadDevice
      ? Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.7)
      : Commons.Color.urgent
    font.family: Style.font.family
    font.pixelSize: Style.font.bodySmall
  }

  Repeater {
    model: root.backend ? root.backend.assignments : []
    delegate: Row {
      property var binding: modelData
      width: root.width
      spacing: Style.space(8)

      Text {
        width: Style.space(150)
        textFormat: Text.PlainText
        elide: Text.ElideRight
        text: binding.trigger
        color: Commons.Color.accent
        font.family: Style.font.family
        font.pixelSize: Style.font.bodySmall
        font.bold: true
      }
      Text {
        width: parent.width - Style.space(150) - removeButton.width - parent.spacing * 2
        textFormat: Text.PlainText
        elide: Text.ElideRight
        text: binding.label + "  ·  " + (binding.command || binding.press || "")
        color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.7)
        font.family: Style.font.family
        font.pixelSize: Style.font.bodySmall
      }
      KmButton {
        id: removeButton
        text: root.t("common.remove")
        onClicked: root.backend.unstage(index)
      }
    }
  }

  Text {
    width: parent.width
    visible: root.backend && root.backend.assignments.length === 0
    textFormat: Text.PlainText
    wrapMode: Text.WordWrap
    text: root.t("shortcuts.empty")
    color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.55)
    font.family: Style.font.family
    font.pixelSize: Style.font.bodySmall
  }

  Row {
    spacing: Style.space(8)
    KmButton {
      text: root.t("shortcuts.preview")
      disabled: !root.backend || root.backend.busy || root.backend.assignments.length === 0
      onClicked: root.backend.preview()
    }
    KmButton {
      text: root.t("shortcuts.apply")
      primary: true
      disabled: !root.backend || root.backend.busy || root.backend.assignments.length === 0
      onClicked: root.backend.apply()
    }
    KmButton {
      text: root.t("shortcuts.rollback")
      disabled: !root.backend || root.backend.busy
      onClicked: root.backend.rollback()
    }
  }

  Text {
    width: parent.width
    visible: text !== ""
    textFormat: Text.PlainText
    wrapMode: Text.WordWrap
    text: root.backend ? root.backend.statusText : ""
    color: root.statusColor
    font.family: Style.font.family
    font.pixelSize: Style.font.bodySmall
  }

  Rectangle {
    width: parent.width
    height: Math.min(Style.space(210), previewEdit.implicitHeight + Style.space(16))
    visible: root.backend && root.backend.previewText !== ""
    radius: Style.cornerRadius
    color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.05)
    border.width: 1
    border.color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.15)
    clip: true

    TextEdit {
      id: previewEdit
      anchors.fill: parent
      anchors.margins: Style.space(8)
      readOnly: true
      textFormat: TextEdit.PlainText
      wrapMode: TextEdit.WrapAnywhere
      selectByMouse: true
      text: root.backend ? root.backend.previewText : ""
      color: Commons.Color.foreground
      font.family: "monospace"
      font.pixelSize: Style.font.bodySmall
    }
  }

  Text {
    width: parent.width
    textFormat: Text.PlainText
    wrapMode: Text.WordWrap
    text: root.t("shortcuts.managedBlock")
    color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.45)
    font.family: Style.font.family
    font.pixelSize: Style.font.bodySmall
    font.italic: true
  }
}
