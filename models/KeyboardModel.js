.pragma library

// Lógica pura sobre um perfil de teclado (JSON data-driven).
// Sem acesso à interface: usável em testes e em qualquer seção do painel.

function rows(profile) {
  if (!profile || !profile.physicalLayout) return []
  return profile.physicalLayout.rows || []
}

function allKeys(profile) {
  var out = []
  var list = rows(profile)
  for (var r = 0; r < list.length; r++) {
    var keys = list[r].keys || []
    for (var k = 0; k < keys.length; k++) {
      var key = keys[k]
      if (key.stack) {
        for (var s = 0; s < key.stack.length; s++) {
          out.push(Object.assign({ rowId: list[r].id, stacked: true }, key.stack[s]))
        }
      } else {
        out.push(Object.assign({ rowId: list[r].id }, key))
      }
    }
  }
  return out
}

function keyById(profile, id) {
  var keys = allKeys(profile)
  for (var i = 0; i < keys.length; i++) if (keys[i].id === id) return keys[i]
  return null
}

function specialFor(profile, key) {
  if (!profile || !key || !key.special) return null
  var list = profile.specialKeys || []
  for (var i = 0; i < list.length; i++) if (list[i].id === key.special) return list[i]
  return null
}

function specialById(profile, id) {
  if (!profile) return null
  var list = profile.specialKeys || []
  for (var i = 0; i < list.length; i++) if (list[i].id === id) return list[i]
  return null
}

function keyTitle(key) {
  if (!key) return ""
  if (key.legend && /^F[0-9]+$/.test(key.legend)) return key.legend
  return key.label || key.id
}

// nativo | remapeavel | limitado
function classification(special) {
  if (!special) return "native"
  if (special.status === "hardware-limited") return "limited"
  return "remappable"
}

function classificationKey(special) {
  var value = classification(special)
  return value === "native" ? "class.native"
    : value === "limited" ? "class.limited"
    : "class.remappable"
}

function rowUnits(row) {
  var total = 0
  var keys = (row && row.keys) || []
  for (var i = 0; i < keys.length; i++) total += keys[i].width || 1
  return total
}

function statusKey(special) {
  if (!special) return "status.native"
  if (special.status === "confirmed-by-user") return "status.confirmed"
  if (special.status === "confirmed") return "status.confirmed"
  if (special.status === "hypothesis") return "status.hypothesis"
  if (special.status === "hardware-limited") return "status.limited"
  return "status.unknown"
}

// Teclas que têm alguma função especial relevante para a fileira superior.
function specialKeysOf(profile) {
  return (profile && profile.specialKeys) || []
}
