#!/usr/bin/env python3
"""Launcher AI shortcut helper: open the Claude / ChatGPT desktop app with the typed text.

Usage: ai_open.py <claude|chatgpt> [text]

The text travels in the app's deep link, which opens a new conversation with the text
already in the message box (never sent: you press Enter). It is also copied to the
clipboard. Claude shows its own warning about prompts that arrive through a link.

Local only: wl-copy and hyprctl. No network, no history.
"""
import json
import re
import shutil
import subprocess
import sys
import time
import urllib.parse

APPS = {
    # match: window class pattern. bin: how to start the app.
    # link: deep link prefix; the url-encoded text is appended to it.
    "claude": {"match": r"claude", "bin": ["claude-desktop"], "link": "claude://claude.ai/new?q="},
    # The ChatGPT desktop app on Linux is the Codex app: its link is codex://new?prompt=...
    "chatgpt": {"match": r"chatgpt|openai", "bin": ["chatgpt"], "link": "codex://new?prompt="},
}
FOCUS_TIMEOUT = 5  # seconds to wait for the app window before giving up on raising it


def run(cmd):
    return subprocess.run(cmd, capture_output=True, text=True, timeout=5)


def clients():
    try:
        return json.loads(run(["hyprctl", "clients", "-j"]).stdout)
    except Exception:
        return None


def main():
    kind = sys.argv[1] if len(sys.argv) > 1 else ""
    text = " ".join(sys.argv[2:]).strip()
    app = APPS.get(kind)
    if not app:
        sys.exit(f"unknown app: {kind}")

    if text and shutil.which("wl-copy"):
        subprocess.run(["wl-copy", "--", text], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                       stderr=subprocess.DEVNULL, timeout=5)

    cmd = list(app["bin"])
    if text:
        cmd.append(app["link"] + urllib.parse.quote(text, safe=""))
    # setsid: the app must outlive this script
    subprocess.Popen(["setsid", "-f"] + cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

    # An app that was already open handles the link in the background and stays behind
    # other windows: bring it to the front.
    if not text or clients() is None:
        return
    pattern = re.compile(app["match"], re.I)
    deadline = time.time() + FOCUS_TIMEOUT
    while time.time() < deadline:
        target = next((c for c in clients() or [] if pattern.search(c.get("class", "") + " " + c.get("initialClass", ""))), None)
        if target:
            run(["hyprctl", "dispatch", f'hl.dsp.focus({{window="address:{target["address"]}"}})'])
            return
        time.sleep(0.1)


if __name__ == "__main__":
    main()
