pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import qs.common

// The notification server: pop-ups in the corner, and a list under the clock
Singleton {
    id: root

    property var entries: []
    readonly property var popups: entries.filter(e => e.popup)
    readonly property int count: entries.length
    // New since the list was last opened (the dot by the clock)
    property int unread: 0
    readonly property bool dnd: Settings.doNotDisturb

    // The list under the clock is open: new ones go straight in it, and
    // pop-ups still open are in it too
    readonly property bool listOpen: Ui.popup === "calendar"

    function markRead() {
        unread = 0;
        for (const e of popups.slice()) hidePopup(e);
    }

    function setDnd(on) {
        Settings.doNotDisturb = on;
    }

    // ---- Apps that have sent notifications (Kirkshell Settings >
    // Notifications lists them, to turn their pop-ups off)
    function appKey(n) {
        return n.desktopEntry || n.appName || "";
    }

    function rememberApp(n, key) {
        const known = Settings.notificationApps[key];
        if (key === "" || (known && known.icon)) return;
        // (its desktop file, or one that goes by its name)
        const e = (n.desktopEntry ? DesktopEntries.heuristicLookup(n.desktopEntry) : null)
                  || (n.appName ? DesktopEntries.heuristicLookup(n.appName) : null);
        const app = { name: (e && e.name) || n.appName || key, icon: (e && e.icon) || n.appIcon || "" };
        if (known && known.name === app.name && known.icon === app.icon) return;
        const apps = Object.assign({}, Settings.notificationApps);
        apps[key] = app;
        Settings.notificationApps = apps;
    }

    function popupsOn(key) {
        return Settings.mutedApps.indexOf(key) < 0;
    }

    function setPopups(key, on) {
        const list = Array.from(Settings.mutedApps).filter(k => k !== key);
        if (!on) list.push(key);
        Settings.mutedApps = list;
    }

    function forgetApp(key) {
        const apps = Object.assign({}, Settings.notificationApps);
        delete apps[key];
        Settings.notificationApps = apps;
        setPopups(key, true);
    }

    function removeEntry(e) {
        if (!entries.includes(e)) return;
        entries = entries.filter(x => x !== e);
        unread = Math.min(unread, entries.length);
        e.destroy();
    }

    function dismiss(e) {
        if (e.notification) e.notification.dismiss();
        else removeEntry(e);
    }

    function hidePopup(e) {
        e.popup = false;
        entries = entries.slice();
        // Apps that ask not to be kept in the history
        if (e.notification && e.notification.transient) e.notification.expire();
    }

    function clearAll() {
        for (const e of entries.slice()) dismiss(e);
    }

    // Click on a notification: run its default action, or show its app
    function activate(e) {
        const n = e.notification;
        if (!n) return;
        const def = n.actions.find(a => a.identifier === "default");
        if (def) {
            def.invoke();
        } else {
            const key = n.desktopEntry || n.appName;
            const g = Tasks.groups.find(g => g.windows.length > 0 && (g.key === key || g.appId === key
                        || (g.entry && g.entry.name === n.appName)));
            if (g) Tasks.activate(g.windows[0]);
        }
        if (!n.resident) n.dismiss();
    }

    // "now", "5 min", the time, "Yesterday" or the date
    function timeText(d) {
        const now = clock.date;
        const mins = Math.floor((Math.max(now.getTime(), Date.now()) - d.getTime()) / 60000);
        if (mins < 1) return "now";
        if (mins < 60) return mins + " min";
        const day = t => new Date(t.getFullYear(), t.getMonth(), t.getDate()).getTime();
        const days = Math.round((day(now) - day(d)) / 86400000);
        if (days < 1) return Qt.formatTime(d, Settings.timeFormat(false));
        if (days < 2) return "Yesterday";
        return Qt.locale().toString(d, "MMM d");
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    Component {
        id: entryComponent
        NotifEntry {}
    }

    NotificationServer {
        id: server

        keepOnReload: false
        actionsSupported: true
        actionIconsSupported: false
        bodySupported: true
        bodyMarkupSupported: true
        bodyHyperlinksSupported: true
        imageSupported: true
        persistenceSupported: true
        inlineReplySupported: false

        onNotification: n => {
            n.tracked = true;
            const key = root.appKey(n);
            root.rememberApp(n, key);
            // urgent ones always pop up
            const showPopup = !root.listOpen && (n.urgency === NotificationUrgency.Critical || (!root.dnd && root.popupsOn(key)));
            const e = entryComponent.createObject(root, { notification: n, popup: showPopup });
            e.hide.connect(() => root.hidePopup(e));
            n.closed.connect(() => root.removeEntry(e));
            // Keep the newest 100
            if (root.entries.length >= 100) root.dismiss(root.entries[root.entries.length - 1]);
            root.entries = [e].concat(root.entries);
            if (!root.listOpen) root.unread = Math.min(root.unread + 1, root.entries.length);
        }
    }
}
