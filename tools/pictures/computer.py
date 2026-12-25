#!/usr/bin/env python3
"""A pretend laptop for the pictures: a battery, Wi-Fi and Bluetooth, as the desktop asks the system for them.

usage: computer.py ADDRESS        (DBUS_SYSTEM_BUS_ADDRESS, a message bus of its own; runs until it's stopped)

UPower, NetworkManager and BlueZ are python-dbusmock's. Prints "ready" when everything is there.
"""
import os
import subprocess
import sys
import time

import dbus

os.environ["DBUS_SYSTEM_BUS_ADDRESS"] = sys.argv[1]
mocks = [subprocess.Popen([sys.executable, "-m", "dbusmock", "--system", "--template", *t], stdout=subprocess.DEVNULL)
         for t in (("upower", "--parameters", '{"OnBattery": true}'), ("networkmanager",), ("bluez5",))]
bus = dbus.SystemBus()


def mock(name, path):
    for _ in range(100):
        if bus.name_has_owner(name):
            return dbus.Interface(bus.get_object(name, path), {
                "org.freedesktop.UPower": "org.freedesktop.DBus.Mock",
                "org.freedesktop.NetworkManager": "org.freedesktop.DBus.Mock",
                "org.bluez": "org.bluez.Mock"}[name])
        time.sleep(0.1)
    sys.exit(f"{name} didn't start")


power = mock("org.freedesktop.UPower", "/org/freedesktop/UPower")
hours = lambda h: dbus.Int64(h * 3600)
power.AddDischargingBattery("battery_BAT0", "Battery", 82.0, hours(5.5))
# (type 2: a battery; state 2: in use)
power.SetupDisplayDevice(2, 2, 82.0, 42.0, 51.0, 7.6, hours(5.5), dbus.Int64(0), True, "battery-good-symbolic", 1)

net = mock("org.freedesktop.NetworkManager", "/org/freedesktop/NetworkManager")
# (Quickshell asks for GetAllDevices, which the mock doesn't have)
net.AddMethod("org.freedesktop.NetworkManager", "GetAllDevices", "", "ao",
              "ret = self.Get('org.freedesktop.NetworkManager', 'Devices')")
wifi = net.AddWiFiDevice("wifi0", "wlan0", 100)                       # (100: connected)
points = {}
for i, (name, strength, security) in enumerate((("Nest", 88, 0x100), ("Library", 61, 0x100), ("Café", 44, 0))):
    points[name] = net.AddAccessPoint(wifi, f"ap{i}", name, f"00:23:F8:7E:12:B{i}", 2, 5180, 540000,
                                      dbus.Byte(strength), dbus.UInt32(security))
home = net.AddWiFiConnection(wifi, "nest", "Nest", "wpa-psk")
net.AddActiveConnection([wifi], home, points["Nest"], "active0", 2)

blue = mock("org.bluez", "/org/bluez")
blue.AddAdapter("hci0", "laptop")
blue.AddDevice("hci0", "11:22:33:44:55:66", "Headphones")
blue.PairDevice("hci0", "11:22:33:44:55:66")
blue.ConnectDevice("hci0", "11:22:33:44:55:66")

print("ready", flush=True)
for m in mocks:
    m.wait()
