import QtQuick
import qs.Commons
import qs.Commons as Commons

// Seção Settings: preferências do widget da barra, posição e dados do plugin.
Column {
  id: root

  property var backend: null
  property var strings: null

  function t(key) { return root.strings ? root.strings.t(key) : key }
  function isOn(value) { return String(value).toLowerCase() !== "false" }

  readonly property var sectionsList: ["left", "centerBegin", "center", "centerEnd", "right"]

  width: parent ? parent.width : 0
  spacing: Style.space(10)

  Text {
    textFormat: Text.PlainText
    text: root.t("settings.title")
    color: Commons.Color.foreground
    font.family: Style.font.family
    font.pixelSize: Style.font.subtitle
    font.bold: true
  }
  Text {
    width: parent.width
    textFormat: Text.PlainText
    wrapMode: Text.WordWrap
    text: root.t("settings.subtitle")
    color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.55)
    font.family: Style.font.family
    font.pixelSize: Style.font.bodySmall
  }

  // ---- widget da barra -----------------------------------------------------
  Text {
    textFormat: Text.PlainText
    text: root.t("settings.barWidget")
    color: Commons.Color.foreground
    font.family: Style.font.family
    font.pixelSize: Style.font.body
    font.bold: true
  }

  Row {
    width: parent.width
    spacing: Style.space(6)
    Text {
      anchors.verticalCenter: parent.verticalCenter
      width: Style.space(170)
      textFormat: Text.PlainText
      text: root.t("settings.showLabel")
      color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.7)
      font.family: Style.font.family
      font.pixelSize: Style.font.bodySmall
    }
    KmButton {
      text: root.t("settings.on")
      primary: root.backend && root.isOn(root.backend.barShowLabel)
      onClicked: root.backend.barSet("showLabel", "true")
    }
    KmButton {
      text: root.t("settings.off")
      primary: root.backend && !root.isOn(root.backend.barShowLabel)
      onClicked: root.backend.barSet("showLabel", "false")
    }
  }

  Row {
    width: parent.width
    spacing: Style.space(6)
    Text {
      anchors.verticalCenter: parent.verticalCenter
      width: Style.space(170)
      textFormat: Text.PlainText
      text: root.t("settings.labelOverride")
      color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.7)
      font.family: Style.font.family
      font.pixelSize: Style.font.bodySmall
    }
    Rectangle {
      width: parent.width - Style.space(170) - saveLabel.width - clearLabel.width - parent.spacing * 3
      height: Style.space(28)
      radius: Style.cornerRadius
      color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.06)
      border.width: 1
      border.color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.18)

      TextInput {
        id: labelInput
        anchors.fill: parent
        anchors.leftMargin: Style.space(8)
        anchors.rightMargin: Style.space(8)
        verticalAlignment: TextInput.AlignVCenter
        text: root.backend ? root.backend.barLabelOverride : ""
        color: Commons.Color.foreground
        font.family: Style.font.family
        font.pixelSize: Style.font.bodySmall
        selectByMouse: true
        clip: true
      }
    }
    KmButton {
      id: saveLabel
      text: root.t("settings.save")
      onClicked: root.backend.barSet("labelOverride", labelInput.text.trim())
    }
    KmButton {
      id: clearLabel
      text: root.t("settings.clear")
      onClicked: { labelInput.text = ""; root.backend.barSet("labelOverride", "") }
    }
  }

  // ---- posição na barra ----------------------------------------------------
  Text {
    textFormat: Text.PlainText
    text: root.t("settings.placement")
    color: Commons.Color.foreground
    font.family: Style.font.family
    font.pixelSize: Style.font.body
    font.bold: true
  }
  Text {
    width: parent.width
    textFormat: Text.PlainText
    wrapMode: Text.WordWrap
    text: root.t("settings.currentSection") + ": "
      + (root.backend && root.backend.barSection
        ? root.t("settings.section." + root.backend.barSection)
        : root.t("settings.notOnBar"))
    color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.7)
    font.family: Style.font.family
    font.pixelSize: Style.font.bodySmall
  }

  Row {
    spacing: Style.space(6)
    Repeater {
      model: root.sectionsList
      delegate: KmButton {
        text: root.t("settings.section." + modelData)
        primary: root.backend && root.backend.barSection === modelData
        onClicked: root.backend.barMove(modelData)
      }
    }
  }

  // ---- digitação ----------------------------------------------------------
  Text {
    textFormat: Text.PlainText
    text: root.t("settings.typing")
    color: Commons.Color.foreground
    font.family: Style.font.family
    font.pixelSize: Style.font.body
    font.bold: true
  }

  Row {
    width: parent.width
    spacing: Style.space(6)
    Text {
      anchors.verticalCenter: parent.verticalCenter
      width: Style.space(170)
      textFormat: Text.PlainText
      text: root.t("settings.fluentTyping")
      color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.7)
      font.family: Style.font.family
      font.pixelSize: Style.font.bodySmall
    }
    KmButton {
      text: root.t("settings.on")
      primary: root.backend && root.backend.layoutVariant === "intl"
      onClicked: root.backend.setFluentTyping(true)
    }
    KmButton {
      text: root.t("settings.off")
      primary: root.backend && root.backend.layoutVariant !== "intl"
      onClicked: root.backend.setFluentTyping(false)
    }
  }

  Text {
    width: parent.width
    textFormat: Text.PlainText
    wrapMode: Text.WordWrap
    text: root.t("settings.fluentHint")
    color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.55)
    font.family: Style.font.family
    font.pixelSize: Style.font.bodySmall
  }

  // ---- dados --------------------------------------------------------------
  Text {
    textFormat: Text.PlainText
    text: root.t("settings.data")
    color: Commons.Color.foreground
    font.family: Style.font.family
    font.pixelSize: Style.font.body
    font.bold: true
  }
  Text {
    width: parent.width
    textFormat: Text.PlainText
    wrapMode: Text.WordWrap
    text: "• " + root.t("settings.assignmentsFile") + ": ~/.config/omarchy/omarchy-plugin-tecla-do/assignments.json\n"
      + "• " + root.t("settings.backups") + ": ~/.config/omarchy/omarchy-plugin-tecla-do/backups/\n"
      + "• " + root.t("settings.captureLogs") + ": " + (root.backend ? root.backend.captureLogBase : "") + "-*.log"
    color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.55)
    font.family: "monospace"
    font.pixelSize: Style.font.bodySmall
  }

  Text {
    width: parent.width
    visible: text !== ""
    textFormat: Text.PlainText
    wrapMode: Text.WordWrap
    text: root.backend ? root.backend.statusText : ""
    color: root.backend && root.backend.statusKind === "error" ? Commons.Color.urgent : Commons.Color.accent
    font.family: Style.font.family
    font.pixelSize: Style.font.bodySmall
  }
}
