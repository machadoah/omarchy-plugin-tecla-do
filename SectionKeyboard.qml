import QtQuick
import qs.Commons
import qs.Commons as Commons
import "models/KeyboardModel.js" as KeyboardModel

// Seção Keyboard: mapa físico interativo + detalhe da tecla escolhida.
Column {
  id: root

  property var backend: null
  property var strings: null
  property bool fnLayer: false
  property var selectedKey: null
  property string initialKeyId: ""

  function t(key) { return root.strings ? root.strings.t(key) : key }

  width: parent ? parent.width : 0
  spacing: Style.space(12)

  Row {
    width: parent.width
    spacing: Style.space(10)

    Column {
      width: parent.width - fnButton.width - parent.spacing
      spacing: Style.space(2)
      Text {
        textFormat: Text.PlainText
        text: root.backend && root.backend.profile
          ? root.backend.profile.vendor + " " + root.backend.profile.model
          : root.t("keyboard.title")
        color: Commons.Color.foreground
        font.family: Style.font.family
        font.pixelSize: Style.font.subtitle
        font.bold: true
      }
      Text {
        width: parent.width
        textFormat: Text.PlainText
        wrapMode: Text.WordWrap
        text: root.backend && root.backend.profile
          ? root.t("keyboard.physical") + ": " + root.backend.profile.physicalLayout.name
            + "  ·  " + root.t("keyboard.systemLayout") + ": br,us"
          : root.t("keyboard.subtitle")
        color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.55)
        font.family: Style.font.family
        font.pixelSize: Style.font.bodySmall
      }
    }

    KmButton {
      id: fnButton
      anchors.verticalCenter: parent.verticalCenter
      primary: root.fnLayer
      text: root.fnLayer ? root.t("keyboard.fnSecondary") : root.t("keyboard.fnPrimary")
      onClicked: root.fnLayer = !root.fnLayer
    }
  }

  KeyboardView {
    id: keyboard
    width: root.width
    profile: root.backend ? root.backend.profile : null
    fnLayer: root.fnLayer
    selectedKeyId: root.selectedKey ? root.selectedKey.id : ""
    onKeyClicked: function(key) { root.selectedKey = key }
  }

  // Abre já mostrando a tecla pedida (payload) ou a primeira tecla especial
  // do perfil: é o que o usuário costuma querer configurar primeiro.
  property bool initialKeyApplied: false
  function preselectSpecialKey() {
    if (!root.backend || !root.backend.profile) return
    if (root.initialKeyId && !root.initialKeyApplied) {
      var wanted = KeyboardModel.keyById(root.backend.profile, root.initialKeyId)
      if (wanted) { root.initialKeyApplied = true; root.selectedKey = wanted; return }
    }
    if (root.selectedKey) return
    var keys = KeyboardModel.allKeys(root.backend.profile)
    for (var i = 0; i < keys.length; i++) {
      if (keys[i].special) { root.selectedKey = keys[i]; return }
    }
  }
  onInitialKeyIdChanged: {
    root.initialKeyApplied = false
    root.preselectSpecialKey()
  }
  Connections {
    target: root.backend
    function onProfileChanged() { root.preselectSpecialKey() }
  }
  Component.onCompleted: root.preselectSpecialKey()

  Text {
    width: parent.width
    textFormat: Text.PlainText
    wrapMode: Text.WordWrap
    text: root.t("keyboard.legend")
    color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.45)
    font.family: Style.font.family
    font.pixelSize: Style.font.bodySmall
    font.italic: true
  }

  // ---- layout do dispositivo ----------------------------------------------
  Row {
    width: parent.width
    spacing: Style.space(6)

    Text {
      anchors.verticalCenter: parent.verticalCenter
      textFormat: Text.PlainText
      text: root.t("keyboard.deviceLayout")
      color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.7)
      font.family: Style.font.family
      font.pixelSize: Style.font.bodySmall
    }
    KmButton {
      text: root.t("keyboard.layoutSystem")
      primary: root.backend && root.backend.layoutChoice === "system"
      onClicked: root.backend.setLayout("system")
    }
    KmButton {
      text: "US"
      primary: root.backend && root.backend.layoutChoice === "us"
      onClicked: root.backend.setLayout("us")
    }
    KmButton {
      text: "BR"
      primary: root.backend && root.backend.layoutChoice === "br"
      onClicked: root.backend.setLayout("br")
    }
  }

  Text {
    width: parent.width
    visible: root.backend && root.backend.layoutChoice !== "us"
    textFormat: Text.PlainText
    wrapMode: Text.WordWrap
    text: root.t("keyboard.layoutWarning")
    color: Commons.Color.urgent
    font.family: Style.font.family
    font.pixelSize: Style.font.bodySmall
  }
  Text {
    width: parent.width
    textFormat: Text.PlainText
    wrapMode: Text.WordWrap
    text: root.t("keyboard.layoutApplyHint")
    color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.45)
    font.family: Style.font.family
    font.pixelSize: Style.font.bodySmall
    font.italic: true
  }

  Rectangle {
    width: parent.width
    height: 1
    color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.12)
  }

  KeyInspector {
    width: root.width
    backend: root.backend
    strings: root.strings
    profile: root.backend ? root.backend.profile : null
    keyData: root.selectedKey
  }
}
