#!/usr/bin/env python3
"""Gerencia o bloco de binds do Keyboard Manager em ~/.config/hypr/bindings.lua.

Modos:
  --preview --payload JSON   Mostra o bloco gerado, o estado atual e conflitos.
  --apply   --payload JSON   Grava com backup, recarrega e valida (rollback em erro).
  --rollback                Restaura o backup mais recente e recarrega.
  --status                  Estado do bloco e dos backups.
  --load-state              Imprime as atribuições salvas (JSON).
  --save-state --payload JSON  Salva atribuições sem tocar no bindings.lua.

O bloco é delimitado por marcadores e é a ÚNICA região do arquivo que o plugin
escreve. Qualquer conteúdo fora dele é preservado byte a byte.
"""

import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import time

PLUGIN_ID = "io.github.machadoah.omarchy-plugin-tecla-do"
BINDINGS = os.path.expanduser("~/.config/hypr/bindings.lua")
CONFIG_DIR = os.path.expanduser("~/.config/omarchy/omarchy-plugin-tecla-do")
BACKUP_DIR = os.path.join(CONFIG_DIR, "backups")
STATE_FILE = os.path.join(CONFIG_DIR, "assignments.json")
START = f"-- >>> keyboard-manager ({PLUGIN_ID}) >>>"
END = "-- <<< keyboard-manager <<<"

TRIGGER_RE = re.compile(r"^[A-Za-z0-9_+ .:-]+$")
DEVICE_RE = re.compile(r"^[A-Za-z0-9_.:-]+$")
LAYOUT_RE = re.compile(r"^[A-Za-z0-9_,-]+$")


class Failure(Exception):
    pass


def fail(message):
    raise Failure(message)


def lua_quote(value):
    return '"' + value.replace("\\", "\\\\").replace('"', '\\"') + '"'


def check_text(value, what, pattern, limit=200):
    if not isinstance(value, str) or not value.strip():
        fail(f"{what} vazio")
    if len(value) > limit:
        fail(f"{what} longo demais")
    if any(ord(ch) < 32 and ch not in "\t" for ch in value):
        fail(f"{what} contém caracteres de controle")
    if pattern and not pattern.match(value):
        fail(f"{what} inválido: {value!r}")
    return value


def load_payload(raw):
    try:
        payload = json.loads(raw)
    except json.JSONDecodeError as error:
        fail(f"payload não é JSON válido: {error}")
    if not isinstance(payload, dict):
        fail("payload deve ser um objeto JSON")
    device = check_text(payload.get("device", ""), "nome do dispositivo", DEVICE_RE)
    bindings = payload.get("bindings")
    if not isinstance(bindings, list):
        fail("campo 'bindings' deve ser uma lista")
    if len(bindings) > 40:
        fail("limite de 40 binds por teclado")
    clean = []
    for index, item in enumerate(bindings):
        if not isinstance(item, dict):
            fail(f"bind #{index + 1} inválido")
        trigger = check_text(item.get("trigger", ""), f"combinação do bind #{index + 1}", TRIGGER_RE)
        label = check_text(item.get("label", ""), f"descrição do bind #{index + 1}", None, limit=120)
        kind = item.get("type", "exec")
        entry = {"keyId": str(item.get("keyId", "")), "trigger": trigger, "label": label, "type": kind}
        if kind == "hold":
            entry["press"] = check_text(item.get("press", ""), f"comando de pressão #{index + 1}", None, limit=400)
            entry["release"] = check_text(item.get("release", ""), f"comando de soltura #{index + 1}", None, limit=400)
        elif kind == "exec":
            entry["command"] = check_text(item.get("command", ""), f"comando do bind #{index + 1}", None, limit=400)
        else:
            fail(f"tipo de bind desconhecido: {kind!r}")
        clean.append(entry)
    layout = str(payload.get("layout", "system") or "system")
    if layout and layout != "system":
        check_text(layout, "layout do dispositivo", LAYOUT_RE, limit=32)
    else:
        layout = "system"
    learned_raw = payload.get("learned") or {}
    if not isinstance(learned_raw, dict):
        fail("campo 'learned' deve ser um objeto")
    if len(learned_raw) > 200:
        fail("limite de 200 combinações aprendidas")
    learned = {}
    for key_id, chord in learned_raw.items():
        clean_id = check_text(str(key_id), "id de tecla aprendida", DEVICE_RE, limit=64)
        learned[clean_id] = check_text(str(chord), f"combinação aprendida de {clean_id}", TRIGGER_RE)
    variant = str(payload.get("variant", "") or "")
    if variant:
        check_text(variant, "variante do layout", LAYOUT_RE, limit=32)
        if layout == "system":
            fail("defina o layout do dispositivo antes de usar uma variante")
    return {"device": device, "profileId": str(payload.get("profileId", "")), "layout": layout, "variant": variant, "learned": learned, "bindings": clean}


