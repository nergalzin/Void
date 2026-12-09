#!/usr/bin/env python3
"""Bridge between the shell and the local CoolerControl daemon (coolercontrold).

Talks only to the daemon on this PC (http://127.0.0.1:11987). The access token
is created by the user in CoolerControl (Settings > Access Tokens, with write
access) and stored in the desktop keyring:

    secret-tool store --label="CoolerControl (Void)" service void-coolercontrol

The token is read here, sent only to the local daemon and never printed.

Commands (each prints one JSON object on stdout):
    status                                  GPU fans, temperatures, curves
    apply <device_uid> <channel> <profile>  use a curve on a fan ("auto" = back to the driver)
    save '<profile json>'                   create (no uid) or update a graph curve
    delete <profile_uid>                    delete a curve that no fan uses
"""

import json
import os
import subprocess
import sys
import urllib.error
import urllib.request
import uuid

DEFAULT_URL = "http://127.0.0.1:11987"
KEYRING_ATTR = ("service", "void-coolercontrol")
# Point the helper at a fake daemon in tests: the real keyring token is never
# sent anywhere but the default local address.
URL = os.environ.get("VOID_CC_URL", DEFAULT_URL).rstrip("/")


class CCError(Exception):
    def __init__(self, code, detail=""):
        super().__init__(code)
        self.code = code
        self.detail = detail


def out(obj):
    print(json.dumps(obj, ensure_ascii=False))


def token():
    if URL != DEFAULT_URL:
        return os.environ.get("VOID_CC_TEST_TOKEN", "")
    try:
        res = subprocess.run(["secret-tool", "lookup", *KEYRING_ATTR],
                             capture_output=True, text=True, timeout=5)
    except FileNotFoundError:
        raise CCError("no_secret_tool")
    except subprocess.TimeoutExpired:
        raise CCError("keyring_locked")
    tok = res.stdout.strip()
    if not tok:
        raise CCError("no_token")
    return tok


def request(method, path, body=None, tok=None):
    data = None if body is None else json.dumps(body).encode()
    req = urllib.request.Request(URL + path, data=data, method=method)
    if tok:
        req.add_header("Authorization", "Bearer " + tok)
    if data is not None:
        req.add_header("Content-Type", "application/json")
    try:
        with urllib.request.urlopen(req, timeout=6) as f:
            raw = f.read()
    except urllib.error.HTTPError as e:
        detail = ""
        try:
            detail = json.loads(e.read() or b"{}").get("error", "")
        except Exception:
            pass
        if e.code in (401, 403):
            raise CCError("unauthorized" if e.code == 401 else "read_only", detail)
        raise CCError("http_%d" % e.code, detail)
    except (urllib.error.URLError, ConnectionError, TimeoutError):
        raise CCError("daemon_offline")
    if not raw:
        return {}
    try:
        return json.loads(raw)
    except ValueError:
        return {}


def gather(tok):
    devices = request("GET", "/devices", tok=tok).get("devices", [])
    profiles = request("GET", "/profiles", tok=tok).get("profiles", [])
    status = request("GET", "/status", tok=tok).get("devices", [])
    latest = {}
    for d in status:
        hist = d.get("status_history") or []
        if hist:
            latest[d.get("uid")] = hist[-1]
    return devices, profiles, latest


