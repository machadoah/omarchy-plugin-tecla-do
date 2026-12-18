import QtQuick
import qs.Commons
import qs.Commons as Commons

// Seção Diagnostics: captura ao vivo de eventos evdev e probe HID++.
Column {
  id: root

  property var backend: null
  property var strings: null

  function t(key) { return root.strings ? root.strings.t(key) : key }
  readonly property var device: root.backend ? root.backend.selected : null

  function formatEvent(event) {
    return event.type + "  " + event.name + "  " + event.valueName + "  (" + event.code + ")"
  }

  function logText() {
    if (!root.backend) return ""
    var lines = []
    var events = root.backend.captureEvents
    for (var i = 0; i < events.length; i++) lines.push(root.formatEvent(events[i]))
    return lines.join("\n")
  }

  width: parent ? parent.width : 0
  spacing: Style.space(10)

  Text {
    textFormat: Text.PlainText
    text: root.t("diagnostics.title")
    color: Commons.Color.foreground
    font.family: Style.font.family
    font.pixelSize: Style.font.subtitle
    font.bold: true
  }
  Text {
    width: parent.width
    textFormat: Text.PlainText
    wrapMode: Text.WordWrap
    text: root.t("diagnostics.subtitle")
    color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.55)
    font.family: Style.font.family
    font.pixelSize: Style.font.bodySmall
  }

  Text {
    width: parent.width
    textFormat: Text.PlainText
    wrapMode: Text.WordWrap
    text: root.device
      ? root.device.name + "  ·  " + root.device.eventPath
        + (root.device.hidraw ? "  ·  " + root.device.hidraw.path : "")
        + "  ·  " + (root.device.eventAccessible ? root.t("diagnostics.accessible") : root.t("diagnostics.needsAuth"))
      : root.t("devices.empty")
    color: root.device && root.device.eventAccessible
      ? Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.7)
      : Commons.Color.urgent
    font.family: Style.font.family
    font.pixelSize: Style.font.bodySmall
  }

  Row {
    spacing: Style.space(8)
    KmButton {
      text: root.t("diagnostics.start")
      primary: true
      disabled: !root.backend || root.backend.capturing || !root.device
      onClicked: root.backend.startCapture()
    }
    KmButton {
      text: root.t("diagnostics.stop")
      disabled: !root.backend || !root.backend.capturing
      onClicked: root.backend.stopCapture()
    }
    KmButton {
      text: root.t("common.clear")
      onClicked: root.backend.clearCapture()
    }
    KmButton {
      text: root.t("diagnostics.hidpp")
      disabled: !root.device || !root.device.hidraw
      onClicked: root.backend.probeHidpp()
    }
  }

  Text {
    width: parent.width
    visible: text !== ""
    textFormat: Text.PlainText
    wrapMode: Text.WordWrap
    text: root.backend && root.backend.capturing ? root.backend.captureInfo : ""
    color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.55)
    font.family: Style.font.family
    font.pixelSize: Style.font.bodySmall
  }

  Rectangle {
    width: parent.width
    height: Style.space(200)
    radius: Style.cornerRadius
    color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.05)
    border.width: 1
    border.color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.15)
    clip: true

    TextEdit {
      id: logEdit
      anchors.fill: parent
      anchors.margins: Style.space(8)
      readOnly: true
      textFormat: TextEdit.PlainText
      wrapMode: TextEdit.NoWrap
      selectByMouse: true
      text: root.logText()
      color: Commons.Color.foreground
      font.family: "monospace"
      font.pixelSize: Style.font.bodySmall
      onTextChanged: cursorPosition = text.length

      Text {
        anchors.fill: parent
        textFormat: Text.PlainText
        wrapMode: Text.WordWrap
        visible: logEdit.text === ""
        text: root.t("diagnostics.noEvents")
        color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.4)
        font.family: Style.font.family
        font.pixelSize: Style.font.bodySmall
      }
    }
  }

  Rectangle {
    width: parent.width
    height: Math.min(Style.space(160), hidppEdit.implicitHeight + Style.space(16))
    visible: root.backend && root.backend.hidppOutput !== ""
    radius: Style.cornerRadius
    color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.05)
    border.width: 1
    border.color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.15)
    clip: true

    TextEdit {
      id: hidppEdit
      anchors.fill: parent
      anchors.margins: Style.space(8)
      readOnly: true
      textFormat: TextEdit.PlainText
      wrapMode: TextEdit.WrapAnywhere
      selectByMouse: true
      text: root.backend ? root.backend.hidppOutput : ""
      color: Commons.Color.foreground
      font.family: "monospace"
      font.pixelSize: Style.font.bodySmall
    }
  }
}