def build_block(payload):
    device = lua_quote(payload["device"])
    device_option = "{ device = { inclusive = true, list = { " + device + " } } }"
    lines = [
        START,
        "-- Gerado pelo plugin Keyboard Manager. Não edite à mão: será sobrescrito.",
        f"-- Perfil: {payload.get('profileId') or '-'} · Dispositivo: {payload['device']} · Layout: {payload.get('layout') or 'system'}"
        + (f" ({payload['variant']})" if payload.get("variant") else ""),
    ]
    if payload.get("layout") and payload["layout"] != "system":
        lines.append(
            "hl.device({{ name = {device}, kb_layout = {layout}, kb_variant = {variant} }})".format(
                device=device,
                layout=lua_quote(payload["layout"]),
                variant=lua_quote(payload.get("variant") or ""),
            )
        )
    # Submap vazio usado pelo gravador do painel: enquanto ativo, os atalhos
    # globais ficam desligados e a combinação pressionada chega ao plugin.
    lines.append("-- Submap de gravação (usado pelo gravador de teclas do painel).")
    lines.append('hl.define_submap("km-record", "reset", function()')
    lines.append('  hl.bind("F35", hl.dsp.submap("reset"))')
    lines.append("end)")
    lines.append("if o and o.bind then")
    for item in payload["bindings"]:
        description = lua_quote("Keyboard Manager · " + item["label"])
        trigger = lua_quote(item["trigger"])
        if item["type"] == "hold":
            lines.append(
                "  o.bind_hold({trigger}, {label} .. \" (pressionar)\", {press}, "
                "{label} .. \" (soltar)\", {release}, {option})".format(
                    trigger=trigger,
                    label=description,
                    press=lua_quote(item["press"]),
                    release=lua_quote(item["release"]),
                    option=device_option,
                )
            )
        else:
            lines.append(
                "  o.bind({trigger}, {label}, {command}, {option})".format(
                    trigger=trigger,
                    label=description,
                    command=lua_quote(item["command"]),
                    option=device_option,
                )
            )
    lines.append("end")
    lines.append(END)
    return "\n".join(lines)


def read_bindings():
    try:
        with open(BINDINGS, encoding="utf-8") as handle:
            return handle.read()
    except FileNotFoundError:
        fail(f"{BINDINGS} não existe")
    except OSError as error:
        fail(f"não foi possível ler {BINDINGS}: {error}")


def strip_block(text):
    lines = text.splitlines()
    kept = []
    inside = False
    found = 0
    for line in lines:
        if line.strip() == START:
            if inside:
                fail("bloco do Keyboard Manager aninhado ou corrompido")
            inside = True
            found += 1
            continue
        if line.strip() == END:
            if not inside:
                fail("marcador de fim sem início no bindings.lua")
            inside = False
            continue
        if not inside:
            kept.append(line)
    if inside:
        fail("bloco do Keyboard Manager sem marcador de fim")
    return "\n".join(kept).rstrip("\n") + "\n", found


def atomic_write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    temp = path + ".keyboard-manager.tmp"
    with open(temp, "w", encoding="utf-8") as handle:
        handle.write(text)
    os.replace(temp, path)


def backup(text):
    os.makedirs(BACKUP_DIR, exist_ok=True)
    stamp = time.strftime("%Y%m%d-%H%M%S")
    path = os.path.join(BACKUP_DIR, f"bindings.lua.{stamp}.bak")
    with open(path, "w", encoding="utf-8") as handle:
        handle.write(text)
    return path


def latest_backup():
    if not os.path.isdir(BACKUP_DIR):
        return None
    entries = sorted(
        (os.path.join(BACKUP_DIR, name) for name in os.listdir(BACKUP_DIR) if name.endswith(".bak")),
        key=os.path.getmtime,
    )
    return entries[-1] if entries else None


def lua_syntax_check(text):
    """Valida a sintaxe com luac/lua quando disponíveis."""
    checker = shutil.which("luac") or shutil.which("lua")
    if not checker:
        return "sem luac/lua: validação de sintaxe delegada ao hyprctl"
    temp = os.path.join("/tmp/opencode", f"km-bindings-check-{os.getpid()}.lua")
    os.makedirs("/tmp/opencode", exist_ok=True)
    with open(temp, "w", encoding="utf-8") as handle:
        handle.write(text)
    try:
        if checker.endswith("luac"):
            result = subprocess.run([checker, "-p", temp], capture_output=True, text=True)
        else:
            result = subprocess.run([checker, "-e", f"loadfile({json.dumps(temp)})"], capture_output=True, text=True)
    finally:
        try:
            os.unlink(temp)
        except OSError:
            pass
    if result.returncode != 0:
        fail("sintaxe Lua inválida: " + (result.stderr or result.stdout).strip())
    return "sintaxe Lua válida"


def hyprctl(*args):
    try:
        return subprocess.run(
            ["hyprctl", *args], capture_output=True, text=True, timeout=10, check=False,
        )
    except (OSError, subprocess.SubprocessError) as error:
        fail(f"hyprctl indisponível: {error}")


