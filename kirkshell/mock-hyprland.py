#!/usr/bin/env python3
"""Stands in for Hyprland's IPC in check.sh.

Hyprland needs a graphics card, which test machines don't have. So the desktop runs in sway there, and
this answers what Kirkshell asks Hyprland, from sway's screen and windows: one workspace, no gestures, and
"ok" to everything it's told to do. Run it inside the sway session, with HYPRLAND_INSTANCE_SIGNATURE set.
It prints "ready" once it listens.
"""
import json
import os
import socket
import subprocess
import threading
import time

FOLDER = os.path.join(os.environ["XDG_RUNTIME_DIR"], "hypr", os.environ["HYPRLAND_INSTANCE_SIGNATURE"])
WORKSPACE = {"id": 1, "name": "1"}
listeners = []


def sway(what):
    out = subprocess.run(["swaymsg", "-t", what, "-r"], capture_output=True, text=True).stdout
    try:
        return json.loads(out)
    except ValueError:
        return []


def monitors():
    return [{"id": i, "name": o["name"], "description": "Test screen", "make": "", "model": "", "serial": "",
             "width": o["rect"]["width"], "height": o["rect"]["height"], "refreshRate": 60.0,
             "x": o["rect"]["x"], "y": o["rect"]["y"], "activeWorkspace": WORKSPACE,
             "specialWorkspace": {"id": 0, "name": ""}, "reserved": [0, 0, 0, 0], "scale": 1.0, "transform": 0,
             "focused": i == 0, "dpmsStatus": True, "vrr": False, "disabled": False, "mirrorOf": "none",
             "availableModes": [f"{o['rect']['width']}x{o['rect']['height']}@60.00Hz"]}
            for i, o in enumerate(sway("get_outputs"))]


def windows(node):
    """The windows somewhere below a node of sway's tree"""
    found = [node] if node.get("pid") and not node.get("nodes") else []
    for n in node.get("nodes", []) + node.get("floating_nodes", []):
        found += windows(n)
    return found


def clients():
    found = []
    for w in windows(sway("get_tree") or {}):
        app = w.get("app_id") or (w.get("window_properties") or {}).get("class", "")
        found.append({"address": hex(0x1000 + w["id"]), "mapped": True, "hidden": False,
                      "at": [w["rect"]["x"], w["rect"]["y"]], "size": [w["rect"]["width"], w["rect"]["height"]],
                      "workspace": WORKSPACE, "floating": True, "monitor": 0, "class": app, "initialClass": app,
                      "title": w.get("name") or "", "initialTitle": w.get("name") or "", "pid": w["pid"],
                      "xwayland": w.get("shell") == "xwayland", "pinned": False, "fullscreen": 0,
                      "fullscreenClient": 0, "grouped": [], "tags": [],
                      "focusHistoryID": 0 if w.get("focused") else 1})
    return found


def answer(request):
    flags, _, command = request.rpartition("/")
    word = command.split(" ")[0]
    if "j" not in flags:
        return "ok"
    return json.dumps({
        "monitors": monitors,
        "clients": clients,
        "activewindow": lambda: next((c for c in clients() if c["focusHistoryID"] == 0), {}),
        "workspaces": lambda: [dict(WORKSPACE, monitor=monitors()[0]["name"], monitorID=0, windows=len(clients()),
                                    hasfullscreen=False, lastwindow="0x0", lastwindowtitle="")],
        "devices": lambda: {"mice": [], "keyboards": [], "tablets": [], "touch": [], "switches": []},
        "status": lambda: {"configProvider": "lua"},
    }.get(word, list)())


def listen(name, handle):
    path = os.path.join(FOLDER, name)
    server = socket.socket(socket.AF_UNIX)
    server.bind(path)
    server.listen(64)

    def serve():
        while True:
            threading.Thread(target=handle, args=(server.accept()[0],), daemon=True).start()
    threading.Thread(target=serve, daemon=True).start()


def requests(connection):
    with connection:
        try:
            connection.settimeout(5)
            request = connection.recv(65536).decode("utf-8", "replace")
            if request.startswith("[[BATCH]]"):
                text = "\n\n\n".join(answer(r.strip()) for r in request[9:].split(";") if r.strip())
            else:
                text = answer(request.strip())
            connection.sendall(text.encode())
        except OSError:
            pass


def windows_come_and_go():
    known = {}
    while True:
        now = {c["address"][2:]: c for c in clients()}
        lines = [f"openwindow>>{a},1,{c['class']},{c['title']}" for a, c in now.items() if a not in known]
        lines += [f"closewindow>>{a}" for a in known if a not in now]
        for a, c in now.items():
            if c["focusHistoryID"] == 0 and known.get(a, {}).get("focusHistoryID") != 0:
                lines += [f"activewindow>>{c['class']},{c['title']}", f"activewindowv2>>{a}"]
        known = now
        for connection in list(listeners):
            try:
                for line in lines:
                    connection.sendall((line + "\n").encode())
            except OSError:
                listeners.remove(connection)
        time.sleep(0.5)


os.makedirs(FOLDER)
listen(".socket.sock", requests)
listen(".socket2.sock", listeners.append)
print("ready", flush=True)
windows_come_and_go()
