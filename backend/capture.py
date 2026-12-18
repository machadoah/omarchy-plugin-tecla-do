#!/usr/bin/env python3
"""Lê eventos crus de um dispositivo evdev e imprime uma linha JSON por evento.

Precisa de permissão de leitura no nó (grupo input) ou root:
  pkexec python3 capture.py --event /dev/input/event11

Uso:
  python3 capture.py --event /dev/input/event11 [--seconds 30] [--device-name NOME]
"""

import argparse
import json
import os
import re
import select
import signal
import struct
import sys
import time

CODES_HEADER = "/usr/include/linux/input-event-codes.h"
EVENT_FORMAT = "llHHi"  # struct input_event: timeval, type, code, value
EVENT_SIZE = struct.calcsize(EVENT_FORMAT)

EV_NAMES = {
    0: "EV_SYN", 1: "EV_KEY", 2: "EV_REL", 3: "EV_ABS", 4: "EV_MSC",
    5: "EV_SW", 17: "EV_LED", 18: "EV_SND", 20: "EV_REP", 21: "EV_FF",
}

running = True


def stop(signum, frame):
    global running
    running = False


def load_code_names(path=CODES_HEADER):
    """Mapeia tipo de evento -> código numérico -> nome simbólico (KEY_/MSC_)."""
    names = {}
    prefixes = {"KEY": 1, "BTN": 1, "MSC": 4}
    try:
        with open(path, encoding="utf-8", errors="replace") as handle:
            for line in handle:
                match = re.match(r"#define\s+(KEY|BTN|MSC)_([A-Z0-9_]+)\s+(0x[0-9a-fA-F]+|\d+)", line)
                if not match:
                    continue
                event_type = prefixes[match.group(1)]
                value = int(match.group(3), 0)
                names.setdefault(event_type, {}).setdefault(value, f"{match.group(1)}_{match.group(2)}")
    except OSError:
        pass
    return names


def describe_value(event_type, value):
    if event_type == 1:
        return {0: "release", 1: "press", 2: "repeat"}.get(value, str(value))
    return str(value)


def make_emitter(log_path):
    """Imprime uma linha JSON e a espelha num arquivo de log (se pedido)."""
    log = None
    if log_path:
        try:
            log = open(log_path, "w", encoding="utf-8")
        except OSError as error:
            print(f"aviso: não foi possível abrir o log {log_path}: {error}", file=sys.stderr)

    def emit(data):
        line = json.dumps(data, ensure_ascii=False)
        print(line, flush=True)
        if log:
            log.write(line + "\n")
            log.flush()

    return emit


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--event", required=True, help="nó evdev, ex.: /dev/input/event11")
    parser.add_argument("--seconds", type=float, default=0, help="duração máxima (0 = até encerrar)")
    parser.add_argument("--device-name", default="", help="nome exibido do dispositivo")
    parser.add_argument("--log", default="", help="arquivo onde espelhar as linhas JSON")
    args = parser.parse_args()

    emit = make_emitter(args.log)

    signal.signal(signal.SIGTERM, stop)
    signal.signal(signal.SIGINT, stop)

    code_names = load_code_names()
    deadline = time.monotonic() + args.seconds if args.seconds else None

    try:
        fd = os.open(args.event, os.O_RDONLY)
    except PermissionError:
        emit({
            "error": "permission",
            "message": "Sem permissão para ler " + args.event + ". Rode com pkexec ou entre no grupo input.",
        })
        return 2
    except OSError as error:
        emit({"error": "open", "message": str(error)})
        return 2

    emit({
        "hello": True,
        "device": args.device_name,
        "event": args.event,
        "message": "Capturando eventos. Pressione teclas no teclado.",
    })

    try:
        while running:
            if deadline and time.monotonic() >= deadline:
                break
            ready, _, _ = select.select([fd], [], [], 0.5)
            if not ready:
                continue
            data = os.read(fd, EVENT_SIZE * 64)
            if not data:
                break
            for offset in range(0, len(data) - EVENT_SIZE + 1, EVENT_SIZE):
                sec, usec, event_type, code, value = struct.unpack(EVENT_FORMAT, data[offset:offset + EVENT_SIZE])
                if event_type == 0:
                    continue  # EV_SYN não interessa ao diagnóstico
                emit({
                    "t": sec * 1000 + usec // 1000,
                    "type": EV_NAMES.get(event_type, f"EV_{event_type}"),
                    "typeCode": event_type,
                    "code": code,
                    "name": code_names.get(event_type, {}).get(code, f"CODE_{code}"),
                    "value": value,
                    "valueName": describe_value(event_type, value),
                })
    except OSError as error:
        emit({"error": "read", "message": str(error)})
    finally:
        os.close(fd)
    return 0


if __name__ == "__main__":
    sys.exit(main())
