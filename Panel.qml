import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Ui
import qs.Commons
import qs.Commons as Commons

// Keyboard Manager: gerenciador de teclados por dispositivo para o Omarchy.
// Plugin de tipo "panel", summonado com:
//   omarchy-shell shell toggle io.github.machadoah.omarchy-plugin-tecla-do
//
// A superfície é um layer-shell centralizado com foco de teclado (o mesmo
// padrão dos painéis nativos), e não uma janela comum: assim o painel recebe
// teclas mesmo quando summonado por atalho, sem clique.
Item {
  id: root

  readonly property string pluginId: "io.github.machadoah.omarchy-plugin-tecla-do"

  // Injetado pelo shell.
  property var shell: null
  property bool shown: false

  // Ciclo de vida do painel (contrato dos plugins kind: panel).
  function open(payloadJson) {
    shown = true
    kmBackend.startSession()
    kmBackend.loadBinds()
    // Payload opcional: {"profile": "logitech-k380s", "section": "keyboard"}
    if (payloadJson) {
      try {
        var payload = JSON.parse(String(payloadJson))
        if (payload && payload.profile) {
          kmBackend.deepLinkProfile = String(payload.profile)
          kmBackend.loadProfile(String(payload.profile))
        }
        if (payload && payload.key) initialKeyId = String(payload.key)
        if (payload && payload.section) {
          for (var i = 0; i < sectionsModel.length; i++)
            if (sectionsModel[i].id === payload.section) sectionIndex = i
        }
        if (payload && payload.capture) kmBackend.requestCapture(payload.device ? String(payload.device) : "")
      } catch (e) { /* payload inválido não impede abrir */ }
    }
    window.acquireFocus()
  }

  function close() {
    shown = false
    kmBackend.stopCapture()
    kmBackend.releaseKeyGuard()
  }

  // Fechamento iniciado pelo usuário: avisa o shell para manter o estado.
  function requestClose() {
    if (root.shell && typeof root.shell.hide === "function") root.shell.hide(root.pluginId)
    else root.shown = false
  }

  Backend { id: kmBackend }
  Commons.Translations { id: kmStrings; directory: Qt.resolvedUrl("i18n") }

  readonly property var sectionsModel: [
    { id: "devices", label: "section.devices" },
    { id: "keyboard", label: "section.keyboard" },
    { id: "functions", label: "section.functions" },
    { id: "shortcuts", label: "section.shortcuts" },
    { id: "diagnostics", label: "section.diagnostics" },
    { id: "profiles", label: "section.profiles" },
    { id: "settings", label: "section.settings" }
  ]
  property int sectionIndex: 0
  readonly property string section: sectionsModel[sectionIndex].id
  // Tecla pedida por payload: {"section":"keyboard","key":"f5"}.
  property string initialKeyId: ""

  function cycleSection(delta) {
    sectionIndex = (sectionIndex + delta + sectionsModel.length) % sectionsModel.length
  }

  function sectionComponent(id) {
    if (id === "devices") return devicesComponent
    if (id === "keyboard") return keyboardComponent
    if (id === "functions") return functionsComponent
    if (id === "shortcuts") return shortcutsComponent
    if (id === "diagnostics") return diagnosticsComponent
    if (id === "settings") return settingsComponent
    return profilesComponent
  }

  // ---- superfície ----------------------------------------------------------
  PanelWindow {
    id: window

    visible: root.shown
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    WlrLayershell.namespace: "io.github.machadoah.omarchy-plugin-tecla-do"
    WlrLayershell.layer: WlrLayer.Overlay
    // Enquanto aberto o painel quer todo o teclado (é modal e dirigido por
    // teclado). O prime curto em Exclusive seguido de OnDemand dos painéis da
    // barra não se mostrou confiável numa superfície centralizada: o foco
    // voltava para a janela anterior, então ficamos em Exclusive e fechamos
    // fora daqui (Esc, clique fora ou IPC).
    WlrLayershell.keyboardFocus: root.shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    function acquireFocus() {
      if (!root.shown) return
      Qt.callLater(function() {
        if (root.shown && focusScope) focusScope.forceActiveFocus()
      })
    }
    onBackingWindowVisibleChanged: if (backingWindowVisible) acquireFocus()

    // Clique fora do cartão fecha o painel.
    MouseArea {
      anchors.fill: parent
      acceptedButtons: Qt.AllButtons
      onClicked: root.requestClose()
    }

    BorderSurface {
      id: card
      anchors.centerIn: parent
      width: Math.min(Style.space(1000), Math.max(1, window.width - Style.gapsOut * 2))
      height: Math.min(Style.space(700), Math.max(1, window.height - Style.gapsOut * 2))
      color: Commons.Color.popups.background
      borderSpec: Border.surfaceSpec("popups", "border", Commons.Color.popups.border, Math.max(1, Style.space(2)))
      padding: Style.spacing.popupPadding
      radius: Style.cornerRadius

      MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }

      Item {
        id: holder
        anchors.fill: parent
        anchors.topMargin: card.contentTopInset
        anchors.bottomMargin: card.contentBottomInset
        anchors.leftMargin: card.contentLeftInset
        anchors.rightMargin: card.contentRightInset

        FocusScope {
          id: focusScope
          anchors.fill: parent
          focus: true

          Keys.onPressed: function(event) {
            if (event.key === Qt.Key_Escape) {
              root.requestClose()
              event.accepted = true
            } else if (event.key === Qt.Key_Tab && (event.modifiers & Qt.ControlModifier)) {
              root.cycleSection((event.modifiers & Qt.ShiftModifier) ? -1 : 1)
              event.accepted = true
            }
          }

          Row {
            anchors.fill: parent
            spacing: Style.space(16)

            // ---- navegação lateral ------------------------------------------
            Item {
              id: sidebar
              width: Style.space(170)
              height: parent.height

              Column {
                id: navColumn
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                spacing: Style.space(3)

                Repeater {
                  model: root.sectionsModel
                  delegate: Rectangle {
                    id: navItem
                    property bool active: index === root.sectionIndex
                    width: navColumn.width
                    height: Style.space(34)
                    radius: Style.cornerRadius
                    color: active
                      ? Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.16)
                      : navMouse.containsMouse
                        ? Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.08)
                        : "transparent"

                    Rectangle {
                      width: Style.space(3)
                      height: parent.height - Style.space(12)
                      anchors.verticalCenter: parent.verticalCenter
                      radius: width / 2
                      color: Commons.Color.accent
                      visible: navItem.active
                    }
                    Text {
                      anchors.left: parent.left
                      anchors.leftMargin: Style.space(12)
                      anchors.verticalCenter: parent.verticalCenter
                      textFormat: Text.PlainText
                      text: kmStrings.t(modelData.label)
                      color: navItem.active ? Commons.Color.foreground
                        : Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.65)
                      font.family: Style.font.family
                      font.pixelSize: Style.font.body
                      font.bold: navItem.active
                    }
                    MouseArea {
                      id: navMouse
                      anchors.fill: parent
                      hoverEnabled: true
                      cursorShape: Qt.PointingHandCursor
                      onClicked: root.sectionIndex = index
                    }
                  }
                }

                Item { width: 1; height: Style.space(10) }

                Text {
                  width: parent.width
                  textFormat: Text.PlainText
                  wrapMode: Text.WordWrap
                  text: kmStrings.t("panel.footerHint")
                  color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.35)
                  font.family: Style.font.family
                  font.pixelSize: Style.font.bodySmall
                }
              }

              Column {
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                spacing: Style.space(6)

                KmButton {
                  width: parent.width
                  primary: true
                  text: kmStrings.t("panel.saveAll")
                  disabled: kmBackend.busy || kmBackend.assignments.length === 0
                  onClicked: kmBackend.apply()
                }

                Text {
                  width: parent.width
                  visible: text !== ""
                  textFormat: Text.PlainText
                  wrapMode: Text.WordWrap
                  text: kmBackend.statusText
                  color: kmBackend.statusKind === "error" ? Commons.Color.urgent
                    : kmBackend.statusKind === "ok" ? Commons.Color.accent
                    : Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.55)
                  font.family: Style.font.family
                  font.pixelSize: Style.font.bodySmall
                }
              }
            }

            Rectangle {
              id: separator
              width: 1
              height: parent.height
              color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.12)
            }

            // ---- conteúdo ----------------------------------------------------
            Flickable {
              id: contentScroll
              width: parent.width - sidebar.width - separator.width - parent.spacing * 2
              height: parent.height
              contentHeight: contentLoader.item ? contentLoader.item.implicitHeight : 0
              clip: true
              boundsBehavior: Flickable.StopAtBounds

              Loader {
                id: contentLoader
                width: contentScroll.width
                sourceComponent: root.sectionComponent(root.section)
              }
            }
          }
        }
      }
    }
  }

  Component {
    id: devicesComponent
    SectionDevices { backend: kmBackend; strings: kmStrings }
  }
  Component {
    id: keyboardComponent
    SectionKeyboard { backend: kmBackend; strings: kmStrings; initialKeyId: root.initialKeyId }
  }
  Component {
    id: functionsComponent
    SectionFunctions { backend: kmBackend; strings: kmStrings }
  }
  Component {
    id: shortcutsComponent
    SectionShortcuts { backend: kmBackend; strings: kmStrings }
  }
  Component {
    id: diagnosticsComponent
    SectionDiagnostics { backend: kmBackend; strings: kmStrings }
  }
  Component {
    id: profilesComponent
    SectionProfiles { backend: kmBackend; strings: kmStrings }
  }
  Component {
    id: settingsComponent
    SectionSettings { backend: kmBackend; strings: kmStrings }
  }
}
