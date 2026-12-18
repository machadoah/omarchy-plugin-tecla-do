#!/usr/bin/env python3
"""Probe HID++ 2.0 sobre um nó hidraw da Logitech (experimental).

Requer acesso ao hidraw (regra udev com TAG+="uaccess" ou root):
  python3 hidpp.py --hidraw /dev/hidraw1 --probe
  python3 hidpp.py --hidraw /dev/hidraw1 --controls
  python3 hidpp.py --hidraw /dev/hidraw1 --divert 0x0108 on

O HID++ 2.0 trafega em relatórios longos (report ID 0x11):
  [0x11, deviceIndex, featureIndex, (function << 4) | swId, params...]

Este script é somente leitura por padrão; --divert altera o firmware e é
experimental.
"""

import argparse
import os
import select
import struct
import sys
import time

LONG_REPORT = 0x11
SHORT_REPORT = 0x10
REPORT_LENGTH = {LONG_REPORT: 20, SHORT_REPORT: 7}
DEFAULT_DEVICE_INDEX = 0xFF  # conexão direta (Bluetooth)

FEATURE_NAMES = {
    0x0000: "ROOT",
    0x0001: "FEATURE_SET",
    0x0003: "DEVICE_FW_VERSION",
    0x0005: "DEVICE_NAME",
    0x0007: "DEVICE_FRIENDLY_NAME",
    0x1004: "BATTERY_STATUS",
    0x1802: "LED_CONTROL",
    0x1806: "REPROG_CONTROLS",
    0x1814: "SPEED_CHANGE",
    0x1B04: "REPROG_CONTROLS_V4",
    0x1DF3: "CHANGE_HOST",
    0x2110: "PERSISTENT_REMAPPING",
    0x40A0: "FN_INVERSION",
    0x4531: "MULTIPLATFORM",
}

CONTROL_NAMES = {
    0x00D8: "Voice Dictation",
    0x00D9: "Emoji picker",
    0x0103: "Voice Dictation (v4)",
    0x0108: "Open emoji panel (v4)",
    0x00CD: "Play/Pause",
    0x00E9: "Volume up",
    0x00EA: "Volume down",
    0x00E2: "Mute",
    0x00D5: "App switch",
}


class HidppError(Exception):
    pass


class Hidpp:
    def __init__(self, path, device_index):
        self.path = path
        self.device_index = device_index
        self.fd = None
        self.sw_id = 1

    def open(self):
        try:
            self.fd = os.open(self.path, os.O_RDWR)
        except PermissionError:
            raise HidppError(
                f"sem permissão em {self.path}: instale a regra udev do hidraw "
                "(TAG+=\"uaccess\") ou rode como root")
        except OSError as error:
            raise HidppError(f"não foi possível abrir {self.path}: {error}")

    def close(self):
        if self.fd is not None:
            os.close(self.fd)
            self.fd = None

    def request(self, feature_index, function, params=b"", timeout=1.5):
        sw_id = self.sw_id
        self.sw_id = self.sw_id % 15 + 1
        payload = bytes([LONG_REPORT, self.device_index, feature_index, (function << 4) | sw_id])
        payload += params.ljust(16, b"\x00")
        os.write(self.fd, payload)

        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            ready, _, _ = select.select([self.fd], [], [], max(0.0, deadline - time.monotonic()))
            if not ready:
                break
            data = os.read(self.fd, 64)
            if not data:
                continue
            report_id = data[0]
            length = REPORT_LENGTH.get(report_id)
            if not length:
                continue
            for offset in range(0, len(data) - length + 1, length):
                report = data[offset:offset + length]
                if len(report) < 4 or report[2] == 0:
                    continue
                if report[3] & 0x0F != sw_id:
                    continue
                if report[2] == 0xFF:  # erro HID++
                    code = report[3] >> 4
                    raise HidppError(f"erro HID++ 0x{code:02x} (feature 0x{feature_index:02x} fn {function})")
                return report[4:]
        raise HidppError("sem resposta do dispositivo (timeout)")

    def get_feature_index(self, feature_id):
        reply = self.request(0x00, 0, struct.pack(">H", feature_id))
        index = reply[0]
        return index if index else None

    def feature(self, feature_id):
        index = self.get_feature_index(feature_id)
        return (feature_id, index) if index is not None else None

    def feature_set(self):
        count = self.request(0x01, 0)[0]
        found = []
        for index in range(count):
            reply = self.request(0x01, 1, bytes([index]))
            feature_id, ftype, version = struct.unpack(">HBB", reply[:4])
            found.append((feature_id, ftype, version, index))
        return found

    def device_name(self):
        feature = self.feature(0x0005)
        if not feature:
            return None
        count = self.request(feature[1], 0)[0]
        if not count:
            return None
        raw = self.request(feature[1], 1, bytes([count]))
        return raw.split(b"\x00")[0].decode("utf-8", "replace")

    def battery(self):
        feature = self.feature(0x1004)
        if not feature:
            return None
        reply = self.request(feature[1], 1)
        level = reply[0]
        status = reply[1] if len(reply) > 1 else 0
        return {"level": level, "status": status}

    def controls(self):
        feature = self.feature(0x1B04)
        if not feature:
            return None
        index = feature[1]
        count = self.request(index, 0)[0]
        controls = []
        for position in range(count):
            raw = self.request(index, 1, bytes([position]))
            cid = struct.unpack(">H", raw[:2])[0]
            task = struct.unpack(">H", raw[2:4])[0]
            flags = struct.unpack(">I", raw[4:8])[0] if len(raw) >= 8 else 0
            controls.append({
                "cid": cid,
                "task": task,
                "flags": flags,
                "name": CONTROL_NAMES.get(cid, ""),
                "raw": raw.hex(),
            })
        return controls

    def set_diverted(self, cid, diverted):
        feature = self.feature(0x1B04)
        if not feature:
            raise HidppError("dispositivo não expõe REPROG_CONTROLS_V4 (0x1B04)")
        index = feature[1]
        flags = 0x0001 if diverted else 0x0000  # DIVERTED
        self.request(index, 3, struct.pack(">HH", cid, flags))
        return True


