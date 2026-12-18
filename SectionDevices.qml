import QtQuick
import qs.Commons
import qs.Commons as Commons

// Seção Devices: teclados conectados, nó evdev/hidraw e perfil casado.
Column {
  id: root

  property var backend: null
  property var strings: null

  width: parent ? parent.width : 0
  spacing: Style.space(10)

  function t(key, arg) {
    if (!root.strings) return key
    return arg === undefined ? root.strings.t(key) : root.strings.t(key).arg(arg)
  }

  Row {
    width: parent.width
    spacing: Style.space(10)

    Column {
      width: parent.width - refreshButton.width - parent.spacing
      spacing: Style.space(2)
      Text {
        textFormat: Text.PlainText
        text: root.t("devices.title")
        color: Commons.Color.foreground
        font.family: Style.font.family
        font.pixelSize: Style.font.subtitle
        font.bold: true
      }
      Text {
        width: parent.width
        textFormat: Text.PlainText
        wrapMode: Text.WordWrap
        text: root.t("devices.subtitle")
        color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.55)
        font.family: Style.font.family
        font.pixelSize: Style.font.bodySmall
      }
    }
    KmButton {
      id: refreshButton
      anchors.verticalCenter: parent.verticalCenter
      text: root.t("common.refresh")
      onClicked: if (root.backend) root.backend.refreshDevices()
    }
  }

  Repeater {
    model: root.backend ? root.backend.devices : []
    delegate: Rectangle {
      id: card
      property var device: modelData
      property bool selected: root.backend && root.backend.selectedDevice === index

      width: root.width
      implicitHeight: cardColumn.implicitHeight + Style.space(16)
      radius: Style.cornerRadius
      color: selected
        ? Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.12)
        : Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.04)
      border.width: selected ? 2 : 1
      border.color: selected
        ? Commons.Color.accent
        : Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.15)

      Column {
        id: cardColumn
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Style.space(8)
        spacing: Style.space(2)

        Text {
          textFormat: Text.PlainText
          text: card.device.name + (card.selected ? "  ·  " + root.t("common.selected") : "")
          color: Commons.Color.foreground
          font.family: Style.font.family
          font.pixelSize: Style.font.body
          font.bold: true
        }
        Text {
          textFormat: Text.PlainText
          text: card.device.vendorId + ":" + card.device.productId + "  ·  " + card.device.transport
            + "  ·  " + card.device.eventPath
          color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.7)
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
        }
        Text {
          textFormat: Text.PlainText
          text: root.t("devices.hyprland") + ": " + (card.device.hyprlandName || root.t("devices.noHyprland"))
          color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.7)
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
        }
        Text {
          textFormat: Text.PlainText
          text: root.t("devices.hidraw") + ": "
            + (card.device.hidraw ? card.device.hidraw.path + " (" + (card.device.hidraw.accessible ? root.t("devices.hidrawOk") : root.t("devices.hidrawLocked")) + ")" : root.t("devices.noHidraw"))
          color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.7)
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
        }
        Text {
          textFormat: Text.PlainText
          text: root.t("devices.profile") + ": " + (card.device.profileId || root.t("devices.noProfile"))
          color: card.device.profileId ? Commons.Color.accent
            : Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.5)
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
        }
      }

      MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: if (root.backend) root.backend.selectDevice(index, true)
      }
    }
  }

  Text {
    width: parent.width
    visible: root.backend && root.backend.devices.length === 0
    textFormat: Text.PlainText
    wrapMode: Text.WordWrap
    text: root.t("devices.empty")
    color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.55)
    font.family: Style.font.family
    font.pixelSize: Style.font.bodySmall
  }
}
