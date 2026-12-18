import QtQuick
import qs.Commons
import qs.Commons as Commons

// Botão do plugin, no vocabulário visual do Omarchy.
Rectangle {
  id: root

  property string text: ""
  property bool primary: false
  property bool disabled: false
  signal clicked()

  implicitWidth: label.implicitWidth + Style.space(22)
  implicitHeight: Style.space(28)
  radius: Style.cornerRadius
  color: disabled
    ? Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.04)
    : primary
      ? Commons.Color.accent
      : mouse.containsMouse
        ? Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.14)
        : Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.06)
  border.width: 1
  border.color: primary
    ? Commons.Color.accent
    : Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.18)

  Text {
    id: label
    anchors.centerIn: parent
    textFormat: Text.PlainText
    text: root.text
    color: root.disabled
      ? Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.4)
      : root.primary ? Commons.Color.background : Commons.Color.foreground
    font.family: Style.font.family
    font.pixelSize: Style.font.bodySmall
  }

  MouseArea {
    id: mouse
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    enabled: !root.disabled
    onClicked: root.clicked()
  }
}
