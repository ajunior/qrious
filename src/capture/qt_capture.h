#pragma once

#include "capture/screen_capture.h"

namespace qrious {

// Uses Qt's native screen grabber (Windows and X11).
class QtCapture final : public ScreenCapture {
    Q_OBJECT

public:
    using ScreenCapture::ScreenCapture;

    void captureFullScreen() override;
    QString backendName() const override { return QStringLiteral("qt"); }
};

} // namespace qrious