def build_status(tok):
    devices, profiles, latest = gather(tok)

    temp_sources = []
    for d in devices:
        temps = (d.get("info") or {}).get("temps") or {}
        model = (d.get("info") or {}).get("model") or d.get("name")
        for name, meta in sorted(temps.items(), key=lambda kv: (kv[1] or {}).get("number", 0)):
            temp_sources.append({
                "deviceUid": d.get("uid"),
                "deviceName": model,
                "deviceType": d.get("type"),
                "tempName": name,
                "label": (meta or {}).get("label") or name,
            })

    gpus = []
    for d in devices:
        if d.get("type") != "GPU":
            continue
        info = d.get("info") or {}
        fan_channels = [name for name, ch in (info.get("channels") or {}).items()
                        if (ch or {}).get("speed_options")]
        if not fan_channels:
            continue
        settings = request("GET", "/devices/%s/settings" % d["uid"], tok=tok).get("settings", [])
        assigned = {s.get("channel_name"): s for s in settings}
        st = latest.get(d.get("uid"), {})
        temps = {t.get("name"): t.get("temp") for t in st.get("temps", [])}
        chans = {c.get("name"): c for c in st.get("channels", [])}
        labels = {k: (v or {}).get("label") or k for k, v in (info.get("temps") or {}).items()}
        fans = []
        for ch in fan_channels:
            s = assigned.get(ch) or {}
            opts = info["channels"][ch]["speed_options"]
            mode = "auto"
            if s.get("profile_uid"):
                mode = "profile"
            elif s.get("speed_fixed") is not None:
                mode = "fixed"
            fans.append({
                "channel": ch,
                "rpm": (chans.get(ch) or {}).get("rpm"),
                "duty": (chans.get(ch) or {}).get("duty"),
                "mode": mode,
                "profileUid": s.get("profile_uid") or "",
                "fixedDuty": s.get("speed_fixed"),
                "minDuty": opts.get("min_duty", 0),
                "maxDuty": opts.get("max_duty", 100),
            })
        gpus.append({
            "uid": d.get("uid"),
            "name": info.get("model") or d.get("name"),
            "temps": [{"name": k, "label": labels.get(k, k), "temp": temps[k]}
                      for k in sorted(temps, key=lambda n: (info.get("temps") or {}).get(n, {}).get("number", 0))],
            "load": (chans.get("GPU Load") or {}).get("duty"),
            "power": (chans.get("power1_average") or {}).get("watts"),
            "tempMin": info.get("temp_min", 0),
            "tempMax": info.get("temp_max", 100),
            "pointsMin": info.get("profile_min_length") or 2,
            "pointsMax": info.get("profile_max_length") or 16,
            "fans": fans,
        })

    curves = []
    for p in profiles:
        if p.get("p_type") != "Graph":
            continue
        src = p.get("temp_source") or {}
        cur = None
        if src.get("device_uid") in latest:
            for t in latest[src["device_uid"]].get("temps", []):
                if t.get("name") == src.get("temp_name"):
                    cur = t.get("temp")
        curves.append({
            "uid": p.get("uid"),
            "name": p.get("name"),
            "points": [[float(a), float(b)] for a, b in (p.get("speed_profile") or [])],
            "deviceUid": src.get("device_uid") or "",
            "tempName": src.get("temp_name") or "",
            "currentTemp": cur,
            "functionUid": p.get("function_uid") or "0",
            "tempMin": p.get("temp_min"),
            "tempMax": p.get("temp_max"),
        })

    return {"ok": True, "gpus": gpus, "curves": curves, "tempSources": temp_sources}


def device_limits(devices, device_uid):
    for d in devices:
        if d.get("uid") == device_uid:
            info = d.get("info") or {}
            return (info.get("temp_min", 0), info.get("temp_max", 100),
                    info.get("profile_min_length") or 2, info.get("profile_max_length") or 16)
    return None


def validate_points(points, tmin, tmax, nmin, nmax):
    if not isinstance(points, list):
        raise CCError("bad_points")
    clean = []
    for pt in points:
        if not isinstance(pt, (list, tuple)) or len(pt) != 2:
            raise CCError("bad_points")
        t, duty = float(pt[0]), round(float(pt[1]))
        if not (tmin <= t <= tmax):
            raise CCError("temp_out_of_range", "%g-%g" % (tmin, tmax))
        if not (0 <= duty <= 100):
            raise CCError("duty_out_of_range")
        clean.append([round(t, 1), int(duty)])
    clean.sort(key=lambda p: p[0])
    if not (nmin <= len(clean) <= nmax):
        raise CCError("point_count", "%d-%d" % (nmin, nmax))
    for a, b in zip(clean, clean[1:]):
        if b[0] - a[0] < 1:
            raise CCError("temps_too_close")
        # Safety: a curve may never slow the fan down as the GPU gets hotter.
        if b[1] < a[1]:
            raise CCError("duty_decreasing")
    return clean


