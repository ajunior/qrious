#pragma once

#include "capture/screen_capture.h"

#include <QVariantMap>

namespace qrious {

// Wayland screen capture backend:
// - On wlroots compositors (Freesbee / labwc, Sway, Hyprland): captures via
//   `grim -t ppm -` (uses zwlr_screencopy_v1 without temp files).
// - On GNOME / KDE / other Wayland desktops: falls back to the
//   org.freedesktop.portal.Screenshot D-Bus portal when Qt6::DBus is available.
class WaylandCapture final : public ScreenCapture {
    Q_OBJECT

public:
    using ScreenCapture::ScreenCapture;

    void captureFullScreen() override;
    QString backendName() const override { return QStringLiteral("wayland"); }

private slots:
#ifdef QRIOUS_HAVE_DBUS
    void onPortalResponse(uint response, const QVariantMap &results);
#endif

private:
    bool captureWithGrim();
    bool captureWithPortal();

#ifdef QRIOUS_HAVE_DBUS
    QString m_pendingRequestPath;
#endif
};

} // namespace qrious
