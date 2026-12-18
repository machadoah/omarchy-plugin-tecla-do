import QtQuick
import qs.Commons
import qs.Commons as Commons

// Uma tecla do mapa físico. Destaca teclas especiais e a tecla selecionada.
Rectangle {
  id: root

  property var keyData: null
  property var special: null
  property bool selected: false
  property bool fnLayer: false
  property real capHeight: Style.space(34)
  signal clicked()

  readonly property string primaryLabel: fnLayer && keyData && keyData.fnLabel
    ? keyData.fnLabel : (keyData ? (keyData.label || "") : "")
  readonly property string legendLabel: keyData ? (keyData.legend || "") : ""

  width: 0
  height: capHeight
  radius: Math.max(3, Style.cornerRadius / 2)
  color: selected
    ? Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.28)
    : special
      ? Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.10)
      : Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.05)
  border.width: selected ? 2 : 1
  border.color: selected
    ? Commons.Color.accent
    : special
      ? Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.45)
      : Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.16)

  Column {
    anchors.centerIn: parent
    width: parent.width
    spacing: 0
    Text {
      width: parent.width
      horizontalAlignment: Text.AlignHCenter
      elide: Text.ElideRight
      maximumLineCount: 1
      textFormat: Text.PlainText
      text: root.primaryLabel
      color: Commons.Color.foreground
      font.family: Style.font.family
      font.pixelSize: Style.font.bodySmall
      font.bold: root.special !== null
    }
    Text {
      width: parent.width
      horizontalAlignment: Text.AlignHCenter
      elide: Text.ElideRight
      maximumLineCount: 1
      visible: text !== ""
      textFormat: Text.PlainText
      text: root.legendLabel
      color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.55)
      font.family: Style.font.family
      font.pixelSize: Style.font.bodySmall
    }
  }

  MouseArea {
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: root.clicked()
  }
}
