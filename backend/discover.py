#!/usr/bin/env python3
"""Descobre teclados conectados e casa cada um com um perfil de dispositivo.

Saída JSON:
  {"devices": [...], "profiles": [...]}

Cada dispositivo traz: nome, vendorID/productID, transporte, nó evdev,
hidraw, nome no Hyprland, perfil casado e se os nós são legíveis pelo usuário.

Uso:
  python3 discover.py [--profiles-dir DIR]
"""

import argparse
import glob
import json
import os
import re
import subprocess
import sys

BUS_NAMES = {
    "0001": "isa",
    "0003": "usb",
    "0005": "bluetooth",
    "0011": "isa",
    "0018": "i2c",
    "0019": "platform",
    "001a": "platform",
}


def parse_input_devices():
    """Lê /proc/bus/input/devices em blocos de campos."""
    devices = []
    current = {}

    def flush():
        if current:
            devices.append(dict(current))
            current.clear()

    with open("/proc/bus/input/devices", encoding="utf-8", errors="replace") as handle:
        for raw in handle:
            line = raw.rstrip("\n")
            if not line:
                flush()
                continue
            tag, _, rest = line.partition(": ")
            if tag == "I":
                for part in rest.split():
                    key, _, value = part.partition("=")
                    current[key] = value
            elif tag in ("N", "H"):
                current[tag] = rest.partition("=")[2] if "=" in rest else rest
            elif tag in ("P", "S", "U", "B"):
                current.setdefault(tag, []).append(rest.partition("=")[2] if tag != "B" and "=" in rest else rest)
    flush()
    return devices


def unquote(value):
    value = (value or "").strip()
    if value.startswith('"') and value.endswith('"'):
        return value[1:-1]
    return value


def handler_tokens(block):
    return (block.get("H") or "").split()


def has_key_code(block, code):
    """Testa um código de tecla na máscara KEY= (palavras impressas em ordem inversa)."""
    bitmap = ""
    for entry in block.get("B", []):
        if entry.startswith("KEY="):
            bitmap = entry[4:]
            break
    if not bitmap:
        return False
    words = [int(w, 16) for w in bitmap.split()][::-1]
    index, bit = divmod(code, 64)
    return index < len(words) and bool((words[index] >> bit) & 1)


def find_hidraw(vendor, product, name=""):
    """Localiza o nó hidraw do dispositivo pelo HID_ID ou pelo nome do sysfs."""
    matches = []
    wanted = f"{vendor}:{product}".lower()
    for sysfs in sorted(glob.glob("/sys/class/hidraw/hidraw*")):
        uevent_path = os.path.join(sysfs, "device", "uevent")
        try:
            with open(uevent_path, encoding="utf-8", errors="replace") as handle:
                info = {}
                for line in handle:
                    key, _, value = line.strip().partition("=")
                    info[key] = value
        except OSError:
            continue
        hid_id = info.get("HID_ID", "").lower()
        hid_name = info.get("HID_NAME", "")
        parts = hid_id.split(":")
        id_match = False
        if len(parts) == 3 and wanted != "0000:0000":
            id_match = f"{parts[1][-4:]}:{parts[2][-4:]}" == wanted
        name_match = bool(name) and hid_name == name
        if not id_match and not name_match:
            continue
        node = "/dev/" + os.path.basename(sysfs)
        try:
            permissions = oct(os.stat(node).st_mode & 0o777)
        except OSError:
            permissions = None
        matches.append({
            "path": node,
            "name": hid_name,
            "accessible": os.access(node, os.R_OK),
            "permissions": permissions,
        })
    return matches[0] if matches else None


def hyprland_keyboards():
    """Nomes de teclado como o Hyprland os conhece (para binds por dispositivo)."""
    try:
        out = subprocess.run(
            ["hyprctl", "devices", "-j"],
            capture_output=True, text=True, timeout=5, check=False,
        ).stdout
        data = json.loads(out)
    except (OSError, subprocess.SubprocessError, json.JSONDecodeError):
        return []
    keyboards = []
    for item in data.get("keyboards", []) or []:
        name = item.get("name") or ""
        if name:
            keyboards.append({
                "name": name,
                "address": item.get("address") or "",
                "layout": item.get("layout") or "",
            })
    return keyboards