def cmd_save(tok, raw):
    try:
        p = json.loads(raw)
    except ValueError:
        raise CCError("bad_json")
    name = str(p.get("name", "")).strip()[:60]
    if not name:
        raise CCError("no_name")
    devices = request("GET", "/devices", tok=tok).get("devices", [])
    limits = device_limits(devices, p.get("deviceUid"))
    if limits is None:
        raise CCError("unknown_sensor")
    # The curve's sensor limits; when a GPU fan uses it, the GPU's own limits
    # (RDNA firmware curves accept 2-5 points between 25 and 100 °C) also apply.
    tmin, tmax, nmin, nmax = limits
    if p.get("fanDeviceUid"):
        fl = device_limits(devices, p["fanDeviceUid"])
        if fl:
            tmin, tmax = max(tmin, fl[0]), min(tmax, fl[1])
            nmin, nmax = max(nmin, fl[2]), min(nmax, fl[3])
    points = validate_points(p.get("points"), tmin, tmax, nmin, nmax)

    existing = {q.get("uid"): q for q in request("GET", "/profiles", tok=tok).get("profiles", [])}
    uid = p.get("uid") or ""
    if uid and (uid not in existing or existing[uid].get("p_type") != "Graph"):
        raise CCError("unknown_curve")
    base = dict(existing.get(uid) or {})
    base.update({
        "uid": uid or str(uuid.uuid4()),
        "name": name,
        "p_type": "Graph",
        "speed_profile": points,
        "temp_source": {"temp_name": p.get("tempName"), "device_uid": p.get("deviceUid")},
        "function_uid": base.get("function_uid") or p.get("functionUid") or "0",
    })
    # Keep the curve's own temperature window (generated curves use a narrower
    # one than the sensor), widened just enough to hold every point.
    lo = base.get("temp_min") if base.get("temp_min") is not None else tmin
    hi = base.get("temp_max") if base.get("temp_max") is not None else tmax
    base["temp_min"] = float(min(lo, points[0][0]))
    base["temp_max"] = float(max(hi, points[-1][0]))
    request("PUT" if uid else "POST", "/profiles", body=base, tok=tok)
    return {"ok": True, "uid": base["uid"], "points": points}


def cmd_apply(tok, device_uid, channel, profile_uid):
    if profile_uid == "auto":
        request("PUT", "/devices/%s/settings/%s/reset" % (device_uid, channel), tok=tok)
    else:
        known = {q.get("uid") for q in request("GET", "/profiles", tok=tok).get("profiles", [])}
        if profile_uid not in known:
            raise CCError("unknown_curve")
        request("PUT", "/devices/%s/settings/%s/profile" % (device_uid, channel),
                body={"profile_uid": profile_uid}, tok=tok)
    return {"ok": True}


def cmd_delete(tok, profile_uid):
    if profile_uid in ("", "0"):
        raise CCError("unknown_curve")
    devices = request("GET", "/devices", tok=tok).get("devices", [])
    for d in devices:
        settings = request("GET", "/devices/%s/settings" % d["uid"], tok=tok).get("settings", [])
        if any(s.get("profile_uid") == profile_uid for s in settings):
            raise CCError("curve_in_use")
    request("DELETE", "/profiles/%s" % profile_uid, tok=tok)
    return {"ok": True}


def main(argv):
    if not argv:
        out({"ok": False, "error": "usage"})
        return 2
    cmd = argv[0]
    try:
        tok = token()
        if cmd == "status":
            out(build_status(tok))
        elif cmd == "apply" and len(argv) == 4:
            out(cmd_apply(tok, argv[1], argv[2], argv[3]))
        elif cmd == "save" and len(argv) == 2:
            out(cmd_save(tok, argv[1]))
        elif cmd == "delete" and len(argv) == 2:
            out(cmd_delete(tok, argv[1]))
        else:
            out({"ok": False, "error": "usage"})
            return 2
    except CCError as e:
        out({"ok": False, "error": e.code, "detail": e.detail})
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
