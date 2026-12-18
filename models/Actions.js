.pragma library

// Catálogo de ações que uma tecla pode executar.
// nameKey/categoryKey apontam para os catálogos i18n do plugin.
// "native": já funciona no Omarchy sem remapeamento.

var catalog = [
  {
    id: "omarchy.emoji",
    nameKey: "action.emoji",
    categoryKey: "category.omarchy",
    type: "exec",
    command: "omarchy-shell shell toggle omarchy.emojis"
  },
  {
    id: "omarchy.screenshot",
    nameKey: "action.screenshot",
    categoryKey: "category.omarchy",
    type: "exec",
    command: "omarchy-capture-screenshot"
  },
  {
    id: "omarchy.clipboard",
    nameKey: "action.clipboard",
    categoryKey: "category.omarchy",
    type: "exec",
    command: "omarchy-shell shell toggle omarchy.clipboard"
  },
  {
    id: "omarchy.menu",
    nameKey: "action.menu",
    categoryKey: "category.omarchy",
    type: "exec",
    command: "omarchy-shell shell toggle omarchy.menu"
  },
  {
    id: "modifier.altgr",
    nameKey: "action.altgr",
    categoryKey: "category.modifier",
    type: "hold",
    press: "wtype -P ISO_Level3_Shift",
    release: "wtype -p ISO_Level3_Shift"
  },
  {
    id: "modifier.ctrl",
    nameKey: "action.ctrl",
    categoryKey: "category.modifier",
    type: "hold",
    press: "wtype -P Control_L",
    release: "wtype -p Control_L"
  },
  {
    id: "modifier.alt",
    nameKey: "action.alt",
    categoryKey: "category.modifier",
    type: "hold",
    press: "wtype -P Alt_L",
    release: "wtype -p Alt_L"
  },
  {
    id: "modifier.super",
    nameKey: "action.super",
    categoryKey: "category.modifier",
    type: "hold",
    press: "wtype -P Super_L",
    release: "wtype -p Super_L"
  },
  {
    id: "media.playpause",
    nameKey: "action.playpause",
    categoryKey: "category.media",
    type: "exec",
    native: true,
    command: "playerctl play-pause"
  },
  {
    id: "media.volumeup",
    nameKey: "action.volumeup",
    categoryKey: "category.media",
    type: "exec",
    native: true,
    command: "wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%+"
  },
  {
    id: "media.volumedown",
    nameKey: "action.volumedown",
    categoryKey: "category.media",
    type: "exec",
    native: true,
    command: "wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"
  },
  {
    id: "media.mute",
    nameKey: "action.mute",
    categoryKey: "category.media",
    type: "exec",
    native: true,
    command: "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"
  },
  {
    id: "app.superwhisper",
    nameKey: "action.superwhisper",
    categoryKey: "category.app",
    type: "hold",
    press: "superwhisper start",
    release: "superwhisper stop"
  },
  {
    id: "system.workspace-layout",
    nameKey: "action.workspaceLayout",
    categoryKey: "category.system",
    type: "exec",
    command: "omarchy-hyprland-workspace-layout-toggle"
  },
  {
    id: "system.workspace-layout-back",
    nameKey: "action.workspaceLayoutBack",
    categoryKey: "category.system",
    type: "exec",
    command: "omarchy-hyprland-workspace-layout-toggle back"
  },
  {
    id: "app.terminal",
    nameKey: "action.terminal",
    categoryKey: "category.app",
    type: "exec",
    command: "omarchy-launch-terminal"
  },
  {
    id: "custom.sendShortcut",
    nameKey: "action.sendShortcut",
    categoryKey: "category.custom",
    type: "send"
  },
  {
    id: "custom",
    nameKey: "action.custom",
    categoryKey: "category.custom",
    type: "custom"
  }
]

function byId(id) {
  for (var i = 0; i < catalog.length; i++) if (catalog[i].id === id) return catalog[i]
  return null
}

function groups() {
  var order = ["category.omarchy", "category.modifier", "category.media", "category.app", "category.system", "category.custom"]
  var out = []
  for (var g = 0; g < order.length; g++) {
    var items = []
    for (var i = 0; i < catalog.length; i++) if (catalog[i].categoryKey === order[g]) items.push(catalog[i])
    if (items.length) out.push({ categoryKey: order[g], items: items })
  }
  return out
}

var wtypeModifiers = {
  "SUPER": "logo", "WIN": "logo", "LOGO": "logo",
  "CTRL": "ctrl", "CONTROL": "ctrl",
  "ALT": "alt", "ALTGR": "altgr", "SHIFT": "shift"
}

// Monta o comando wtype para enviar uma combinação ao aplicativo focado.
// Retorna "" quando a combinação não é válida (evita injeção no comando).
function wtypeCommand(chord) {
  var parts = String(chord || "").split("+")
  var mods = []
  var key = ""
  for (var i = 0; i < parts.length; i++) {
    var token = parts[i].trim()
    if (!token) continue
    var upper = token.toUpperCase()
    if (wtypeModifiers[upper]) mods.push(wtypeModifiers[upper])
    else if (/^[A-Za-z0-9_]+$/.test(token)) key = token
    else return ""
  }
  if (!key) return ""
  var command = "wtype"
  for (var m = 0; m < mods.length; m++) command += " -M " + mods[m]
  command += " -k " + key
  for (var r = mods.length - 1; r >= 0; r--) command += " -m " + mods[r]
  return command
}

// Monta o objeto que o backend grava no bloco gerenciado do bindings.lua.
// Retorna { error } quando a ação ainda não está completa.
function bindingFor(action, trigger, keyId, label, customCommand) {
  var cleanTrigger = String(trigger || "").trim().toUpperCase()
  if (!cleanTrigger) return { error: "trigger-required" }
  if (!action) return { error: "action-required" }
  var binding = { keyId: keyId, trigger: cleanTrigger, label: label || action.id }
  if (action.type === "hold") {
    binding.type = "hold"
    binding.press = action.press
    binding.release = action.release
  } else if (action.type === "send") {
    var command = wtypeCommand(customCommand)
    if (!command) return { error: "invalid-chord" }
    binding.type = "exec"
    binding.command = command
  } else if (action.type === "custom") {
    var custom = String(customCommand || "").trim()
    if (!custom) return { error: "command-required" }
    binding.type = "exec"
    binding.command = custom
  } else {
    binding.type = "exec"
    binding.command = action.command
  }
  return binding
}
