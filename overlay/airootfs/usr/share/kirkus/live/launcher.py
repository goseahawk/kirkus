#!/usr/bin/env python3
"""The live USB's start screen: the kirkus wordmark and version, Connect to Wi-Fi and Install kirkus
(each opens a terminal window), and Restart, Shut Down and Text Console along the bottom. Started by
kirk-live-gui, under Openbox.

Like kirkus's other windows it looks like KDE made it: Qt with KDE's Breeze style and icons, the
kirkus colours and Noto Sans. The live USB has no desktop to set those, so this does it itself."""
import configparser
import ctypes
import os
import re
import signal
import socket
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
KDEGLOBALS = "/etc/xdg/kdeglobals"      # the kirkus colours, the same file the installed system has


def screen_height():
    """How high the screen is in pixels: the primary monitor (kirk-live-gui chose it), if there are more.
    Qt isn't running yet, so this asks xrandr, or else the X server itself (0 if neither says)."""
    try:
        said = subprocess.run(["xrandr", "--listactivemonitors"], capture_output=True, text=True, timeout=5).stdout
        monitors = re.findall(r"^ *\d+: \+?(\*?)\S+ \d+/\d+x(\d+)/", said, flags=re.M)   # "0: +*eDP-1 1440/286x900/179+0+0"
        if monitors:
            return int(next((height for primary, height in monitors if primary), monitors[0][1]))
    except (OSError, subprocess.SubprocessError):
        pass
    try:
        x11 = ctypes.CDLL("libX11.so.6")
        x11.XOpenDisplay.restype = ctypes.c_void_p
        x11.XOpenDisplay.argtypes = (ctypes.c_char_p,)
        x11.XDisplayHeight.argtypes = (ctypes.c_void_p, ctypes.c_int)
        x11.XCloseDisplay.argtypes = (ctypes.c_void_p,)
        display = x11.XOpenDisplay(None)
        if not display:
            return 0
        height = x11.XDisplayHeight(display, 0)
        x11.XCloseDisplay(display)
        return height
    except (OSError, AttributeError):
        return 0


# A display scale: 100% on a screen 900 pixels high, up to 200% on big ones, in steps of 25%. Qt needs it
# before it starts.
os.environ.setdefault("QT_SCALE_FACTOR", f"{round(max(1, min(screen_height() / 900, 2)) * 4) / 4:g}")

from PyQt6.QtCore import QProcess, QSize, QSocketNotifier, Qt, QTimer               # noqa: E402
from PyQt6.QtGui import QColor, QFont, QIcon, QPalette                              # noqa: E402
from PyQt6.QtWidgets import (QAbstractButton, QApplication, QHBoxLayout, QLabel,    # noqa: E402
                             QMessageBox, QPushButton, QStyleFactory, QToolButton, QVBoxLayout, QWidget)

Role, Group = QPalette.ColorRole, QPalette.ColorGroup


