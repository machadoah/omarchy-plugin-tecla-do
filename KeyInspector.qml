import QtQuick
import qs.Commons
import qs.Commons as Commons
import "models/Actions.js" as Actions
import "models/KeyboardModel.js" as KeyboardModel
import "models/Chord.js" as Chord

// Detalhe da tecla selecionada: comportamento atual, classificação e escolha
// de uma ação para (re)mapear.
Column {
  id: root

  property var backend: null
  property var strings: null
  property var profile: null
  property var keyData: null

  readonly property var special: KeyboardModel.specialFor(profile, keyData)
  property string selectedActionId: ""
  property string customCommand: ""
  property string trigger: ""
  property string errorText: ""
  // Gravação da combinação direto no painel (sem root): quando a tecla não tem
  // evento conhecido, começa sozinha.
  property bool recording: false
  property string recordStatus: ""

  function startRecording() {
    if (!root.keyData) return
    root.recording = true
    root.recordStatus = ""
    if (root.backend) root.backend.acquireKeyGuard()
    recorder.forceActiveFocus()
    recordTimeout.restart()
  }

  function stopRecording() {
    if (!root.recording) return
    root.recording = false
    recordTimeout.stop()
    if (root.backend) root.backend.releaseKeyGuard()
  }

  Component.onDestruction: if (root.backend) root.backend.releaseKeyGuard()

  width: parent ? parent.width : 0
  spacing: Style.space(8)

  function defaultTrigger() {
    if (!root.keyData) return ""
    var sp = KeyboardModel.specialFor(root.profile, root.keyData)
    var fallback = root.keyData.send || (sp && sp.sendGuess) || ""
    // Combinações já aprendidas pelo gravador têm prioridade.
    return root.backend ? root.backend.chordFor(root.keyData.id, fallback) : fallback
  }

  // O que a combinação atual já faz no Hyprland (diagnóstico automático):
  // compara modificadores e tecla com os binds ativos.
  readonly property var matchingBinds: {
    if (!root.trigger || !root.backend) return []
    var mods = 0
    var key = ""
    var parts = root.trigger.split("+")
    for (var i = 0; i < parts.length; i++) {
      var token = parts[i].trim()
      var upper = token.toUpperCase()
      if (upper === "SUPER") mods |= 64
      else if (upper === "CTRL" || upper === "CONTROL") mods |= 4
      else if (upper === "ALT") mods |= 8
      else if (upper === "SHIFT") mods |= 1
      else key = token
    }
    var out = []
    var list = root.backend.activeBinds || []
    for (var j = 0; j < list.length; j++) {
      var bind = list[j]
      if (String(bind.key || "").toLowerCase() !== key.toLowerCase()) continue
      if (Number(bind.modmask || 0) !== mods) continue
      out.push(String(bind.description || bind.dispatcher || bind.key))
    }
    return out
  }

  onKeyDataChanged: {
    trigger = defaultTrigger()
    var sp = KeyboardModel.specialFor(root.profile, root.keyData)
    selectedActionId = root.keyData && root.keyData.defaultAction
      ? root.keyData.defaultAction
      : sp && sp.defaultAction ? sp.defaultAction : ""
    customCommand = ""
    errorText = ""
    // Tecla sem evento conhecido: grava a combinação na hora.
    if (trigger === "") Qt.callLater(root.startRecording)
    else root.stopRecording()
  }

  Text {
    width: parent.width
    textFormat: Text.PlainText
    visible: root.keyData !== null
    text: root.keyData
      ? root.strings.t("inspector.title").arg(String(KeyboardModel.keyTitle(root.keyData)))
      : ""
    color: Commons.Color.foreground
    font.family: Style.font.family
    font.pixelSize: Style.font.subtitle
    font.bold: true
  }

  Text {
    width: parent.width
    textFormat: Text.PlainText
    visible: root.keyData === null
    text: root.strings ? root.strings.t("inspector.empty") : ""
    color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.55)
    font.family: Style.font.family
    font.pixelSize: Style.font.bodySmall
    wrapMode: Text.WordWrap
  }

  // ---- tecla especial: comportamento observado ---------------------------
  Rectangle {
    width: parent.width
    visible: root.special !== null
    implicitHeight: specialColumn.implicitHeight + Style.space(16)
    radius: Style.cornerRadius
    color: Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.08)
    border.width: 1
    border.color: Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.35)

    Column {
      id: specialColumn
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.top: parent.top
      anchors.margins: Style.space(8)
      spacing: Style.space(3)
      visible: root.special !== null

      Text {
        textFormat: Text.PlainText
        text: root.special ? (root.special.icon + "  " + root.special.name) : ""
        color: Commons.Color.foreground
        font.family: Style.font.family
        font.pixelSize: Style.font.bodySmall
        font.bold: true
      }
      Text {
        width: parent.width
        textFormat: Text.PlainText
        wrapMode: Text.WordWrap
        text: root.special ? root.strings.t("inspector.observed") + ": " + root.special.observed : ""
        color: Commons.Color.foreground
        font.family: Style.font.family
        font.pixelSize: Style.font.bodySmall
      }
      Text {
        width: parent.width
        textFormat: Text.PlainText
        wrapMode: Text.WordWrap
        text: root.special && root.special.sendGuess
          ? root.strings.t("inspector.send") + ": " + root.special.sendGuess
          : root.strings.t("inspector.sendUnknown")
        color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.7)
        font.family: Style.font.family
        font.pixelSize: Style.font.bodySmall
      }
      Text {
        width: parent.width
        textFormat: Text.PlainText
        wrapMode: Text.WordWrap
        text: root.special ? root.strings.t("inspector.desired") + ": " + root.special.desired : ""
        color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.7)
        font.family: Style.font.family
        font.pixelSize: Style.font.bodySmall
      }
      Text {
        textFormat: Text.PlainText
        text: root.special ? root.strings.t(KeyboardModel.statusKey(root.special)) : ""
        color: Commons.Color.accent
        font.family: Style.font.family
        font.pixelSize: Style.font.bodySmall
        font.italic: true
      }
      Text {
        width: parent.width
        textFormat: Text.PlainText
        wrapMode: Text.WordWrap
        text: root.special ? root.strings.t(KeyboardModel.classificationKey(root.special)) : ""
        color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.55)
        font.family: Style.font.family
        font.pixelSize: Style.font.bodySmall
      }
    }
  }

  Text {
    width: parent.width
    visible: root.keyData !== null && root.keyData.native === true
    textFormat: Text.PlainText
    wrapMode: Text.WordWrap
    text: root.strings ? root.strings.t("inspector.nativeKey") : ""
    color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.55)
    font.family: Style.font.family
    font.pixelSize: Style.font.bodySmall
    font.italic: true
  }

  // ---- combinação de tecla ------------------------------------------------
  Text {
    width: parent.width
    visible: root.keyData !== null
    textFormat: Text.PlainText
    text: root.strings ? root.strings.t("inspector.trigger") : ""
    color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.7)
    font.family: Style.font.family
    font.pixelSize: Style.font.bodySmall
  }

  Row {
    width: parent.width
    spacing: Style.space(6)
    visible: root.keyData !== null

    Rectangle {
      width: parent.width - recordButton.width - parent.spacing
      height: Style.space(28)
      radius: Style.cornerRadius
      color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.06)
      border.width: 1
      border.color: root.recording
        ? Commons.Color.accent
        : Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.18)

      TextInput {
        id: triggerInput
        anchors.fill: parent
        anchors.leftMargin: Style.space(8)
        anchors.rightMargin: Style.space(8)
        verticalAlignment: TextInput.AlignVCenter
        enabled: !root.recording
        text: root.trigger
        color: Commons.Color.foreground
        font.family: Style.font.family
        font.pixelSize: Style.font.bodySmall
        selectByMouse: true
        onTextEdited: root.trigger = text
        // Clicar no campo já grava: sem isso, pressionar a combinação
        // enquanto o campo está focado dispararia o atalho global.
        onActiveFocusChanged: if (activeFocus && !root.recording) root.startRecording()
      }
      Text {
        anchors.left: parent.left
        anchors.leftMargin: Style.space(8)
        anchors.verticalCenter: parent.verticalCenter
        visible: root.recording
        textFormat: Text.PlainText
        text: root.strings ? root.strings.t("inspector.recording") : ""
        color: Commons.Color.accent
        font.family: Style.font.family
        font.pixelSize: Style.font.bodySmall
      }
    }

    KmButton {
      id: recordButton
      primary: root.recording
      text: root.recording
        ? (root.strings ? root.strings.t("inspector.recordStop") : "Stop")
        : (root.strings ? root.strings.t("inspector.record") : "Record")
      onClicked: root.recording ? root.stopRecording() : root.startRecording()
    }
  }

  // Diagnóstico automático: o que esta combinação já faz no Hyprland.
  Text {
    width: parent.width
    visible: root.trigger !== ""
    textFormat: Text.PlainText
    wrapMode: Text.WordWrap
    text: root.matchingBinds.length > 0
      ? root.strings.t("inspector.currently") + ": " + root.matchingBinds.join("  ·  ")
      : root.strings.t("inspector.currentlyNone")
    color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.6)
    font.family: Style.font.family
    font.pixelSize: Style.font.bodySmall
  }

  Text {
    width: parent.width
    visible: root.keyData !== null && !root.recording && root.recordStatus !== ""
    textFormat: Text.PlainText
    wrapMode: Text.WordWrap
    text: root.recordStatus
    color: Commons.Color.urgent
    font.family: Style.font.family
    font.pixelSize: Style.font.bodySmall
  }

  // Recebe as teclas enquanto grava. Fica no topo da cadeia de foco apenas
  // durante a gravação; Esc cancela sem fechar o painel.
  Item {
    id: recorder
    width: 0
    height: 0
    focus: root.recording
    // Perder o foco (clique em outro campo) encerra a gravação e libera o submap.
    onActiveFocusChanged: if (!activeFocus && root.recording) root.stopRecording()
    Keys.priority: Keys.BeforeItem
    Keys.onPressed: function(event) {
      if (!root.recording) return
      if (event.key === Qt.Key_Escape) {
        root.stopRecording()
        event.accepted = true
        return
      }
      // Ctrl+Tab continua trocando de seção durante a gravação.
      if (event.key === Qt.Key_Tab && (event.modifiers & Qt.ControlModifier)) {
        root.stopRecording()
        return
      }
      var chord = Chord.chordFromEvent(event)
      if (chord) {
        root.trigger = chord
        if (root.backend) root.backend.rememberChord(root.keyData.id, chord)
        root.stopRecording()
      } else if (!Chord.isModifierKey(event.key)) {
        root.recordStatus = root.strings.t("inspector.recordUnknown")
        recordTimeout.restart()
      }
      event.accepted = true
    }
  }

  Timer {
    id: recordTimeout
    interval: 6000
    onTriggered: {
      if (!root.recording) return
      root.recordStatus = root.strings.t("inspector.recordTimeout")
      root.stopRecording()
    }
  }

  // ---- catálogo de ações ---------------------------------------------------
  Text {
    width: parent.width
    visible: root.keyData !== null
    textFormat: Text.PlainText
    text: root.strings ? root.strings.t("inspector.action") : ""
    color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.7)
    font.family: Style.font.family
    font.pixelSize: Style.font.bodySmall
  }

  Repeater {
    model: Actions.groups()
    delegate: Column {
      property var group: modelData
      width: root.width
      spacing: Style.space(2)

      Text {
        textFormat: Text.PlainText
        text: root.strings ? root.strings.t(group.categoryKey) : ""
        color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.45)
        font.family: Style.font.family
        font.pixelSize: Style.font.bodySmall
      }

      Repeater {
        model: group.items
        delegate: Rectangle {
          property var action: modelData
          width: root.width
          height: Style.space(24)
          radius: Math.max(3, Style.cornerRadius / 2)
          color: root.selectedActionId === action.id
            ? Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.22)
            : actionMouse.containsMouse
              ? Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.08)
              : "transparent"

          Text {
            anchors.left: parent.left
            anchors.right: nativeBadge.left
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText
            elide: Text.ElideRight
            text: root.strings ? root.strings.t(action.nameKey) : action.id
            color: Commons.Color.foreground
            font.family: Style.font.family
            font.pixelSize: Style.font.bodySmall
          }
          Text {
            id: nativeBadge
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            visible: !!action.native
            textFormat: Text.PlainText
            text: root.strings ? root.strings.t("inspector.nativeBadge") : "native"
            color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.45)
            font.family: Style.font.family
            font.pixelSize: Style.font.bodySmall
            font.italic: true
          }
          MouseArea {
            id: actionMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
              root.selectedActionId = action.id
              root.errorText = ""
            }
          }
        }
      }
    }
  }

  // ---- comando personalizado ----------------------------------------------
  Rectangle {
    width: parent.width
    height: Style.space(28)
    visible: root.selectedActionId === "custom" || root.selectedActionId === "custom.sendShortcut"
    radius: Style.cornerRadius
    color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.06)
    border.width: 1
    border.color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.18)

    TextInput {
      anchors.fill: parent
      anchors.leftMargin: Style.space(8)
      anchors.rightMargin: Style.space(8)
      verticalAlignment: TextInput.AlignVCenter
      text: root.customCommand
      color: Commons.Color.foreground
      font.family: Style.font.family
      font.pixelSize: Style.font.bodySmall
      selectByMouse: true
      onTextEdited: root.customCommand = text
      clip: true
    }
  }

  // ---- aviso e adição ------------------------------------------------------
  Text {
    width: parent.width
    visible: root.selectedActionId === "custom.sendShortcut"
    textFormat: Text.PlainText
    wrapMode: Text.WordWrap
    text: root.strings ? root.strings.t("inspector.sendHint") : ""
    color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.55)
    font.family: Style.font.family
    font.pixelSize: Style.font.bodySmall
  }

  Text {
    width: parent.width
    // Só letras/dígitos isolados são consumidos na digitação normal.
    visible: /^[A-Za-z0-9]$/.test(root.trigger)
    textFormat: Text.PlainText
    wrapMode: Text.WordWrap
    text: root.strings ? root.strings.t("inspector.noModifierWarning") : ""
    color: Commons.Color.urgent
    font.family: Style.font.family
    font.pixelSize: Style.font.bodySmall
  }

  Text {
    width: parent.width
    visible: root.errorText !== ""
    textFormat: Text.PlainText
    wrapMode: Text.WordWrap
    text: root.errorText
    color: Commons.Color.urgent
    font.family: Style.font.family
    font.pixelSize: Style.font.bodySmall
  }

  KmButton {
    visible: root.keyData !== null
    primary: true
    disabled: root.selectedActionId === ""
    text: root.strings ? root.strings.t("inspector.add") : ""
    onClicked: {
      var action = Actions.byId(root.selectedActionId)
      if (!action) { root.errorText = root.strings.t("inspector.error.action-required"); return }
      if (root.trigger === "") { root.errorText = root.strings.t("inspector.unknownChord"); return }
      var binding = Actions.bindingFor(action, root.trigger, root.keyData.id, root.strings.t(action.nameKey), root.customCommand)
      if (binding.error) { root.errorText = root.strings.t("inspector.error." + binding.error); return }
      root.errorText = ""
      root.backend.stageBinding(binding)
      root.backend.setStatus(root.strings.t("inspector.staged"), "ok")
    }
  }
}
