#pragma once

#include "capture/screen_capture.h"

namespace qrious {

// macOS screen capture backend.
class MacOSCapture final : public ScreenCapture {
    Q_OBJECT

public:
    using ScreenCapture::ScreenCapture;

    void captureFullScreen() override;
    QString backendName() const override { return QStringLiteral("macos"); }
};

} // namespace qrious