class Scheme:
    """The KDE colour scheme in kdeglobals, as Qt colours."""

    # Qt's palette roles from the scheme, as KDE's platform theme sets them
    # (KColorScheme::createApplicationPalette): role, colour set, key, the role it's drawn on
    ROLES = (
        (Role.Window, "Window", "BackgroundNormal", None),
        (Role.WindowText, "Window", "ForegroundNormal", Role.Window),
        (Role.Base, "View", "BackgroundNormal", None),
        (Role.AlternateBase, "View", "BackgroundAlternate", None),
        (Role.Text, "View", "ForegroundNormal", Role.Base),
        (Role.PlaceholderText, "View", "ForegroundInactive", Role.Base),
        (Role.Link, "View", "ForegroundLink", Role.Base),
        (Role.LinkVisited, "View", "ForegroundVisited", Role.Base),
        (Role.Button, "Button", "BackgroundNormal", None),
        (Role.ButtonText, "Button", "ForegroundNormal", Role.Button),
        (Role.Highlight, "Selection", "BackgroundNormal", None),
        (Role.HighlightedText, "Selection", "ForegroundNormal", None),
        (Role.Accent, "Selection", "BackgroundNormal", None),
        (Role.ToolTipBase, "Tooltip", "BackgroundNormal", None),
        (Role.ToolTipText, "Tooltip", "ForegroundNormal", None),
    )

    def __init__(self, path=KDEGLOBALS):
        self.ini = configparser.ConfigParser(interpolation=None, strict=False)
        self.ini.optionxform = str
        try:
            self.ini.read(path, encoding="utf-8")
        except configparser.Error:
            pass

    def colour(self, colour_set, key):
        try:
            return QColor(*(int(v) for v in self.ini[f"Colors:{colour_set}"][key].split(",")[:3]))
        except (KeyError, ValueError, TypeError):
            return None

    def palette(self):
        """None if there's no scheme, which leaves Breeze's own light colours."""
        window, button = self.colour("Window", "BackgroundNormal"), self.colour("Button", "BackgroundNormal")
        if window is None or button is None:
            return None
        pal = QPalette(button, window)          # Qt works out the light and dark shades from these
        for role, colour_set, key, _ in self.ROLES:
            colour = self.colour(colour_set, key)
            if colour is not None:
                for group in (Group.Active, Group.Inactive, Group.Disabled):
                    pal.setColor(group, role, colour)
        # Disabled, as KDE's [ColorEffects:Disabled]: text fades towards what it's drawn on, then
        # everything gets 10% darker. Selections look like the window; tooltips never change.
        # (KDE also mutes selections in windows that aren't active; nothing here can be selected.)
        effects = dict(self.ini["ColorEffects:Disabled"]) if self.ini.has_section("ColorEffects:Disabled") else {}
        fade = float(effects.get("ContrastAmount", 0.65))
        dim = (1 - float(effects.get("IntensityAmount", 0.1))) ** (1 / 2.2)

        def disabled(c, under=None):
            if under is not None:
                c = QColor(*(round(a + (b - a) * fade) for a, b in zip(c.getRgb()[:3], under.getRgb()[:3])))
            return QColor(*(round(v * dim) for v in c.getRgb()[:3]))

        active = lambda role: pal.color(Group.Active, role)
        for role, _, _, under in self.ROLES:
            if role in (Role.ToolTipBase, Role.ToolTipText):
                continue
            if role in (Role.Highlight, Role.Accent):
                pal.setColor(Group.Disabled, role, disabled(active(Role.Window)))
            elif role == Role.HighlightedText:
                pal.setColor(Group.Disabled, role, disabled(active(Role.WindowText), active(Role.Window)))
            else:
                pal.setColor(Group.Disabled, role, disabled(active(role), under and active(under)))
        return pal


