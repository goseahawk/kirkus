#!/usr/bin/env python3
"""A stand-in for KWin's input devices on the session D-Bus, for trying the Touchpad page without a
touchpad (touchpad-page/check.sh, and by hand; see DEVELOPMENT.md, "Touchpad page").

Owns org.kde.KWin and serves /org/kde/KWin/InputDevice the way KWin does, with two touchpads (a
MacBook's and a Logitech T650) and a mouse. Their properties are the ones in KWin's D-Bus interface
file, so they match the KWin the page is built against. Every property the page sets is printed.

    mock-kwin.py [KWIN_INPUTDEVICE_XML]

Needs python-dbus and python-gobject. Run it on a session bus of its own (dbus-run-session), not in
a desktop session: there KWin already owns the name.
"""
import sys
import xml.etree.ElementTree as ET

import dbus
import dbus.mainloop.glib
import dbus.service
from gi.repository import GLib

XML = sys.argv[1] if len(sys.argv) > 1 else '/usr/share/dbus-1/interfaces/org.kde.kwin.InputDevice.xml'
IFACE = 'org.kde.KWin.InputDevice'
MANAGER = 'org.kde.KWin.InputDeviceManager'
PROPS = dbus.PROPERTIES_IFACE

TYPES = {p.get('name'): p.get('type') for p in ET.parse(XML).iter('property')}
DEFAULTS = {'b': False, 'd': 0.0, 'i': 0, 'u': 0, 's': '', '(dd)': (0.0, 0.0), '(dddd)': (0.0, 0.0, 1.0, 1.0)}

TOUCHPAD = dict(
    pointer=True, touchpad=True, enabled=True, supportsDisableEvents=True, supportsLeftHanded=True,
    supportedButtons=1, supportsPointerAcceleration=True, supportsPointerAccelerationProfileFlat=True,
    supportsPointerAccelerationProfileAdaptive=True, pointerAccelerationProfileAdaptive=True,
    defaultPointerAccelerationProfileAdaptive=True, supportsDisableWhileTyping=True,
    disableWhileTyping=True, disableWhileTypingEnabledByDefault=True,
    supportsDisableEventsOnExternalMouse=True, tapFingerCount=3, tapAndDragEnabledByDefault=True,
    tapAndDrag=True, supportsNaturalScroll=True, supportsScrollTwoFinger=True, scrollTwoFinger=True,
    scrollTwoFingerEnabledByDefault=True, supportsScrollEdge=True, supportsClickMethodAreas=True,
    supportsClickMethodClickfinger=True, scrollFactor=1.0,
)
DEVICES = {
    'event5': dict(TOUCHPAD, name='bcm5974', vendor=0x05ac, product=0x0273,
                   defaultClickMethodClickfinger=True, clickMethodClickfinger=True),
    'event12': dict(TOUCHPAD, name='Logitech Rechargeable Touchpad T650', vendor=0x046d,
                    product=0x4101, supportedButtons=1 | 2 | 4, defaultClickMethodAreas=True,
                    clickMethodAreas=True, supportsMiddleEmulation=True),
    'event9': dict(pointer=True, enabled=True, name='Logitech USB Optical Mouse', vendor=0x046d,
                   product=0xc077, supportedButtons=1 | 2 | 4, supportsLeftHanded=True),
}


def default(sig):
    if sig in DEFAULTS:
        return DEFAULTS[sig]
    if sig.startswith('a{'):
        return {}
    if sig.startswith('a'):
        return []
    return None


def typed(sig, value):
    if sig == 'b':
        return dbus.Boolean(value)
    if sig == 'd':
        return dbus.Double(value)
    if sig == 'i':
        return dbus.Int32(value)
    if sig == 'u':
        return dbus.UInt32(value)
    if sig == 's':
        return dbus.String(value)
    if sig.startswith('a{'):
        return dbus.Dictionary(value, signature=sig[2:-1])
    if sig.startswith('a'):
        return dbus.Array(value, signature=sig[1:])
    if sig.startswith('('):
        return dbus.Struct(value, signature=sig[1:-1])
    raise ValueError('no value for D-Bus type ' + sig)


class Device(dbus.service.Object):
    def __init__(self, bus, sys_name, values):
        super().__init__(bus, '/org/kde/KWin/InputDevice/' + sys_name)
        self.sys_name = sys_name
        self.props = {}
        for name, sig in TYPES.items():
            try:
                self.props[name] = typed(sig, values.get(name, default(sig)))
            except (ValueError, TypeError):
                pass  # a type this stand-in has no value for; the Touchpad page doesn't read it
        self.props['sysName'] = dbus.String(sys_name)

    @dbus.service.method(PROPS, in_signature='ss', out_signature='v')
    def Get(self, interface, name):
        if name not in self.props:
            raise dbus.exceptions.DBusException('No such property: ' + name)
        return self.props[name]

    @dbus.service.method(PROPS, in_signature='s', out_signature='a{sv}')
    def GetAll(self, interface):
        return dbus.Dictionary(self.props, signature='sv')

    @dbus.service.method(PROPS, in_signature='ssv', out_signature='')
    def Set(self, interface, name, value):
        if name not in TYPES:
            raise dbus.exceptions.DBusException('No such property: ' + name)
        self.props[name] = typed(TYPES[name], value)
        print('set %s %s %s' % (self.sys_name, name, value), flush=True)
        self.PropertiesChanged(IFACE, {name: self.props[name]}, [])

    @dbus.service.signal(PROPS, signature='sa{sv}as')
    def PropertiesChanged(self, interface, changed, invalidated):
        pass


class Manager(dbus.service.Object):
    def __init__(self, bus):
        super().__init__(bus, '/org/kde/KWin/InputDevice')

    @dbus.service.method(MANAGER, out_signature='as')
    def ListPointers(self):
        return [s for s, d in DEVICES.items() if d.get('pointer')]

    @dbus.service.method(MANAGER, out_signature='as')
    def ListKeyboards(self):
        return []

    @dbus.service.method(MANAGER, out_signature='as')
    def ListTouch(self):
        return []

    @dbus.service.method(PROPS, in_signature='ss', out_signature='v')
    def Get(self, interface, name):
        if name != 'devicesSysNames':
            raise dbus.exceptions.DBusException('No such property: ' + name)
        return dbus.Array(list(DEVICES), signature='s')

    @dbus.service.signal(MANAGER, signature='s')
    def deviceAdded(self, sys_name):
        pass

    @dbus.service.signal(MANAGER, signature='s')
    def deviceRemoved(self, sys_name):
        pass


def main():
    for name in ('vendor', 'product', 'touchpad', 'tapFingerCount', 'tapToClick'):
        if name not in TYPES:
            sys.exit('mock-kwin.py: %s has no property %s' % (XML, name))
    dbus.mainloop.glib.DBusGMainLoop(set_as_default=True)
    bus = dbus.SessionBus()
    if bus.name_has_owner('org.kde.KWin'):
        sys.exit('mock-kwin.py: org.kde.KWin is taken (a real KWin?); use dbus-run-session')
    name = dbus.service.BusName('org.kde.KWin', bus)  # noqa: F841 (kept for the life of the loop)
    objects = [Manager(bus)] + [Device(bus, s, v) for s, v in DEVICES.items()]  # noqa: F841
    print('mock KWin: ' + ', '.join('%s %s' % (s, d['name']) for s, d in DEVICES.items()), flush=True)
    GLib.MainLoop().run()


if __name__ == '__main__':
    main()