def normalize(name):
    return re.sub(r"[^a-z0-9]+", "-", (name or "").lower()).strip("-")


def match_hyprland(evdev_name, keyboards):
    wanted = normalize(evdev_name)
    for keyboard in keyboards:
        if keyboard["name"] == wanted:
            return keyboard
    for keyboard in keyboards:
        if wanted and (wanted in keyboard["name"] or keyboard["name"] in wanted):
            return keyboard
    return None


def load_profiles(profiles_dir):
    profiles = []
    for path in sorted(glob.glob(os.path.join(profiles_dir, "*.json"))):
        try:
            with open(path, encoding="utf-8") as handle:
                data = json.load(handle)
        except (OSError, json.JSONDecodeError) as error:
            print(f"discover: ignorando perfil {path}: {error}", file=sys.stderr)
            continue
        data["_file"] = path
        profiles.append(data)
    return profiles


def profile_specificity(profile, vendor, product, name):
    match = profile.get("match") or {}
    pv = str(match.get("vendorId", "*")).lower()
    pp = str(match.get("productId", "*")).lower()
    names = [n.lower() for n in match.get("inputNames") or []]
    name_match = bool(names) and name.lower() in names

    score = 0
    if pv != "*" and pp != "*":
        if pv == vendor and pp == product:
            score += 100
        elif not name_match:
            # Bluetooth às vezes reporta 0000:0000; só o nome salva o match.
            return -1
    if name_match:
        score += 50
    elif names and pv != "*":
        score += 10
    return score if score > 0 else -1


def match_profile(profiles, vendor, product, name):
    best = None
    best_score = -1
    for profile in profiles:
        score = profile_specificity(profile, vendor, product, name)
        if score > best_score:
            best, best_score = profile, score
    return best


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--profiles-dir",
        default=os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "profiles"),
    )
    args = parser.parse_args()

    profiles = load_profiles(args.profiles_dir)
    keyboards = hyprland_keyboards()
    devices = []

    for block in parse_input_devices():
        vendor = (block.get("Vendor") or "").lower()
        product = (block.get("Product") or "").lower()
        name = unquote(block.get("N") or "")
        handlers = handler_tokens(block)
        if "event" not in " ".join(handlers) and "kbd" not in handlers:
            continue
        event_match = None
        for token in handlers:
            found = re.fullmatch(r"event(\d+)", token)
            if found:
                event_match = token
                break
        if not event_match:
            continue

        bus = (block.get("Bus") or "").lower()
        transport = BUS_NAMES.get(bus, "bus " + bus if bus else "desconhecido")
        profile = match_profile(profiles, vendor, product, name)
        event_path = "/dev/input/" + event_match
        hypr = match_hyprland(name, keyboards)

        def profile_field(field):
            return profile.get(field) if profile else None

        devices.append({
            "name": name,
            "vendorId": vendor,
            "productId": product,
            "transport": transport,
            "phys": (block.get("P") or [""])[0],
            "uniq": (block.get("U") or [""])[0],
            "sysfs": (block.get("S") or [""])[0],
            "eventPath": event_path,
            "eventAccessible": os.access(event_path, os.R_OK),
            "keyboardHandler": "kbd" in handlers,
            "hasLetterKeys": has_key_code(block, 30),
            "capabilities": block.get("B", []),
            "hidraw": find_hidraw(vendor, product, name),
            "hyprlandName": hypr["name"] if hypr else None,
            "activeLayout": hypr["layout"] if hypr else "",
            "profileId": profile_field("id"),
            "profileShortName": profile_field("shortName") or "",
            "profileLayoutCode": profile_field("layoutCode") or "",
        })

    output = {
        "devices": devices,
        "profiles": [
            {
                "id": p.get("id"),
                "vendor": p.get("vendor"),
                "model": p.get("model"),
                "layout": (p.get("physicalLayout") or {}).get("name"),
                "transport": p.get("transport") or [],
                "file": p.get("_file"),
            }
            for p in profiles
        ],
        "hyprlandKeyboards": keyboards,
    }
    json.dump(output, sys.stdout, ensure_ascii=False, indent=2)
    sys.stdout.write("\n")


if __name__ == "__main__":
    main()