def describe_control(control):
    flags = control["flags"]
    caps = []
    for bit, name in [
        (0x10, "reprogramável"), (0x20, "divertável"), (0x40, "divertível persistente"),
        (0x08, "sensível a Fn"), (0x02, "é Fn"), (0x01, "mouse"),
    ]:
        if flags & bit:
            caps.append(name)
    return (
        f"CID 0x{control['cid']:04x} {control['name'] or '(sem nome conhecido)':28s} "
        f"task 0x{control['task']:04x} flags 0x{flags:08x} [{', '.join(caps) or '-'}]"
    )


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--hidraw", required=True)
    parser.add_argument("--device-index", type=lambda v: int(v, 0), default=DEFAULT_DEVICE_INDEX)
    parser.add_argument("--probe", action="store_true")
    parser.add_argument("--controls", action="store_true")
    parser.add_argument("--divert", nargs=2, metavar=("CID", "ON_OFF"))
    args = parser.parse_args()

    device = Hidpp(args.hidraw, args.device_index)
    try:
        device.open()
        print(f"dispositivo: {args.hidraw} (índice HID++ 0x{args.device_index:02x})")
        name = device.device_name()
        print(f"nome (HID++): {name or 'desconhecido'}")
        battery = device.battery()
        if battery:
            print(f"bateria: {battery['level']}% (status {battery['status']})")
        if args.probe or not (args.controls or args.divert):
            print("\nfeatures HID++ 2.0:")
            for feature_id, ftype, version, index in device.feature_set():
                known = FEATURE_NAMES.get(feature_id, "")
                print(f"  0x{feature_id:04x} {known:24s} tipo {ftype} v{version} índice 0x{index:02x}")
        if args.controls:
            controls = device.controls()
            if controls is None:
                print("\nREPROG_CONTROLS_V4 (0x1b04) não disponível")
            else:
                print("\ncontroles reprogramáveis (0x1b04):")
                for control in controls:
                    print("  " + describe_control(control))
        if args.divert:
            cid = int(args.divert[0], 0)
            state = args.divert[1].lower() in ("on", "1", "true", "yes")
            device.set_diverted(cid, state)
            print(f"\nCID 0x{cid:04x}: diversion {'ligada' if state else 'desligada'} (experimental)")
    except HidppError as error:
        print(f"erro: {error}", file=sys.stderr)
        return 1
    finally:
        device.close()
    return 0


if __name__ == "__main__":
    sys.exit(main())
