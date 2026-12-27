#include "capture/qt_capture.h"

#include <QCursor>
#include <QGuiApplication>
#include <QPixmap>
#include <QScreen>

namespace qrious {

void QtCapture::captureFullScreen()
{
    QScreen *screen = QGuiApplication::screenAt(QCursor::pos());
    if (!screen)
        screen = QGuiApplication::primaryScreen();

    if (!screen) {
        emit failed(tr("No active screen found."));
        return;
    }

    const QPixmap pixmap = screen->grabWindow(0);
    if (pixmap.isNull()) {
        emit failed(tr("Could not capture the screen."));
        return;
    }

    emit captured(pixmap.toImage());
}

} // namespace qrious