def reload_and_validate():
    reload_result = hyprctl("reload")
    if reload_result.returncode != 0:
        fail("hyprctl reload falhou: " + (reload_result.stderr or reload_result.stdout).strip())
    errors = hyprctl("configerrors").stdout.strip()
    if errors and errors.lower() != "no errors":
        relevant = [line for line in errors.splitlines() if "bindings.lua" in line]
        if relevant:
            fail("Hyprland reportou erros no bindings.lua: " + " | ".join(relevant))


MOD_BITS = {"SHIFT": 1, "CAPS": 2, "CTRL": 4, "CONTROL": 4, "ALT": 8, "MOD2": 16, "MOD3": 32, "SUPER": 64, "WIN": 64, "MOD5": 128}


def parse_trigger(trigger):
    mods = 0
    key = ""
    for part in trigger.split("+"):
        token = part.strip().upper()
        if token in MOD_BITS:
            mods |= MOD_BITS[token]
        else:
            key = part.strip()
    return mods, key


def find_conflicts(payload):
    try:
        out = hyprctl("binds", "-j").stdout
        binds = json.loads(out)
    except (Failure, json.JSONDecodeError):
        return []
    wanted = {}
    for item in payload["bindings"]:
        mods, key = parse_trigger(item["trigger"])
        wanted[(mods, key.lower())] = item["label"]
    conflicts = []
    for bind in binds:
        if not isinstance(bind, dict):
            continue
        description = str(bind.get("description") or "")
        if description.startswith("Keyboard Manager"):
            continue
        key = str(bind.get("key") or "").lower()
        modmask = int(bind.get("modmask") or 0)
        for (mods, wanted_key), label in wanted.items():
            if key and wanted_key and key == wanted_key and modmask == mods:
                conflicts.append({
                    "key": bind.get("key"),
                    "modmask": modmask,
                    "description": description,
                    "ourLabel": label,
                })
    return conflicts


def load_state():
    try:
        with open(STATE_FILE, encoding="utf-8") as handle:
            return json.load(handle)
    except (OSError, json.JSONDecodeError):
        return {"device": "", "profileId": "", "layout": "system", "variant": "", "learned": {}, "bindings": []}


def save_state(payload):
    atomic_write(STATE_FILE, json.dumps(payload, ensure_ascii=False, indent=2) + "\n")


def emit(data):
    json.dump(data, sys.stdout, ensure_ascii=False, indent=2)
    sys.stdout.write("\n")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--preview", action="store_true")
    parser.add_argument("--apply", action="store_true")
    parser.add_argument("--rollback", action="store_true")
    parser.add_argument("--status", action="store_true")
    parser.add_argument("--load-state", action="store_true")
    parser.add_argument("--save-state", action="store_true")
    parser.add_argument("--payload", default="")
    args = parser.parse_args()

    try:
        if args.load_state:
            emit(load_state())
            return
        if args.save_state:
            payload = load_payload(args.payload)
            save_state(payload)
            emit({"ok": True, "saved": STATE_FILE})
            return
        if args.status:
            try:
                _, found = strip_block(read_bindings())
            except Failure:
                found = 0
            last = latest_backup()
            emit({
                "ok": True,
                "hasBlock": found > 0,
                "blocks": found,
                "lastBackup": last,
                "stateFile": STATE_FILE,
                "bindings": BINDINGS,
            })
            return
        if args.rollback:
            last = latest_backup()
            if not last:
                fail("nenhum backup para restaurar")
            with open(last, encoding="utf-8") as handle:
                restored = handle.read()
            current = read_bindings()
            backup(current)
            atomic_write(BINDINGS, restored)
            try:
                reload_and_validate()
            except Failure:
                atomic_write(BINDINGS, current)
                hyprctl("reload")
                raise
            emit({"ok": True, "restored": last, "message": "Backup restaurado e Hyprland recarregado."})
            return
        if args.preview or args.apply:
            payload = load_payload(args.payload)
            current = read_bindings()
            stripped, found = strip_block(current)
            block = build_block(payload)
            conflicts = find_conflicts(payload)
            if args.preview:
                emit({
                    "ok": True,
                    "hasBlock": found > 0,
                    "block": block,
                    "conflicts": conflicts,
                    "changed": block not in current,
                })
                return
            new_text = stripped.rstrip("\n") + "\n\n" + block + "\n"
            lua_note = lua_syntax_check(new_text)
            saved_backup = backup(current)
            atomic_write(BINDINGS, new_text)
            try:
                reload_and_validate()
            except Failure as error:
                atomic_write(BINDINGS, current)
                hyprctl("reload")
                emit({"ok": False, "error": str(error), "rolledBack": True, "backup": saved_backup})
                sys.exit(1)
            save_state(payload)
            emit({
                "ok": True,
                "backup": saved_backup,
                "luaCheck": lua_note,
                "conflicts": conflicts,
                "message": "Configuração aplicada e Hyprland recarregado.",
            })
            return
        parser.error("nenhum modo informado")
    except Failure as error:
        emit({"ok": False, "error": str(error)})
        sys.exit(1)


if __name__ == "__main__":
    main()
