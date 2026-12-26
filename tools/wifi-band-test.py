#!/usr/bin/env python3
"""Tries kirk-wifi-band on a pretend computer: what's connected over Bluetooth, the saved networks and what's around.

    tools/wifi-band-test.py

Nothing of this computer's is asked or changed: BlueZ, NetworkManager and the clock are stand-ins. It takes a second.
"""
import contextlib
import io
import json
import os
import pathlib
import runpy
import subprocess
import sys
import tempfile
import time

SCRIPT = pathlib.Path(__file__).parent.parent / "overlay/installed/usr/local/bin/kirk-wifi-band"
HOME = "11111111-2222-3333-4444-555555555555"
BAND = "802-11-wireless.band"
HEADPHONES, SPEAKER = {"Connected": True, "Icon": "audio-headset"}, {"Connected": True, "UUIDs": ["0000110b-0000-1000"]}
NEAR = (2437, 90), (5180, 70)       # one network's access points: MHz and signal
FAILED = "Connection activation failed: The Wi-Fi network could not be found"


class Failed(Exception):
    """A command that fails: its exit status, and what it says"""


class Computer:
    """On its network's first access point, with what's given different from that"""

    def __init__(self, bluetooth=(HEADPHONES,), points=NEAR, saved=(), **more):
        self.bluetooth, self.points = bluetooth, list(points)
        self.saved = dict(saved)                        # the network, as in its file,
        self.now = dict(saved)                          # and as it is until the computer restarts
        self.mhz = more.get("mhz", points[0][0])        # where it is, or 0
        self.vpn, self.others = more.get("vpn"), more.get("others", [])
        self.wrong = more.get("wrong")                  # 5 GHz has another password
        self.picked = more.get("picked")                # somebody picks another network while it joins
        self.hidden = more.get("hidden", 0)             # how often looking around misses 5 GHz
        self.gone = list(more.get("gone", []))          # access points that are listed, but not there any more
        self.broken = more.get("broken")
        self.network, self.clock = HOME, 1_000_000_000.0
        self.asked, self.told, self.root = [], [], tempfile.mkdtemp(dir=SCRATCH)

    def sleep(self, seconds):
        self.clock += seconds

    def join(self):
        band = self.now.get(BAND) or ""
        found = [mhz for mhz, _ in self.points if not band or (mhz > 4900) == (band == "a")]
        self.asked.append(f"join {band or 'any'}")
        self.mhz = 0
        self.sleep(5)
        if band != "bg" and (self.wrong or self.picked):
            self.sleep(25)
            self.network = "another" if self.picked else ""
            raise Failed(4, "Connection activation failed: Secrets were required, but not provided")
        if not found:
            raise Failed(4, FAILED)
        self.network, self.mhz = HOME, found[0]

    def run(self, command, **_):
        try:
            out = self.answer(os.path.basename(command[0]), list(command[1:]))
            return subprocess.CompletedProcess(command, 0, out, "")
        except Failed as e:
            status, why = e.args
            said = f"Warning: nmcli and NetworkManager versions don't match.\nError: {why}\nHint: use 'journalctl'\n"
            return subprocess.CompletedProcess(command, status, "", said)

    def answer(self, program, words):
        if program == "busctl" and words[0] == "get-property":
            return f"i {int(self.clock) if int(words[2]) in [mhz for mhz, _ in self.points] else 5}\n"
        if program == "busctl":
            if self.bluetooth is None:
                raise Failed(1, "Call failed: The name is not activatable")
            devices = [{k: {"type": "", "data": v} for k, v in d.items()} for d in self.bluetooth]
            return json.dumps({"type": "a{oa{sa{sv}}}", "data": [{"/": {"org.bluez.Adapter1": {}},
                               **{f"/dev{i}": {"org.bluez.Device1": d} for i, d in enumerate(devices)}}]})
        if program == "systemctl":
            self.asked.append(" ".join(words))
            return ""
        if program == "kirk-notify":
            self.told.append(words[0])
            return ""
        assert program == "nmcli", program
        if self.broken:
            raise Failed(8, "NetworkManager is not running.")
        if words[:2] == ["-t", "-f"]:
            fields, words = words[2], words[3:]
            if words == ["device", "status"]:
                wifi = f"{'connected' if self.mhz else 'connecting (configuring)' if self.network else 'disconnected'}"
                return f"eth0:ethernet:connected:0\nwlan0:wifi:{wifi}:{self.network}\nlo:loopback:unmanaged:\n"
            if words[:3] == ["device", "wifi", "list"]:
                if words[-1] != "no":
                    self.asked.append("look")
                    self.hidden -= 1
                around = [("4E657374", *p, "WPA2") for p in self.points
                          if p[0] == self.mhz or (words[-1] != "no" and self.hidden < 0)]
                around += [("4E657374", *p, "WPA2") for p in self.gone] + self.others
                return "".join(f"{'*' if mhz == self.mhz else ' '}:{name}:{mhz} MHz:{signal}:{mhz}:{security}\n"
                               for name, mhz, signal, security in around)
            if words == ["connection", "show", "--active"]:
                return "802-3-ethernet\n802-11-wireless\n" + (f"{self.vpn}\n" if self.vpn else "")
            if words == ["connection", "show", "uuid", HOME]:
                settings = {"connection.autoconnect": "yes", "802-11-wireless.ssid": "Nest: 2",
                            "802-11-wireless.mode": "infrastructure", BAND: "", "802-11-wireless.channel": "0",
                            "802-11-wireless.bssid": "", "802-11-wireless-security.psk": "<hidden>",
                            "802-11-wireless-security.psk-flags": "0 (none)"}
                assert "connection.autoconnect" in fields
                return "".join(f"{k}:{v}\n" for k, v in {**settings, **self.now}.items())
        temporary = "--temporary" in words
        words = [w for w in words if w != "--temporary"]
        if words[:4] == ["connection", "modify", "uuid", HOME]:
            self.now.update(zip(words[4::2], words[5::2]))
            if not temporary:
                self.saved = dict(self.now)
            return ""
        if words == ["--wait", "30", "connection", "up", "uuid", HOME, "ifname", "wlan0"]:
            self.join()
            return ""
        raise AssertionError(f"nmcli {words}")

    def try_it(self, *words):
        """Runs kirk-wifi-band. Its exit status, and what it said."""
        os.environ.update(KIRK_TEST_ROOT=self.root, KIRK_TEST_BIN="/bin")
        os.makedirs(self.root + "/var/lib/kirkus", exist_ok=True)
        real = subprocess.run, time.sleep, time.monotonic, time.time, time.clock_gettime, sys.argv
        subprocess.run, time.sleep, sys.argv = self.run, self.sleep, ["kirk-wifi-band", *words]
        time.monotonic = time.time = lambda: self.clock
        time.clock_gettime = lambda _: self.clock
        said, status = io.StringIO(), 0
        try:
            with contextlib.redirect_stdout(said):
                runpy.run_path(str(SCRIPT))
        except SystemExit as e:
            status = e.code or 0
            if isinstance(status, str):
                said.write(status)
                status = 1
        finally:
            subprocess.run, time.sleep, time.monotonic, time.time, time.clock_gettime, sys.argv = real
        self.sleep(60)
        return status, said.getvalue().strip()