class Icons:
    """Breeze icons in the kirkus colours. KDE recolours Breeze's one-colour icons to the colour
    scheme (their parts are marked ColorScheme-Text and the like); Qt on its own would show them in
    Breeze's white and red, so this does what KDE does."""

    THEMES = ("breeze-dark", "breeze", "hicolor")

    def __init__(self, scheme, palette):
        self.dir = tempfile.TemporaryDirectory(prefix="kirkus-start-")
        p = lambda role: palette.color(Group.Active, role).name()
        v = lambda key, default: (scheme.colour("View", key) or QColor(default)).name()
        self.css = (f".ColorScheme-Text {{ color:{p(Role.WindowText)}; }} "
                    f".ColorScheme-Background {{ color:{p(Role.Window)}; }} "
                    f".ColorScheme-Highlight {{ color:{p(Role.Highlight)}; }} "
                    f".ColorScheme-Accent {{ color:{p(Role.Highlight)}; }} "
                    f".ColorScheme-HighlightedText {{ color:{p(Role.HighlightedText)}; }} "
                    f".ColorScheme-PositiveText {{ color:{v('ForegroundPositive', '#27ae60')}; }} "
                    f".ColorScheme-NeutralText {{ color:{v('ForegroundNeutral', '#f67400')}; }} "
                    f".ColorScheme-NegativeText {{ color:{v('ForegroundNegative', '#da4453')}; }} ")
        self.made, self.folders = {}, {}

    def find(self, name, size):
        """The file KDE and Qt would draw: the freedesktop.org icon theme rules (only the folders
        a theme lists, an exact size if there is one, else the nearest), Breeze Dark first."""
        for theme in self.THEMES:
            if theme not in self.folders:
                ini = configparser.ConfigParser(interpolation=None, strict=False)
                ini.optionxform = str
                try:
                    ini.read(f"/usr/share/icons/{theme}/index.theme", encoding="utf-8")
                    listed = ini["Icon Theme"].get("Directories", "").split(",")
                except (configparser.Error, KeyError):
                    listed = []
                self.folders[theme] = [(d, dict(ini[d])) for d in listed if ini.has_section(d)
                                       and ini[d].get("Scale", "1") == "1"]
            best = None
            for folder, info in self.folders[theme]:
                path = f"/usr/share/icons/{theme}/{folder}/{name}.svg"
                if not os.path.exists(path):
                    continue
                n = int(info.get("Size", 0))
                kind, t = info.get("Type", "Threshold"), int(info.get("Threshold", 2))
                lo, hi = ((int(info.get("MinSize", n)), int(info.get("MaxSize", n))) if kind == "Scalable"
                          else (n - t, n + t) if kind == "Threshold" else (n, n))
                distance = lo - size if size < lo else size - hi if size > hi else 0
                if best is None or distance < best[0]:
                    best = (distance, path)
            if best:
                return best[1]
        return None

    def get(self, name, size):
        """The icon for `size`, recoloured"""
        if (name, size) in self.made:
            return self.made[name, size]
        path = self.find(name, size)
        if path is None:
            return QIcon.fromTheme(name)
        try:
            svg = open(path, encoding="utf-8").read()
        except OSError:
            return QIcon.fromTheme(name)
        recoloured = re.sub(r'(<style[^>]*id="current-color-scheme"[^>]*>).*?(</style>)',
                            lambda m: m.group(1) + self.css + m.group(2), svg, count=1, flags=re.S)
        if recoloured != svg:
            path = os.path.join(self.dir.name, f"{name}-{size}.svg")
            with open(path, "w", encoding="utf-8") as f:
                f.write(recoloured)
        self.made[name, size] = QIcon(path)
        return self.made[name, size]


def version():
    try:
        return open("/etc/kirk-version").read().strip()
    except OSError:
        return ""


def scaled_font(widget, factor):
    f = QFont(widget.font())
    f.setPointSizeF(f.pointSizeF() * factor)
    widget.setFont(f)


class StatusLine(QWidget):
    """A small icon and a line of text in one of the colour scheme's text colours"""

    def __init__(self, icons, scheme):
        super().__init__()
        self.icons, self.scheme = icons, scheme
        row = QHBoxLayout(self)
        row.setContentsMargins(0, 0, 0, 0)
        row.setSpacing(6)
        self.icon, self.text = QLabel(), QLabel()
        self.room = 0           # how wide it can be: longer text ends in "…" (0: any width)
        row.addWidget(self.icon)
        row.addWidget(self.text)
        for w in (self, self.icon, self.text):
            w.setAttribute(Qt.WidgetAttribute.WA_TransparentForMouseEvents)

    def set(self, text, icon=None, colour_key="ForegroundInactive"):
        """colour_key: ForegroundInactive (dim), ForegroundPositive, ForegroundNeutral, ..."""
        if self.room:
            text = self.text.fontMetrics().elidedText(text, Qt.TextElideMode.ElideRight,
                                                      self.room - (16 + self.layout().spacing() if icon else 0))
        self.text.setText(text)
        self.icon.setVisible(icon is not None)
        if icon:
            self.icon.setPixmap(self.icons.get(icon, 16).pixmap(QSize(16, 16)))
        pal = QPalette(self.text.palette())
        colour = self.scheme.colour("View", colour_key)
        if colour is not None:
            # a disabled label keeps the disabled colour
            for group in (Group.Active, Group.Inactive):
                pal.setColor(group, self.text.foregroundRole(), colour)
        self.text.setPalette(pal)


