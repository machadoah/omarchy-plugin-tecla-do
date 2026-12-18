import QtQuick
import Quickshell.Io
import qs.Ui
import qs.Commons

// Botão da barra que abre o painel do Keyboard Manager.
// Mostra o glifo de teclado e, opcionalmente, o nome curto do teclado
// conectado (ex.: "K380s US") descoberto a partir do perfil do dispositivo.
BarWidget {
  id: root
  moduleName: "io.github.machadoah.omarchy-plugin-tecla-do"

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  // Nome curto do primeiro teclado conectado com perfil conhecido.
  property string detectedLabel: ""

  readonly property string label: !settingBool("showLabel", true)
    ? ""
    : (setting("labelOverride", "") || detectedLabel)

  // shell.json guarda os valores como texto: "false" precisa virar false.
  function settingBool(name, fallback) {
    var value = setting(name, fallback)
    if (typeof value === "boolean") return value
    var text = String(value).toLowerCase()
    if (text === "true" || text === "1" || text === "on") return true
    if (text === "false" || text === "0" || text === "off") return false
    return fallback
  }

  function filePath(relative) {
    var url = Qt.resolvedUrl(relative).toString()
    return decodeURIComponent(url.replace(/^file:\/\//, ""))
  }

  Process {
    id: discoverProc
    command: ["python3", root.filePath("backend/discover.py"), "--profiles-dir", root.filePath("profiles")]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          var data = JSON.parse(this.text)
          var devices = data.devices || []
          // Preferência: teclado com perfil (ex.: K380s); senão o primeiro
          // teclado de digitação, rotulado como genérico com o layout ativo.
          var chosen = null
          for (var i = 0; i < devices.length; i++) {
            if (devices[i].profileShortName) { chosen = devices[i]; break }
          }
          if (!chosen) {
            for (var j = 0; j < devices.length; j++) {
              if (devices[j].hasLetterKeys) { chosen = devices[j]; break }
            }
          }
          root.detectedLabel = chosen ? root.deviceLabel(chosen) : ""
        } catch (e) { /* sem nome detectado: fica só o ícone */ }
      }
    }
  }
  Component.onCompleted: discoverProc.running = true

  // Código do layout efetivo do teclado (ex.: "br,us" -> ABNT2, "us" -> US).
  function layoutLabel(device) {
    var active = String(device.activeLayout || "").split(",")[0].trim().toLowerCase()
    if (active === "br") return "ABNT2"
    if (active) return active.toUpperCase()
    return String(device.profileLayoutCode || "").toUpperCase()
  }

  function deviceLabel(device) {
    var name = device.profileShortName || (device.hasLetterKeys ? "Generic" : "")
    if (!name) return ""
    var layout = layoutLabel(device)
    return layout ? name + " " + layout : name
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "󰌌" + (root.label ? " " + root.label : "")
    tooltipText: strings.t("app.title")
    onPressed: function(mouseButton) {
      if (!root.bar) return
      if (!root.bar.shell || typeof root.bar.shell.toggle !== "function"
          || !root.bar.shell.toggle("io.github.machadoah.omarchy-plugin-tecla-do", "{}"))
        root.bar.run("omarchy-shell shell toggle io.github.machadoah.omarchy-plugin-tecla-do")
    }
  }
}
