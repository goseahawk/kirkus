/*
    kirkus: "Physical clicks: Ignore" on System Settings' Touchpad page.

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "kirkusclicks.h"

#include "kwinwaylandtouchpad.h"
#include "logging.h"

#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusReply>
#include <QDBusVariant>
#include <QEventLoop>
#include <QFileInfo>
#include <QProcess>

#include <algorithm>

namespace
{
QString helper()
{
    // KIRK_TEST_BIN: a folder with a stand-in helper, for touchpad-page/check.sh
    const QString testBin = qEnvironmentVariable("KIRK_TEST_BIN");
    return (testBin.isEmpty() ? QStringLiteral("/usr/local/bin") : testBin) + QStringLiteral("/kirk-touchpad-clicks-apply");
}

QVariant kwinProperty(const QString &sysName, const QString &property)
{
    auto message = QDBusMessage::createMethodCall(QStringLiteral("org.kde.KWin"),
                                                  QStringLiteral("/org/kde/KWin/InputDevice/") + sysName,
                                                  QStringLiteral("org.freedesktop.DBus.Properties"),
                                                  QStringLiteral("Get"));
    message << QStringLiteral("org.kde.KWin.InputDevice") << property;
    const QDBusReply<QDBusVariant> reply = QDBusConnection::sessionBus().call(message);
    return reply.isValid() ? reply.value().variant() : QVariant();
}
}

KirkusClicks::KirkusClicks(QObject *parent)
    : QObject(parent)
{
}

bool KirkusClicks::available() const
{
    return QFileInfo(helper()).isExecutable();
}

KirkusClicks::Device &KirkusClicks::device(const QString &sysName)
{
    auto it = m_devices.find(sysName);
    if (it != m_devices.end()) {
        return *it;
    }

    Device d;
    if (available()) {
        const QVariant vendor = kwinProperty(sysName, QStringLiteral("vendor"));
        const QVariant product = kwinProperty(sysName, QStringLiteral("product"));
        d.name = kwinProperty(sysName, QStringLiteral("name")).toString();
        if (vendor.isValid() && product.isValid()) {
            d.vendor = QString::number(vendor.toUInt());
            d.product = QString::number(product.toUInt());
            QProcess status;
            status.start(helper(), {QStringLiteral("status"), d.vendor, d.product});
            if (status.waitForFinished(5000) && status.exitStatus() == QProcess::NormalExit && status.exitCode() == 0) {
                d.known = true;
                d.saved = d.wanted = status.readAllStandardOutput().trimmed() == "ignore";
            }
        }
        if (!d.known) {
            qCWarning(KCM_TOUCHPAD) << "kirkus: can't read whether the physical clicks of" << sysName << "are ignored";
        }
    }
    return *m_devices.insert(sysName, d);
}

bool KirkusClicks::isIgnored(KWinWaylandTouchpad *device)
{
    return device && this->device(device->sysName()).wanted;
}

bool KirkusClicks::canChange(KWinWaylandTouchpad *device)
{
    // a touchpad that can't tap would have no way to click left
    return device && device->tapFingerCount() > 0 && this->device(device->sysName()).known;
}

void KirkusClicks::setIgnored(KWinWaylandTouchpad *device, bool ignored)
{
    if (!canChange(device)) {
        return;
    }
    Device &d = this->device(device->sysName());
    if (d.wanted != ignored) {
        d.wanted = ignored;
        ++m_revision;
        Q_EMIT changed();
    }
}

void KirkusClicks::load()
{
    m_devices.clear();
    ++m_revision;
    Q_EMIT changed();
}

void KirkusClicks::defaults(const QList<KWinWaylandTouchpad *> &devices)
{
    for (KWinWaylandTouchpad *t : devices) {
        Device &d = device(t->sysName());
        if (d.known) {
            d.wanted = false;
        }
    }
    ++m_revision;
    Q_EMIT changed();
}

bool KirkusClicks::isSaveNeeded() const
{
    return std::any_of(m_devices.cbegin(), m_devices.cend(), [](const Device &d) {
        return d.known && d.wanted != d.saved;
    });
}

QStringList KirkusClicks::ignoredSysNames() const
{
    QStringList names;
    for (auto it = m_devices.cbegin(); it != m_devices.cend(); ++it) {
        if (it->known && it->wanted) {
            names << it.key();
        }
    }
    return names;
}

bool KirkusClicks::save(const QList<KWinWaylandTouchpad *> &devices)
{
    if (!isSaveNeeded() || m_saving) {
        return true;
    }
    // Send every connected touchpad, not only the changed ones: that also replaces the single section
    // an earlier kirkus used for all touchpads with one per touchpad, keeping each as it was.
    QStringList args{helper(), QStringLiteral("set")};
    for (KWinWaylandTouchpad *t : devices) {
        const Device &d = device(t->sysName());
        if (d.known) {
            args << d.vendor << d.product << (d.wanted ? QStringLiteral("ignore") : QStringLiteral("use")) << d.name;
        }
    }

    // pkexec asks for the password in its own window; keep this one painting meanwhile
    m_saving = true;
    QProcess pkexec;
    QEventLoop wait;
    connect(&pkexec, &QProcess::finished, &wait, &QEventLoop::quit);
    connect(&pkexec, &QProcess::errorOccurred, &wait, &QEventLoop::quit);
    pkexec.start(QStringLiteral("pkexec"), args);
    if (pkexec.state() != QProcess::NotRunning) {
        wait.exec();
    }
    m_saving = false;

    if (pkexec.exitStatus() != QProcess::NormalExit || pkexec.exitCode() != 0 || pkexec.error() == QProcess::FailedToStart) {
        qCWarning(KCM_TOUCHPAD) << "kirkus: couldn't change the physical-click setting:" << pkexec.readAllStandardError().trimmed();
        return false;
    }
    for (Device &d : m_devices) {
        d.saved = d.wanted;
    }
    return true;
}

#include "moc_kirkusclicks.cpp"