class ActionButton(QPushButton):
    """A big Breeze button with an icon, a title and a status line. Its labels let clicks through."""
    WIDTH, MARGIN = 272, 24

    def __init__(self, icons, scheme, icon, title):
        super().__init__()
        self.setAutoDefault(False)
        self.icon_label, self.title, self.status = QLabel(), QLabel(title), StatusLine(icons, scheme)
        self.icon_label.setPixmap(icons.get(icon, 64).pixmap(QSize(64, 64)))
        scaled_font(self.title, 1.2)
        for w in (self.icon_label, self.title):
            w.setAttribute(Qt.WidgetAttribute.WA_TransparentForMouseEvents)
        lay = QVBoxLayout(self)
        lay.setContentsMargins(self.MARGIN, 24, self.MARGIN, 20)
        lay.setSpacing(6)
        for w in (self.icon_label, self.title):
            lay.addWidget(w, alignment=Qt.AlignmentFlag.AlignHCenter)
        lay.addSpacing(2)
        lay.addWidget(self.status, alignment=Qt.AlignmentFlag.AlignHCenter)
        self.setFixedWidth(self.WIDTH)
        self.status.room = self.WIDTH - 2 * self.MARGIN      # (a network's name can be long)

    def sizeHint(self):                 # room for its labels (QPushButton only counts its own text)
        return self.layout().sizeHint()

    def minimumSizeHint(self):
        return self.layout().minimumSize()