bad = 0


def check(what, wanted, got):
    global bad
    if wanted != got:
        bad += 1
        print(f"FAILED: {what}\n    wanted {wanted!r}\n    got    {got!r}")
    elif not what.startswith(" "):
        print("ok:", what)


def auto(what, wanted, asked=None, computer=None, then=None, **given):
    """kirk-wifi-band auto. WANTED is part of what it says ("": nothing), ASKED all it asked for."""
    computer = computer or Computer(**given)
    before = dict(computer.saved)
    computer.asked = []
    status, said = computer.try_it("auto")
    check(what, (0, wanted), (status, wanted if wanted and wanted in said else said))
    if "moved to" in wanted:
        check("  on 5 GHz, and the saved network is as it was", (5180, before, ""),
              (computer.mhz, computer.saved, computer.now.get(BAND, "")))
    else:
        check("  where it was", given.get("mhz", computer.points[0][0]) if then is None else then, computer.mhz)
    if asked is not None:
        check("  what it asked for", asked, computer.asked)
    return computer


with tempfile.TemporaryDirectory() as SCRATCH:
    again = "restart --no-block kirk-wifi-band.timer"
    c = auto("headphones connect: it moves", "moved to 5 GHz", ["look", "join a"])
    check("  it says so", ["Wi-Fi moved to 5 GHz"], c.told)
    auto("...and stays when asked again", "", [], c, mhz=5180)
    c.points, c.mhz = [(2437, 90)], 2437
    auto("...5 GHz is out of reach now: it looks again later", "on 5 GHz is 0%", ["look", "look", again], c)
    c.gone = [NEAR[1]]
    auto("...still listed, but gone: the same", "on 5 GHz is 0%", ["look", "look", again], c)
    c.points, c.gone = list(NEAR), []
    auto("...and it's back: it moves again", "moved to 5 GHz", None, c)
    check("  without saying so again", 1, len(c.told))
    for n in range(3):
        c.mhz = 2437
        auto(f"...moved back by something, time {n + 1}", "moved to 5 GHz", None, c)
    c.mhz = 2437
    auto("...that's five times in an hour: enough", "doesn't stay on 5 GHz", [], c)
    c.sleep(3600)
    auto("...an hour later", "moved to 5 GHz", None, c)

    mouse = {"Connected": True, "Icon": "input-mouse", "UUIDs": ["00001124-0000-1000"]}
    phone = {"Connected": True, "Icon": "phone", "UUIDs": ["0000110a-0000-1000"]}
    auto("a speaker that only gives its services", "moved to 5 GHz", bluetooth=[mouse, SPEAKER])
    for name, number in ("LE Audio", "0000184e"), ("hearing aids", "0000fdf0"):
        auto(name, "moved to 5 GHz", bluetooth=[{"Connected": True, "Icon": "", "UUIDs": [f"{number}-0000-1000"]}])
    auto("a mouse and a phone", "", [], bluetooth=[mouse, phone])
    auto("headphones that aren't connected", "", [], bluetooth=[{**HEADPHONES, "Connected": False}])
    auto("no Bluetooth", "", [], bluetooth=None)
    auto("on 5 GHz already", "", [], mhz=5180)
    auto("no Wi-Fi", "", [], mhz=0)
    auto("5 GHz has just gone", "on 5 GHz is 0%", ["look", "look", again], points=NEAR[:1], gone=[(5180, 90)])
    auto("a network without 5 GHz: it doesn't look again", "on 5 GHz is 0%", ["look", "look"], points=NEAR[:1])
    auto("5 GHz is weak: it looks again later", "on 5 GHz is 40%", ["look", "look", again],
         points=[(2437, 90), (5180, 40)])
    auto("the first look misses 5 GHz", "moved to 5 GHz", ["look", "look", "join a"], hidden=1)
    auto("others' 5 GHz: another name, or the same without a password", "on 5 GHz is 0%", points=NEAR[:1],
         others=[("4361666C", 5180, 90, "WPA2"), ("4E657374", 5180, 90, "")])
    auto("6 GHz only", "on 5 GHz is 0%", points=[(2437, 90), (5975, 90)])
    for name, value, why in ((BAND, "bg", "chose"), (BAND, "a", "chose"), ("802-11-wireless.channel", "6", "chose"),
                             ("802-11-wireless.bssid", "02:00:00:00:00:01", "chose"),
                             ("802-11-wireless.mode", "ap", "ordinary"),
                             ("connection.autoconnect", "no", "joined automatically"),
                             ("802-11-wireless-security.psk-flags", "1 (agent-owned)", "password"),
                             ("802-1x.password-flags", "2 (not saved)", "password")):
        auto(f"left alone: {name} {value}", why, [], saved={name: value})
    auto("a password that isn't needed", "moved to 5 GHz", saved={"802-1x.password-flags": "4 (not required)"})
    auto("a VPN", "VPN", [], vpn="vpn")
    auto("WireGuard, which doesn't mind", "moved to 5 GHz", vpn="wireguard")

    c = auto("5 GHz has another password: back to 2.4 GHz", "couldn't move", ["look", "join a", "join bg"], wrong=True)
    check("  it says nothing", [], c.told)
    auto("...and it doesn't try that again", "didn't work on 5 GHz", [], c)
    c.sleep(3600)
    auto("...for an hour", "couldn't move", ["look", "join a", "join bg"], c)
    c.sleep(3600)
    auto("...the second time, for a day", "didn't work on 5 GHz", [], c)
    c.sleep(86400)
    c.wrong = False
    auto("...and then once more", "moved to 5 GHz", None, c)
    auto("...unless somebody has picked another network by then", "couldn't move", ["look", "join a"],
         picked=True, then=0)
    c = Computer(broken=True)
    check("NetworkManager isn't running", (1, "NetworkManager is not running."), c.try_it("auto"))

    def switch(what, to, status, *wanted, **given):
        """kirk-wifi-band 5 or any. WANTED is the band that's saved, where it is, and what it asked for."""
        computer = Computer(bluetooth=[], **given)
        check(what, (status, ""), computer.try_it(to, HOME))
        check("  what came of it", wanted, (computer.saved.get(BAND, ""), computer.mhz, computer.asked))
        return computer

    print("The switch in Settings:")
    c = switch("2.4 GHz off", "5", 0, "a", 5180, ["look", "join a"], saved={"802-11-wireless.channel": "6"})
    check("  no channel any more", "", c.saved["802-11-wireless.channel"])
    switch("...on 5 GHz already", "5", 0, "a", 5180, ["look", "join a"], mhz=5180)
    switch("...for a weak 5 GHz", "5", 0, "a", 5180, ["look", "join a"], points=((2437, 90), (5180, 5)))
    switch("...5 GHz has just gone", "5", 3, "a", 2437, ["look", "look"], points=NEAR[:1], gone=[(5180, 90)])
    switch("...for a network that isn't in use", "5", 0, "a", 0, [], mhz=0)
    switch("...with no 5 GHz here: it stays connected", "5", 3, "a", 2437, ["look", "look"], points=NEAR[:1])
    switch("2.4 GHz on", "any", 0, "", 5180, [], saved={BAND: "a"}, mhz=5180)
    c = Computer(wrong=True)
    check("...joining doesn't work: 2.4 GHz stays on", (1, "It couldn't be joined on 5 GHz, so 2.4 GHz stays on. "
          "(Connection activation failed: Secrets were required, but not provided)"), c.try_it("5", HOME))
    check("  what came of it", ("", 2437, ["look", "join a", "join bg"]), (c.saved[BAND], c.mhz, c.asked))
    for words in (), ("5",), ("any", "Nest"), ("5", "--help"), ("on", HOME), ("auto", HOME):
        usage = "usage: kirk-wifi-band auto | 5 UUID | any UUID"
        check(f"kirk-wifi-band {' '.join(words)}", (1, usage), Computer().try_it(*words))

print(f"{bad} failed" if bad else "all ok")
sys.exit(bool(bad))
