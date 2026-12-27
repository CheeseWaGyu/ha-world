#!/usr/bin/env python3
"""Passes messages between the FCEUX Lua script (files in ~/ha-world) and the HA World app (HTTP).
Python 3.8 or later, standard library only. Works on macOS, Windows and Linux."""
import argparse, getpass, json, os, sys, time, urllib.error, urllib.request
from pathlib import Path
from urllib.parse import urlsplit

DIR = Path.home() / "ha-world"
CONFIG = DIR / "bridge.json"


def settings():
    ap = argparse.ArgumentParser(description="HA World bridge")
    ap.add_argument("--setup", action="store_true", help="enter the address and token again")
    args = ap.parse_args()
    DIR.mkdir(exist_ok=True)
    if CONFIG.exists() and not args.setup:
        cfg = json.loads(CONFIG.read_text(encoding="utf-8"))
    else:
        url = input("App address [https://homeassistant.local:8765]: ").strip() or "https://homeassistant.local:8765"
        token = getpass.getpass("Token (shown in the app's log; typing is hidden): ").strip()
        cfg = {"url": url.rstrip("/"), "token": token}
    try:
        parsed = urlsplit(cfg["url"])
        if (parsed.scheme != "https" or not parsed.hostname or parsed.username or parsed.password
                or parsed.query or parsed.fragment):
            raise ValueError
    except (KeyError, TypeError, ValueError):
        ap.error("App address must be an HTTPS URL without credentials, query, or fragment")
    if args.setup or not CONFIG.exists():
        CONFIG.touch(mode=0o600)
        CONFIG.write_text(json.dumps(cfg), encoding="utf-8")
    return cfg


def call(cfg, path, body=None):
    req = urllib.request.Request(cfg["url"] + path, data=None if body is None else json.dumps(body).encode(),
                                 headers={"Authorization": "Bearer " + cfg["token"], "Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=8) as r:
        return json.load(r)


def clean(text):
    return "".join(c for c in str(text) if " " <= c <= "~" and c != "|")[:24]


def write_state(status, entities, msg_id, msg):
    lines = ["HAW1|%d|%s|%d|%s" % (time.time(), clean(status), msg_id, clean(msg))]
    for e in entities:
        lines.append("%d|%s|%d|%d|%d|%s|%s" % (e["slot"], clean(e["key"]), e["kind"], e["on"], e["available"],
                                               clean(e["name"]), clean(e["value"])))
    tmp = DIR / "state.tmp"
    tmp.write_text("\n".join(lines) + "\nEND\n", encoding="ascii")
    try:
        os.replace(tmp, DIR / "state.txt")
    except PermissionError:  # Windows: the game is reading it right now; the next round will do
        pass


def commands():
    """Takes the pending commands. Anything older than 5 seconds is thrown away, never sent late."""
    for path in sorted(DIR.glob("cmd-*.txt")):
        try:
            stamp, slot, key = path.read_text(encoding="ascii").strip().split("|")
            path.unlink()
            if abs(time.time() - int(stamp)) <= 5:
                yield int(slot), key
        except (OSError, ValueError):
            try:
                path.unlink()
            except OSError:
                pass


def main():
    cfg = settings()
    for old in DIR.glob("cmd-*"):
        old.unlink()
    entities, status, msg_id, msg, next_poll, shown, shown_error = [], "starting", 0, "", 0.0, None, None
    print("Bridge running. Folder:", DIR, " (Ctrl+C to stop)")
    while True:
        try:
            for slot, key in commands():
                result = call(cfg, "/v1/use", {"slot": slot, "key": key})
                if not result["ok"]:
                    msg_id, msg = msg_id + 1, result["message"]
                next_poll = time.monotonic() + 0.3  # give HA a moment, then read the new state
            if time.monotonic() >= next_poll:
                next_poll = time.monotonic() + 1.0
                entities = call(cfg, "/v1/state")["entities"]
                status = "ok"
                shown_error = None
        except urllib.error.HTTPError as err:
            status, entities = ("bad token" if err.code == 401 else "app error %d" % err.code), []
            shown_error = None
            next_poll = time.monotonic() + 5
        except (OSError, ValueError, KeyError) as err:
            status, entities = "app unreachable", []
            error = str(getattr(err, "reason", err))
            if error != shown_error:
                print("Connection error:", error)
                shown_error = error
            next_poll = time.monotonic() + 3
        if status != shown:
            shown = status
            print("Status:", status, "(%d entities)" % len(entities))
        write_state(status, entities, msg_id, msg)
        time.sleep(0.2)


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        sys.exit(0)
