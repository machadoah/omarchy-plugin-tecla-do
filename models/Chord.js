.pragma library

// Traduz um evento de teclado do Qt para o formato de combinação do Hyprland
// (ex.: "SUPER + SHIFT + S"), usando nomes de keysym.

var punctuation = {
  ".": "PERIOD", ",": "COMMA", "/": "SLASH", ";": "SEMICOLON", "'": "APOSTROPHE",
  "`": "GRAVE", "-": "MINUS", "=": "EQUAL", "[": "LEFTBRACE", "]": "RIGHTBRACE",
  "\\": "BACKSLASH"
}

function isModifierKey(key) {
  return key === Qt.Key_Shift || key === Qt.Key_Control
    || key === Qt.Key_Alt || key === Qt.Key_Meta
}

function keyName(event) {
  var key = event.key
  var text = String(event.text || "")
  switch (key) {
  case Qt.Key_Space: return "SPACE"
  case Qt.Key_Return:
  case Qt.Key_Enter: return "RETURN"
  case Qt.Key_Backspace: return "BACKSPACE"
  case Qt.Key_Tab: return "TAB"
  case Qt.Key_Escape: return "ESCAPE"
  case Qt.Key_Delete: return "DELETE"
  case Qt.Key_Insert: return "INSERT"
  case Qt.Key_Home: return "HOME"
  case Qt.Key_End: return "END"
  case Qt.Key_PageUp: return "PRIOR"
  case Qt.Key_PageDown: return "NEXT"
  case Qt.Key_Left: return "LEFT"
  case Qt.Key_Right: return "RIGHT"
  case Qt.Key_Up: return "UP"
  case Qt.Key_Down: return "DOWN"
  case Qt.Key_Print: return "PRINT"
  case Qt.Key_Pause: return "PAUSE"
  case Qt.Key_Menu: return "MENU"
  case Qt.Key_MediaTogglePlayPause: return "XF86AudioPlay"
  case Qt.Key_MediaNext: return "XF86AudioNext"
  case Qt.Key_MediaPrevious: return "XF86AudioPrev"
  case Qt.Key_VolumeUp: return "XF86AudioRaiseVolume"
  case Qt.Key_VolumeDown: return "XF86AudioLowerVolume"
  case Qt.Key_VolumeMute: return "XF86AudioMute"
  }
  if (key >= Qt.Key_F1 && key <= Qt.Key_F35) return "F" + (key - Qt.Key_F1 + 1)
  if (text.length === 1) {
    if (punctuation[text]) return punctuation[text]
    var upper = text.toUpperCase()
    if (/^[A-Z0-9]$/.test(upper)) return upper
  }
  return ""
}

function chordFromEvent(event) {
  if (isModifierKey(event.key)) return ""
  var name = keyName(event)
  if (!name) return ""
  var mods = []
  if (event.modifiers & Qt.MetaModifier) mods.push("SUPER")
  if (event.modifiers & Qt.ControlModifier) mods.push("CTRL")
  if (event.modifiers & Qt.AltModifier) mods.push("ALT")
  if (event.modifiers & Qt.ShiftModifier) mods.push("SHIFT")
  mods.push(name)
  return mods.join(" + ")
}
