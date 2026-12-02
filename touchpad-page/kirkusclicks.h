/*
    kirkus: "Physical clicks: Ignore" on System Settings' Touchpad page.

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#pragma once

#include <QHash>
#include <QObject>
#include <QString>
#include <QStringList>

class KWinWaylandTouchpad;

// Whether each touchpad's physical clicks are ignored (for a stuck or broken click; tapping still
// clicks). The setting lives in libinput's local overrides, read and written by
// /usr/local/bin/kirk-touchpad-clicks-apply, and is the same for everyone on the computer. A
// touchpad is known by the vendor and product numbers KWin reports for it.
class KirkusClicks : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool available READ available CONSTANT FINAL)
    Q_PROPERTY(int revision READ revision NOTIFY changed FINAL)

public:
    explicit KirkusClicks(QObject *parent = nullptr);

    bool available() const;
    int revision() const
    {
        return m_revision;
    }

    // for the page
    Q_INVOKABLE bool isIgnored(KWinWaylandTouchpad *device);
    Q_INVOKABLE bool canChange(KWinWaylandTouchpad *device);
    Q_INVOKABLE void setIgnored(KWinWaylandTouchpad *device, bool ignored);

    // for the module
    void load(); // forget what's known; each touchpad is read again when next asked about
    void defaults(const QList<KWinWaylandTouchpad *> &devices);
    bool isSaveNeeded() const;
    bool save(const QList<KWinWaylandTouchpad *> &devices); // false if not saved (cancelled or failed)
    QStringList ignoredSysNames() const;

Q_SIGNALS:
    void changed();

private:
    struct Device {
        QString vendor;
        QString product;
        QString name;
        bool known = false; // read from KWin and the helper
        bool saved = false; // what the overrides say
        bool wanted = false; // what the page shows
    };
    Device &device(const QString &sysName);

    QHash<QString, Device> m_devices;
    int m_revision = 0;
    bool m_saving = false;
};
