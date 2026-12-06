#!/usr/bin/env python3
"""Point Easy Effects at another output / input device.

Usage: easyeffects_device.py <output|input> <pipewire node name>

Easy Effects keeps the real device it plays to (or records from) in its own settings file and
only reads it at startup, so changing the system default is not enough while it is running.
This helper edits that file and, if Easy Effects is running, restarts it in service mode
(a second or two of silence; its window is reopened only if it was open).

Prints one word: changed | unchanged | follows-default | not-installed | failed
Local only: no network.
"""
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
from typing import NoReturn

HOME = os.path.expanduser("~")
NATIVE_RC = os.path.join(HOME, ".config/easyeffects/db/easyeffectsrc")
FLATPAK_ID = "com.github.wwmm.easyeffects"
FLATPAK_RC = os.path.join(HOME, ".var/app", FLATPAK_ID, "config/easyeffects/db/easyeffectsrc")

KINDS = {
    "output": {"group": "StreamOutputs", "device": "outputDevice", "default": "useDefaultOutputDevice"},
    "input": {"group": "StreamInputs", "device": "inputDevice", "default": "useDefaultInputDevice"},
}


def out(word, code=0) -> NoReturn:
    print(word)
    sys.exit(code)


def run(cmd, **kw):
    return subprocess.run(cmd, capture_output=True, text=True, timeout=10, **kw)


def flavor():
    """('native'|'flatpak', rc path) of the Easy Effects settings that exist."""
    if os.path.exists(NATIVE_RC) and shutil.which("easyeffects"):
        return "native", NATIVE_RC
    if os.path.exists(FLATPAK_RC) and shutil.which("flatpak"):
        return "flatpak", FLATPAK_RC
    if os.path.exists(NATIVE_RC):
        return "native", NATIVE_RC
    return None, None


def is_running(kind):
    if kind == "native":
        return run(["pgrep", "-x", "easyeffects"]).returncode == 0
    return FLATPAK_ID in run(["flatpak", "ps", "--columns=application"]).stdout


def app_cmd(kind):
    return ["easyeffects"] if kind == "native" else ["flatpak", "run", FLATPAK_ID]


def window_open():
    try:
        clients = json.loads(run(["hyprctl", "clients", "-j"]).stdout)
    except Exception:
        return False
    return any("easyeffects" in (c.get("class", "") + c.get("initialClass", "")).lower() for c in clients)


def read_group(lines, group):
    """{key: value} of one [group] of the rc file."""
    values, inside = {}, False
    for line in lines:
        s = line.strip()
        if s.startswith("["):
            inside = s == f"[{group}]"
        elif inside and "=" in s:
            k, v = s.split("=", 1)
            values[k] = v
    return values


def write_key(lines, group, key, value):
    """Replace (or add) key=value inside [group], leaving the rest of the file untouched."""
    result, inside, done = [], False, False
    for line in lines:
        s = line.strip()
        if s.startswith("["):
            if inside and not done:
                result.append(f"{key}={value}\n")
                done = True
            inside = s == f"[{group}]"
        elif inside and re.match(rf"{re.escape(key)}\s*=", s):
            line, done = f"{key}={value}\n", True
        result.append(line)
    if not done:
        if inside:
            result.append(f"{key}={value}\n")
        else:
            result += [f"\n[{group}]\n", f"{key}={value}\n"]
    return result


def main():
    if len(sys.argv) != 3 or sys.argv[1] not in KINDS:
        out("failed", 2)
    spec, device = KINDS[sys.argv[1]], sys.argv[2].strip()
    if not device:
        out("failed", 2)
    kind, rc = flavor()
    if kind is None or rc is None:
        out("not-installed")

    with open(rc, encoding="utf-8") as f:
        lines = f.readlines()
    values = read_group(lines, spec["group"])
    # An unset "use default device" is Easy Effects' default (on): it follows the system default
    if values.get(spec["default"], "true").strip().lower() == "true":
        out("follows-default")
    if values.get(spec["device"], "").strip() == device:
        out("unchanged")

    running = is_running(kind)
    reopen_window = False
    if running:
        reopen_window = window_open()
        subprocess.run(app_cmd(kind) + ["--quit"], capture_output=True, timeout=15)
        for _ in range(60):  # up to 6 s; it rewrites its settings while quitting
            if not is_running(kind):
                break
            time.sleep(0.1)
        else:
            out("failed", 4)  # still alive: don't touch the file under it

    # Re-read: Easy Effects may have saved the file while quitting
    with open(rc, encoding="utf-8") as f:
        lines = f.readlines()
    lines = write_key(lines, spec["group"], spec["device"], device)
    fd, tmp = tempfile.mkstemp(dir=os.path.dirname(rc), prefix=".easyeffectsrc.")
    with os.fdopen(fd, "w", encoding="utf-8") as f:
        f.writelines(lines)
    shutil.copymode(rc, tmp)
    os.replace(tmp, rc)

    if running:
        args = ["--service-mode"] if reopen_window else ["--hide-window", "--service-mode"]
        subprocess.Popen(["setsid", "-f"] + app_cmd(kind) + args,
                         stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    out("changed")


if __name__ == "__main__":
    main()
