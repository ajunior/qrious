#include "capture/wayland_capture.h"

#include <QFile>
#include <QProcess>
#include <QStandardPaths>
#include <QUrl>

#ifdef QRIOUS_HAVE_DBUS
#include <QDBusConnection>
#include <QDBusInterface>
#include <QDBusObjectPath>
#include <QDBusReply>
#include <QUuid>
#endif

namespace qrious {

void WaylandCapture::captureFullScreen()
{
    if (captureWithGrim())
        return;

    if (captureWithPortal())
        return;

    emit failed(tr("Wayland screen capture requires 'grim' (on Freesbee/labwc or wlroots) "
                   "or xdg-desktop-portal."));
}

bool WaylandCapture::captureWithGrim()
{
    const QString grim = QStandardPaths::findExecutable(QStringLiteral("grim"));
    if (grim.isEmpty())
        return false;

    auto *proc = new QProcess(this);
    connect(proc, QOverload<int, QProcess::ExitStatus>::of(&QProcess::finished),
            this, [this, proc](int exitCode, QProcess::ExitStatus status) {
        const QByteArray stdoutData = proc->readAllStandardOutput();
        const QString stderrText = QString::fromUtf8(proc->readAllStandardError()).trimmed();
        proc->deleteLater();

        if (status != QProcess::NormalExit || exitCode != 0) {
            emit failed(stderrText.isEmpty()
                ? tr("grim exited with an error.")
                : tr("Screen capture failed: %1").arg(stderrText));
            return;
        }

        QImage image;
        if (!image.loadFromData(stdoutData, "PPM")) {
            emit failed(tr("Could not decode captured screen image."));
            return;
        }

        emit captured(image);
    });

    connect(proc, &QProcess::errorOccurred, this, [this, proc](QProcess::ProcessError error) {
        // Only a failed start ends here: a crash also emits finished(), which
        // already reports it (once).
        if (error != QProcess::FailedToStart)
            return;
        const QString err = proc->errorString();
        proc->deleteLater();
        emit failed(tr("Could not start grim: %1").arg(err));
    });

    proc->start(grim, {QStringLiteral("-t"), QStringLiteral("ppm"), QStringLiteral("-")});
    return true;
}

bool WaylandCapture::captureWithPortal()
{
#ifdef QRIOUS_HAVE_DBUS
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.isConnected())
        return false;

    QDBusInterface portal(
        QStringLiteral("org.freedesktop.portal.Desktop"),
        QStringLiteral("/org/freedesktop/portal/desktop"),
        QStringLiteral("org.freedesktop.portal.Screenshot"),
        bus);
    if (!portal.isValid())
        return false;

    // Clean up any stale pending subscription first.
    if (!m_pendingRequestPath.isEmpty()) {
        bus.disconnect(
            QStringLiteral("org.freedesktop.portal.Desktop"),
            m_pendingRequestPath,
            QStringLiteral("org.freedesktop.portal.Request"),
            QStringLiteral("Response"),
            this,
            SLOT(onPortalResponse(uint,QVariantMap)));
        m_pendingRequestPath.clear();
    }

    // Per the XDG Desktop Portal spec, subscribe to the predictable Request
    // object path BEFORE calling Screenshot so fast responses are never missed.
    const QString token = QStringLiteral("qrious_%1")
        .arg(QUuid::createUuid().toString(QUuid::Id128));
    QString sender = bus.baseService();
    if (sender.startsWith(QLatin1Char(':')))
        sender.remove(0, 1);
    sender.replace(QLatin1Char('.'), QLatin1Char('_'));

    const QString expectedPath = QStringLiteral("/org/freedesktop/portal/desktop/request/%1/%2")
        .arg(sender, token);

    const bool connected = bus.connect(
        QStringLiteral("org.freedesktop.portal.Desktop"),
        expectedPath,
        QStringLiteral("org.freedesktop.portal.Request"),
        QStringLiteral("Response"),
        this,
        SLOT(onPortalResponse(uint,QVariantMap)));
    if (!connected) {
        qWarning("qrious: failed to subscribe to portal response at %s", qPrintable(expectedPath));
        return false;
    }
    m_pendingRequestPath = expectedPath;

    QVariantMap options;
    options.insert(QStringLiteral("handle_token"), token);
    options.insert(QStringLiteral("interactive"), false);

    QDBusReply<QDBusObjectPath> reply = portal.call(
        QStringLiteral("Screenshot"),
        QString(),
        options);
    if (!reply.isValid()) {
        bus.disconnect(
            QStringLiteral("org.freedesktop.portal.Desktop"),
            m_pendingRequestPath,
            QStringLiteral("org.freedesktop.portal.Request"),
            QStringLiteral("Response"),
            this,
            SLOT(onPortalResponse(uint,QVariantMap)));
        m_pendingRequestPath.clear();
        qWarning("qrious: portal Screenshot call failed: %s",
                 qPrintable(reply.error().message()));
        return false;
    }

    // If the portal returned a different path than predicted, re-subscribe.
    const QString actualPath = reply.value().path();
    if (!actualPath.isEmpty() && actualPath != m_pendingRequestPath) {
        bus.disconnect(
            QStringLiteral("org.freedesktop.portal.Desktop"),
            m_pendingRequestPath,
            QStringLiteral("org.freedesktop.portal.Request"),
            QStringLiteral("Response"),
            this,
            SLOT(onPortalResponse(uint,QVariantMap)));
        m_pendingRequestPath = actualPath;
        bus.connect(
            QStringLiteral("org.freedesktop.portal.Desktop"),
            m_pendingRequestPath,
            QStringLiteral("org.freedesktop.portal.Request"),
            QStringLiteral("Response"),
            this,
            SLOT(onPortalResponse(uint,QVariantMap)));
    }
    return true;
#else
    return false;
#endif
}

#ifdef QRIOUS_HAVE_DBUS
void WaylandCapture::onPortalResponse(uint response, const QVariantMap &results)
{
    if (!m_pendingRequestPath.isEmpty()) {
        QDBusConnection::sessionBus().disconnect(
            QStringLiteral("org.freedesktop.portal.Desktop"),
            m_pendingRequestPath,
            QStringLiteral("org.freedesktop.portal.Request"),
            QStringLiteral("Response"),
            this,
            SLOT(onPortalResponse(uint,QVariantMap)));
        m_pendingRequestPath.clear();
    }

    if (response != 0) {
        emit failed(tr("Screen capture was cancelled."));
        return;
    }

    const QString uri = results.value(QStringLiteral("uri")).toString();
    const QString localPath = QUrl(uri).toLocalFile();
    QImage image(localPath);
    if (!localPath.isEmpty())
        QFile::remove(localPath);

    if (image.isNull()) {
        qWarning("qrious: portal returned unreadable screenshot URI: %s", qPrintable(uri));
        emit failed(tr("Could not read screenshot returned by portal."));
        return;
    }

    emit captured(image);
}
#endif

} // namespace qrious
