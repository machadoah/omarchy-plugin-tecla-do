import QtQuick
import qs.Commons
import qs.Commons as Commons
import "models/KeyboardModel.js" as KeyboardModel

// Representação visual do teclado físico a partir do perfil (data-driven).
Column {
  id: root

  property var profile: null
  property bool fnLayer: false
  property string selectedKeyId: ""
  property real capHeight: Style.space(34)
  property real keySpacing: Style.space(3)
  signal keyClicked(var key)

  width: parent ? parent.width : 0
  spacing: keySpacing

  Repeater {
    model: KeyboardModel.rows(root.profile)
    delegate: Row {
      id: rowItem
      property var rowData: modelData
      readonly property int keyCount: (rowData && rowData.keys) ? rowData.keys.length : 0
      readonly property real unit: keyCount > 0
        ? Math.max(0, (root.width - root.keySpacing * (keyCount - 1)) / Math.max(1, KeyboardModel.rowUnits(rowData)))
        : 0

      spacing: root.keySpacing

      Repeater {
        model: rowItem.rowData ? rowItem.rowData.keys : []
        delegate: Item {
          id: slot
          property var keyData: modelData

          width: rowItem.unit * ((keyData && keyData.width) || 1)
          height: root.capHeight

          // tecla dividida (cima/baixo), como as setas verticais do K380s
          Column {
            anchors.fill: parent
            spacing: 1
            visible: !!(slot.keyData && slot.keyData.stack)

            Repeater {
              model: slot.keyData && slot.keyData.stack ? slot.keyData.stack : []
              delegate: KeyCap {
                width: parent.width
                capHeight: (root.capHeight - 1) / 2
                keyData: modelData
                special: KeyboardModel.specialFor(root.profile, modelData)
                selected: root.selectedKeyId === modelData.id
                fnLayer: root.fnLayer
                onClicked: root.keyClicked(modelData)
              }
            }
          }

          KeyCap {
            anchors.fill: parent
            visible: !(slot.keyData && slot.keyData.stack)
            keyData: slot.keyData
            special: KeyboardModel.specialFor(root.profile, slot.keyData)
            selected: !!(slot.keyData && root.selectedKeyId === slot.keyData.id)
            fnLayer: root.fnLayer
            onClicked: if (slot.keyData) root.keyClicked(slot.keyData)
          }
        }
      }
    }
  }
}
