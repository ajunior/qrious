#include "capture/screen_capture.h"
#include "capture/qt_capture.h"

#include <QGuiApplication>

#if defined(Q_OS_MACOS)
#include "capture/macos_capture.h"
#elif defined(Q_OS_UNIX)
#include "capture/wayland_capture.h"
#endif

namespace qrious {

std::unique_ptr<ScreenCapture> createScreenCapture(QObject *parent)
{
#if defined(Q_OS_MACOS)
    return std::make_unique<MacOSCapture>(parent);
#elif defined(Q_OS_UNIX)
    const QString platform = QGuiApplication::platformName();
    if (platform.startsWith(QStringLiteral("wayland"), Qt::CaseInsensitive) ||
        qEnvironmentVariableIsSet("WAYLAND_DISPLAY")) {
        return std::make_unique<WaylandCapture>(parent);
    }
    return std::make_unique<QtCapture>(parent);
#else
    return std::make_unique<QtCapture>(parent);
#endif
}

} // namespace qrious
