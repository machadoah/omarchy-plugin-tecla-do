import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons

// Estado e processos do plugin: descoberta de dispositivos, carregamento de
// perfil, atribuições, prévia/aplicação de binds, captura de eventos e probe
// HID++. A UI apenas lê propriedades e chama funções.
Item {
  id: root

  visible: false
  width: 0
  height: 0

  readonly property string pluginId: "io.github.machadoah.omarchy-plugin-tecla-do"

  function filePath(relative) {
    var url = Qt.resolvedUrl(relative).toString()
    return decodeURIComponent(url.replace(/^file:\/\//, ""))
  }
  readonly property string profilesDir: filePath("profiles")
  function scriptPath(name) { return filePath("backend/" + name) }

  // ---- estado ------------------------------------------------------------
  property var devices: []
  property var profiles: []
  property var hyprlandKeyboards: []
  property int selectedDevice: 0
  // Sessão de abertura: espera estado + descoberta para escolher o teclado
  // que o usuário estava usando por último.
  property bool stateReady: false
  property bool sessionPending: false
  property var profile: null
  property string activeProfileId: ""
  property var assignments: []
  property string payloadDevice: ""
  property string payloadProfileId: ""
  // Combinações aprendidas pelo gravador: keyId -> chord. Persistidas junto
  // com as atribuições para não precisar apertar a mesma tecla de novo.
  property var learnedChords: ({})
  // Layout aplicado ao dispositivo no bloco gerenciado: "system" (não mexe),
  // "us", "br" etc. O perfil do teclado recomenda um valor.
  property string layoutChoice: "system"
  // Variante XKB do layout (ex.: "intl" = US internacional com acentos mortos).
  property string layoutVariant: ""
  property bool layoutUserSet: false
  // Perfil pedido por payload (deep-link); tem precedência sobre a seleção
  // automática do primeiro dispositivo na descoberta.
  property string deepLinkProfile: ""
  property string previewText: ""
  property string statusText: ""
  property string statusKind: "info"
  property bool busy: false
  property var captureEvents: []
  property bool capturing: false
  property string captureInfo: ""
  property string hidppOutput: ""
  // Log da última captura (arquivo único por sessão; a captura via pkexec
  // roda como root e não pode ser morta pelo usuário, então ela expira sozinha).
  readonly property string captureLogBase: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/omarchy-keyboard-manager-capture"
  property string captureLogPath: ""
  // Pedido de captura feito por payload antes de a descoberta terminar.
  property bool pendingCapture: false
  property string pendingDeviceName: ""

  readonly property var selected: devices.length > 0 && selectedDevice >= 0 && selectedDevice < devices.length
    ? devices[selectedDevice] : null
  readonly property var selectedDeviceObj: selected

  function setStatus(text, kind) {
    statusText = text
    statusKind = kind || "info"
  }

  // ---- descoberta ----------------------------------------------------------
  function refreshDevices() {
    discoverProc.running = true
  }

  // Abre uma sessão: estado salvo + lista de dispositivos, e então seleciona
  // o teclado usado por último (ou o primeiro com perfil).
  function startSession() {
    sessionPending = true
    stateReady = false
    discoverProc.running = true
    loadStateProc.running = true
  }

  function tryApplyPreferred() {
    if (!sessionPending || !stateReady || devices.length === 0) return
    sessionPending = false
    var preferred = -1
    for (var i = 0; i < devices.length; i++) {
      if (payloadDevice && devices[i].hyprlandName === payloadDevice) { preferred = i; break }
    }
    if (preferred < 0) {
      for (var j = 0; j < devices.length; j++) if (devices[j].profileId) { preferred = j; break }
    }
    if (preferred < 0) preferred = 0
    selectDevice(preferred)
  }

  function handleDiscovery(text) {
    var data
    try { data = JSON.parse(String(text || "")) } catch (e) {
      setStatus("discover: resposta inválida", "error")
      return
    }
    var relevant = []
    var all = data.devices || []
    for (var i = 0; i < all.length; i++) {
      if (all[i].hasLetterKeys || all[i].profileId) relevant.push(all[i])
    }
    devices = relevant
    profiles = data.profiles || []
    hyprlandKeyboards = data.hyprlandKeyboards || []
    if (selectedDevice >= devices.length) selectedDevice = Math.max(0, devices.length - 1)
    if (deepLinkProfile) {
      var wanted = deepLinkProfile
      deepLinkProfile = ""
      sessionPending = false
      var found = -1
      for (var j = 0; j < devices.length; j++) if (devices[j].profileId === wanted) found = j
      if (found >= 0) selectDevice(found)
      else loadProfile(wanted)
    } else if (pendingDeviceName) {
      sessionPending = false
      selectPendingDevice()
    } else if (sessionPending) {
      tryApplyPreferred()
    }
    if (pendingCapture) { pendingCapture = false; startCapture() }
  }

  Process {
    id: discoverProc
    command: ["python3", root.scriptPath("discover.py"), "--profiles-dir", root.profilesDir]
    stdout: StdioCollector {
      onStreamFinished: root.handleDiscovery(this.text)
    }
    stderr: StdioCollector {
      onStreamFinished: if (this.text.trim()) root.setStatus(this.text.trim(), "error")
    }
  }

  // ---- seleção e perfil ----------------------------------------------------
  function selectDevice(index, userInitiated) {
    if (index < 0 || index >= devices.length) return
    selectedDevice = index
    var device = devices[index]
    var profileId = device.profileId || "generic-us"
    payloadDevice = device.hyprlandName || ""
    payloadProfileId = profileId
    if (profileId !== activeProfileId) layoutUserSet = false
    loadProfile(profileId)
    // Escolha explícita do usuário vira o teclado lembrado na próxima abertura.
    if (userInitiated && payloadDevice) persistState()
  }

  function loadProfile(profileId) {
    if (!profileId || profileId === activeProfileId && profile) return
    activeProfileId = profileId
    var entry = null
    for (var i = 0; i < profiles.length; i++) if (profiles[i].id === profileId) entry = profiles[i]
    var path = entry && entry.file ? entry.file : profilesDir + "/" + profileId + ".json"
    profile = null
    profileView.path = path
  }

  FileView {
    id: profileView
    path: ""
    watchChanges: true
    printErrors: false
    onLoaded: {
      try { root.profile = JSON.parse(text()); root.syncLayoutChoice() }
      catch (e) { root.setStatus("perfil inválido: " + e, "error") }
    }
    // Recarrega o perfil quando o JSON muda em disco (edição durante o uso).
    onFileChanged: {
      try { root.profile = JSON.parse(text()); root.syncLayoutChoice() }
      catch (e) { /* mantém o último perfil válido até o próximo load */ }
    }
    onLoadFailed: root.setStatus("não foi possível ler o perfil " + path, "error")
  }

  // Layout recomendado pelo perfil (ex.: US para um teclado de legendas US),
  // a menos que o usuário já tenha escolhido outro.
  function syncLayoutChoice() {
    if (layoutUserSet) return
    layoutChoice = profile && profile.layout && profile.layout.recommended
      ? String(profile.layout.recommended) : "system"
  }

  function setLayout(choice) {
    layoutUserSet = true
    layoutChoice = String(choice || "system")
    // A variante "intl" é do layout US; trocar de layout a descarta.
    if (layoutChoice !== "us") layoutVariant = ""
  }

  // Digitação fluida: US internacional, com acentos mortos (' + e = é).
  function setFluentTyping(enabled) {
    layoutVariant = enabled ? "intl" : ""
    if (enabled) {
      layoutChoice = "us"
      layoutUserSet = true
    }
    persistState()
  }

  // ---- atribuições ---------------------------------------------------------
  function loadState() {
    loadStateProc.running = true
  }

  function handleState(text) {
    var data
    try { data = JSON.parse(String(text || "")) } catch (e) { return }
    assignments = data.bindings || []
    learnedChords = data.learned || ({})
    if (data.device) payloadDevice = data.device
    if (data.profileId) payloadProfileId = data.profileId
    // Estado vazio é o padrão do backend: não deve sobrescrever o layout
    // recomendado pelo perfil do teclado.
    if (data.layout && data.device) { layoutChoice = String(data.layout); layoutUserSet = true }
    if (data.variant !== undefined && data.device) layoutVariant = String(data.variant)
    stateReady = true
    tryApplyPreferred()
  }

  function chordFor(keyId, fallback) {
    var learned = learnedChords ? learnedChords[keyId] : undefined
    return learned ? String(learned) : (fallback || "")
  }

  function rememberChord(keyId, chord) {
    if (!keyId || !chord) return
    var next = Object.assign({}, learnedChords)
    next[keyId] = String(chord)
    learnedChords = next
    if (payloadDevice) persistState()
  }

  // Grava o estado atual (atribuições, layout e combinações aprendidas).
  function persistState() {
    stateSaveProc.command = ["python3", scriptPath("apply_bindings.py"), "--save-state", "--payload", payloadJson()]
    stateSaveProc.running = true
  }

  Process {
    id: stateSaveProc
    stderr: StdioCollector { onStreamFinished: if (this.text.trim()) root.setStatus(this.text.trim(), "error") }
  }

  Process {
    id: loadStateProc
    command: ["python3", root.scriptPath("apply_bindings.py"), "--load-state"]
    stdout: StdioCollector { onStreamFinished: root.handleState(this.text) }
  }

  function stageBinding(binding) {
    var list = assignments.slice()
    var replaced = false
    for (var i = 0; i < list.length; i++) {
      if (list[i].keyId === binding.keyId) { list[i] = binding; replaced = true; break }
    }
    if (!replaced) list.push(binding)
    assignments = list
    setStatus("", "info")
  }

  function unstage(index) {
    var list = assignments.slice()
    list.splice(index, 1)
    assignments = list
  }

  function payloadJson() {
    return JSON.stringify({
      device: payloadDevice,
      profileId: payloadProfileId,
      layout: layoutChoice,
      variant: layoutVariant,
      learned: learnedChords,
      bindings: assignments
    })
  }

  // ---- prévia / aplicação ---------------------------------------------------
  function preview() {
    if (!payloadDevice) { setStatus("dispositivo sem nome no Hyprland", "error"); return }
    busy = true
    previewText = ""
    previewProc.command = ["python3", root.scriptPath("apply_bindings.py"), "--preview", "--payload", payloadJson()]
    previewProc.running = true
  }

  Process {
    id: previewProc
    stdout: StdioCollector { onStreamFinished: root.handlePreview(this.text) }
    onExited: root.busy = false
  }

  function handlePreview(text) {
    var data
    try { data = JSON.parse(String(text || "")) } catch (e) { setStatus("prévia inválida", "error"); return }
    if (!data.ok) { setStatus(data.error || "erro na prévia", "error"); return }
    previewText = data.block || ""
    var extra = ""
    if (data.conflicts && data.conflicts.length) {
      extra = " · " + data.conflicts.length + " conflito(s) de atalho"
      for (var i = 0; i < data.conflicts.length; i++) {
        var c = data.conflicts[i]
        extra += (i === 0 ? ": " : ", ") + c.key + " → " + c.description
      }
    }
    setStatus(data.changed ? "Prévia pronta" + extra : "Nada a mudar" + extra, data.conflicts && data.conflicts.length ? "error" : "ok")
  }

  function apply() {
    if (!payloadDevice) { setStatus("dispositivo sem nome no Hyprland", "error"); return }
    busy = true
    applyProc.command = ["python3", root.scriptPath("apply_bindings.py"), "--apply", "--payload", payloadJson()]
    applyProc.running = true
  }

  Process {
    id: applyProc
    stdout: StdioCollector { onStreamFinished: root.handleApplied(this.text) }
    onExited: root.busy = false
  }

  function handleApplied(text) {
    var data
    try { data = JSON.parse(String(text || "")) } catch (e) { setStatus("resposta inválida ao aplicar", "error"); return }
    if (!data.ok) {
      setStatus((data.error || "falha ao aplicar") + (data.rolledBack ? " · alterações desfeitas" : ""), "error")
      return
    }
    setStatus(data.message || "Aplicado", "ok")
    previewText = ""
  }

  function rollback() {
    busy = true
    rollbackProc.running = true
  }

  Process {
    id: rollbackProc
    command: ["python3", root.scriptPath("apply_bindings.py"), "--rollback"]
    stdout: StdioCollector { onStreamFinished: root.handleRollback(this.text) }
    onExited: root.busy = false
  }

  function handleRollback(text) {
    var data
    try { data = JSON.parse(String(text || "")) } catch (e) { setStatus("resposta inválida no rollback", "error"); return }
    if (data.ok) { setStatus(data.message || "Rollback concluído", "ok"); loadState() }
    else setStatus(data.error || "falha no rollback", "error")
  }

  // Binds ativos do Hyprland, para o inspetor mostrar o que a combinação faz hoje.
  property var activeBinds: []
  function loadBinds() { bindsProc.running = true }

  Process {
    id: bindsProc
    command: ["hyprctl", "binds", "-j"]
    stdout: StdioCollector {
      onStreamFinished: {
        try { root.activeBinds = JSON.parse(this.text) }
        catch (e) { root.activeBinds = [] }
      }
    }
  }

  // ---- configuração da barra ------------------------------------------------
  property string barSection: ""
  property string barShowLabel: "true"
  property string barLabelOverride: ""

  function readBarConfig(raw) {
    try {
      var config = JSON.parse(String(raw || "{}"))
      var layout = (config.bar && config.bar.layout) || {}
      for (var section in layout) {
        var items = layout[section] || []
        for (var i = 0; i < items.length; i++) {
          var entry = items[i]
          var id = typeof entry === "string" ? entry : (entry && entry.id)
          if (id !== pluginId) continue
          barSection = section
          barShowLabel = entry && entry.showLabel !== undefined ? String(entry.showLabel) : "true"
          barLabelOverride = entry && entry.labelOverride !== undefined ? String(entry.labelOverride) : ""
          return
        }
      }
      barSection = ""
    } catch (e) { /* config ilegível: mantém o último valor */ }
  }

  // O shell reescreve o shell.json; um cat sob demanda é mais confiável que
  // um watcher (o arquivo é substituído e o watch morreria).
  function reloadBarConfig() {
    if (!shellConfigProc.running) shellConfigProc.running = true
  }

  Process {
    id: shellConfigProc
    command: ["cat", Quickshell.env("HOME") + "/.config/omarchy/shell.json"]
    stdout: StdioCollector { onStreamFinished: root.readBarConfig(this.text) }
  }

  Timer {
    id: barConfigReloadTimer
    interval: 250
    onTriggered: root.reloadBarConfig()
  }

  Component.onCompleted: reloadBarConfig()

  property string lastBarCommand: ""
  function barSet(key, value) {
    lastBarCommand = key
    barCmdProc.command = ["omarchy", "bar", "set", pluginId, key, String(value)]
    barCmdProc.running = true
  }
  function barMove(section) {
    lastBarCommand = "section"
    barCmdProc.command = ["omarchy", "bar", "move", pluginId, "--section", section]
    barCmdProc.running = true
  }
  Process {
    id: barCmdProc
    stdout: StdioCollector {
      onStreamFinished: root.setStatus(this.text.trim() || "barra atualizada", "ok")
    }
    stderr: StdioCollector { onStreamFinished: if (this.text.trim()) root.setStatus(this.text.trim(), "error") }
    onExited: barConfigReloadTimer.restart()
  }

  // ---- guarda de teclado para gravação --------------------------------------
  // Enquanto o gravador está ativo, o Hyprland entra num submap vazio: os
  // atalhos globais param de consumir as combinações e o painel recebe tudo.
  property bool keyGuardActive: false

  function acquireKeyGuard() {
    if (keyGuardActive) return
    keyGuardActive = true
    submapEnterProc.running = true
  }

  function releaseKeyGuard() {
    if (!keyGuardActive) return
    keyGuardActive = false
    submapResetProc.running = true
  }

  Process {
    id: submapEnterProc
    command: ["hyprctl", "dispatch", "hl.dsp.submap(\"km-record\")"]
  }

  Process {
    id: submapResetProc
    command: ["hyprctl", "dispatch", "hl.dsp.submap(\"reset\")"]
  }

  // ---- captura de eventos ---------------------------------------------------
  function selectPendingDevice() {
    if (!pendingDeviceName) return
    for (var i = 0; i < devices.length; i++) {
      if (devices[i].hyprlandName === pendingDeviceName) {
        pendingDeviceName = ""
        selectDevice(i)
        return
      }
    }
  }

  // Captura por payload: {"capture": true, "device": "pebble-k380s"}.
  // Espera a descoberta terminar para saber o nó evdev do dispositivo.
  function requestCapture(deviceName) {
    if (deviceName) pendingDeviceName = String(deviceName)
    pendingCapture = true
    if (devices.length > 0) {
      selectPendingDevice()
      pendingCapture = false
      startCapture()
    }
  }

  function startCapture() {
    if (capturing) return
    if (!selected) { setStatus("nenhum dispositivo selecionado", "error"); return }
    captureEvents = []
    captureInfo = ""
    capturing = true
    captureLogPath = captureLogBase + "-" + Date.now() + ".log"
    var command = ["python3", scriptPath("capture.py"), "--event", selected.eventPath,
      "--device-name", selected.name, "--log", captureLogPath, "--seconds", "180"]
    if (!selected.eventAccessible) command = ["pkexec"].concat(command)
    captureProc.command = command
    captureProc.running = true
  }

  function stopCapture() {
    if (!capturing) return
    // Via pkexec o filho real é neto do processo: o SIGTERM pode não chegar
    // nele. A captura tem --seconds e expira sozinha; o log é por sessão.
    captureProc.running = false
    capturing = false
  }

  function clearCapture() { captureEvents = [] }

  function handleCaptureLine(line) {
    var event
    try { event = JSON.parse(String(line || "")) } catch (e) { return }
    if (event.error) {
      captureInfo = event.message || event.error
      setStatus(captureInfo, "error")
      return
    }
    if (event.hello) { captureInfo = event.message || ""; return }
    var list = captureEvents.slice()
    list.push(event)
    if (list.length > 300) list = list.slice(list.length - 300)
    captureEvents = list
  }

  Process {
    id: captureProc
    stdout: SplitParser { onRead: function(line) { root.handleCaptureLine(line) } }
    stderr: StdioCollector { onStreamFinished: if (this.text.trim()) root.setStatus(this.text.trim(), "error") }
    onExited: function(code) {
      root.capturing = false
      if (code !== 0 && code !== 130 && code !== 143) root.setStatus("captura encerrada (código " + code + ")", "info")
    }
  }

  // ---- HID++ ----------------------------------------------------------------
  function probeHidpp() {
    if (!selected || !selected.hidraw) { setStatus("dispositivo sem nó hidraw", "error"); return }
    hidppOutput = ""
    hidppProc.command = ["python3", scriptPath("hidpp.py"), "--hidraw", selected.hidraw.path, "--probe", "--controls"]
    hidppProc.running = true
  }

  Process {
    id: hidppProc
    stdout: StdioCollector { onStreamFinished: root.hidppOutput = this.text }
    stderr: StdioCollector { onStreamFinished: root.hidppOutput = (root.hidppOutput + "\n" + this.text).trim() }
  }

  // ---- atalhos de teclado da UI ----------------------------------------------
  function deviceStatusLine(device) {
    if (!device) return ""
    return device.vendorId + ":" + device.productId + " · " + device.transport + " · " + device.eventPath
  }
}