class StartScreen(QWidget):
    TERM_BG, TERM_FG, TERM_CURSOR = "#1f2025", "#f3efe6", "#9b6ef3"
    TERM_YELLOW, TERM_BOLD_YELLOW = "#f2a93b", "#f7c46e"

    def __init__(self, scheme, icons):
        super().__init__()
        self.scheme, self.icons, self.procs, self.net = scheme, icons, {}, None
        self.setWindowTitle("kirkus")
        self.setBackgroundRole(Role.Base)           # Ink, like every kirkus screen
        self.setAutoFillBackground(True)
        # there once the installer has ended, while its window is still open to read what it said
        self.installer_ended = os.path.join(icons.dir.name, "installer-ended")

        page = QVBoxLayout(self)
        page.setContentsMargins(0, 0, 0, 0)
        page.setSpacing(0)
        page.addStretch(3)

        logo = QLabel()
        logo.setPixmap(QIcon(os.path.join(HERE, "wordmark.svg")).pixmap(QSize(400, 72)))
        logo.setAlignment(Qt.AlignmentFlag.AlignCenter)
        page.addWidget(logo)
        page.addSpacing(10)
        live = QLabel(f"Live USB · {version()}".rstrip(" ·"))
        live.setAlignment(Qt.AlignmentFlag.AlignCenter)
        live.setForegroundRole(Role.PlaceholderText)
        page.addWidget(live)
        page.addSpacing(44)

        self.actions = {}
        cards = QHBoxLayout()
        cards.setSpacing(24)
        cards.addStretch()
        for key, icon, title, command in (
                ("wifi", "network-wireless", "Connect to Wi-Fi", "/usr/bin/nmtui"),
                ("install", "install", "Install kirkus",
                 f"/root/install.sh; : > '{self.installer_ended}'; echo; "
                 "read -rp 'Press Enter to close this window. '")):
            card = ActionButton(icons, scheme, icon, title)
            card.clicked.connect(lambda _=False, k=key, t=title, c=command: self.open(k, t, c))
            cards.addWidget(card)
            self.actions[key] = card
        cards.addStretch()
        page.addLayout(cards)
        page.addStretch(4)
        page.addWidget(self.footer())

        self.timer = QTimer(self, interval=2000, timeout=self.check_network)
        self.timer.start()
        self.check_network()
        self.update_actions()

    # ---- the bottom row ----
    def footer(self):
        bar = QWidget()
        row = QHBoxLayout(bar)
        row.setContentsMargins(16, 8, 16, 16)
        row.setSpacing(4)
        row.addStretch()
        for label, icon, slot in (("Restart", "system-reboot", self.restart),
                                  ("Shut Down", "system-shutdown", self.shut_down),
                                  ("Text Console", "utilities-terminal-symbolic", self.text_console)):
            b = QToolButton()
            b.setText(label)
            b.setIcon(self.icons.get(icon, 22))
            b.setIconSize(QSize(22, 22))
            b.setToolButtonStyle(Qt.ToolButtonStyle.ToolButtonTextBesideIcon)
            b.setAutoRaise(True)
            b.clicked.connect(slot)
            row.addWidget(b)
        row.addStretch()
        return bar

    # ---- what's going on ----
    def running(self, key):
        p = self.procs.get(key)
        return p is not None and p.state() != QProcess.ProcessState.NotRunning

    def check_network(self):
        p = QProcess(self)
        p.finished.connect(lambda *_: self.network_checked(p))
        p.errorOccurred.connect(lambda *_: self.network_checked(p))
        p.start("nmcli", ["-t", "-e", "no", "-f", "TYPE,STATE,CONNECTION", "device"])

    def network_checked(self, p):
        if p.property("done"):
            return
        p.setProperty("done", True)
        out = bytes(p.readAllStandardOutput()).decode(errors="replace")
        p.deleteLater()
        self.net = None
        for line in out.splitlines():
            parts = line.split(":", 2)
            if len(parts) == 3 and parts[1] == "connected" and parts[0] in ("wifi", "ethernet"):
                self.net = (parts[0], parts[2])
                break
        self.update_actions()

    def update_actions(self):
        for key, card in self.actions.items():
            card.setEnabled(not self.running(key))     # greyed out while its window is open
        wifi, install = self.actions["wifi"].status, self.actions["install"].status
        if self.running("wifi"):
            wifi.set("Already open")
        elif self.net is None:
            wifi.set("Not connected yet", "network-wireless-disconnected", "ForegroundNeutral")
        elif self.net[0] == "wifi":
            wifi.set(f"Connected to {self.net[1]}", "network-wireless-connected-100", "ForegroundPositive")
        else:
            wifi.set("Connected by cable", "network-wired-activated", "ForegroundPositive")
        install.set("Already open" if self.running("install") else "Asks before changing anything")

    # ---- doing things ----
    def keyPressEvent(self, event):
        """Enter presses the selected button, as in KDE's apps. Qt by itself only takes the space bar."""
        button = self.focusWidget()
        if event.key() in (Qt.Key.Key_Return, Qt.Key.Key_Enter) and isinstance(button, QAbstractButton):
            if not event.isAutoRepeat():
                button.click()
        else:
            super().keyPressEvent(event)

    def open(self, key, title, command):
        if self.running(key):
            return
        if key == "install" and os.path.exists(self.installer_ended):
            os.remove(self.installer_ended)
        p = QProcess(self)
        p.finished.connect(self.update_actions)
        p.start("xterm", ["-title", title, "-geometry", "100x32", "-fa", "Noto Sans Mono", "-fs", "12",
                          "-bg", self.TERM_BG, "-fg", self.TERM_FG, "-cr", self.TERM_CURSOR, "-bc",
                          "-xrm", f"*color3: {self.TERM_YELLOW}", "-xrm", f"*color11: {self.TERM_BOLD_YELLOW}",
                          "-e", "bash", "-c", command])
        self.procs[key] = p
        self.setFocus()         # or greying the button out would select the next one, without showing it
        self.update_actions()

    def installer_ok_to_stop(self, title, button, consequence):
        """If the installer is running, asks first: this would stop it halfway."""
        if not self.running("install") or os.path.exists(self.installer_ended):
            return True
        box = QMessageBox(QMessageBox.Icon.Warning, title, "The installer is still running.",
                          QMessageBox.StandardButton.Cancel, self)
        box.setInformativeText(consequence)
        go = box.addButton(button, QMessageBox.ButtonRole.DestructiveRole)
        box.setDefaultButton(QMessageBox.StandardButton.Cancel)
        box.exec()
        return box.clickedButton() is go

    def close_installer(self):
        """The installer's window is being closed (openbox.xml)"""
        if self.running("install") and self.installer_ok_to_stop(
                "Close", "Close", "Closing its window now would stop an installation halfway."):
            self.procs["install"].terminate()

    def restart(self):
        if self.installer_ok_to_stop("Restart", "Restart",
                                     "Restarting now would stop an installation halfway."):
            QProcess.startDetached("systemctl", ["reboot"])

    def shut_down(self):
        if self.installer_ok_to_stop("Shut Down", "Shut Down",
                                     "Shutting down now would stop an installation halfway."):
            QProcess.startDetached("systemctl", ["poweroff"])

    def closeEvent(self, event):
        """Closing the start screen (Alt+F4) ends the graphical session, the installer's window with it."""
        event.ignore()
        self.text_console()

    def text_console(self):
        if self.installer_ok_to_stop("Text Console", "Go to Text Console",
                                     "Going to the text console closes the installer's window, "
                                     "which would stop an installation halfway."):
            QApplication.quit()


def main():
    app = QApplication(sys.argv)
    app.setApplicationName("kirkus-start")
    app.setStyle("Breeze" if "breeze" in [k.lower() for k in QStyleFactory.keys()] else "Fusion")
    scheme = Scheme()
    palette = scheme.palette()
    if palette is not None:
        app.setPalette(palette)
    app.setFont(QFont("Noto Sans", 10))
    if "/usr/share/icons" not in QIcon.themeSearchPaths():
        QIcon.setThemeSearchPaths(QIcon.themeSearchPaths() + ["/usr/share/icons"])
    QIcon.setThemeName("breeze-dark")
    icons = Icons(scheme, app.palette())

    w = StartScreen(scheme, icons)
    # Openbox says with a signal that the installer's window is being closed. (Python only acts on one once it
    # runs again: the socket has Qt see to that.)
    signals = socket.socketpair()
    for s in signals:
        s.setblocking(False)
    signal.set_wakeup_fd(signals[1].fileno())
    signal.signal(signal.SIGUSR1, lambda *_: None)
    notifier = QSocketNotifier(signals[0].fileno(), QSocketNotifier.Type.Read)
    notifier.activated.connect(lambda *_: (signals[0].recv(64), w.close_installer()))
    w.setWindowFlags(Qt.WindowType.FramelessWindowHint)
    # over every monitor, with everything on the primary one
    primary, whole = app.primaryScreen().geometry(), app.primaryScreen().virtualGeometry()
    w.setGeometry(whole)
    w.layout().setContentsMargins(primary.left() - whole.left(), primary.top() - whole.top(),
                                  whole.right() - primary.right(), whole.bottom() - primary.bottom())
    w.winId()
    # an X "desktop" window, like Tk's "-type desktop": Openbox keeps it under the terminal
    # windows and leaves it out of Alt+Tab
    w.windowHandle().setProperty("_q_xcb_wm_window_type", 0x2)
    w.setWindowFlags(Qt.WindowType.FramelessWindowHint | Qt.WindowType.WindowStaysOnBottomHint)
    w.setFocus()                # no button is selected until Tab is pressed
    w.show()
    w.activateWindow()          # the keyboard: Openbox doesn't give it to a "desktop" window by itself
    return app.exec()


if __name__ == "__main__":
    sys.exit(main())
