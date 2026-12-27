#include "capture/macos_capture.h"

#include <CoreGraphics/CoreGraphics.h>

namespace qrious {

void MacOSCapture::captureFullScreen()
{
    if (!CGPreflightScreenCaptureAccess()) {
        CGRequestScreenCaptureAccess();
        emit failed(tr("Screen Recording permission is required. Enable QRious in "
                       "System Settings → Privacy & Security → Screen Recording, then try again."));
        return;
    }

    // TODO: Adopt ScreenCaptureKit's SCScreenshotManager on macOS 15+.
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    CGImageRef cgImage = CGDisplayCreateImage(CGMainDisplayID());
#pragma clang diagnostic pop

    if (!cgImage) {
        emit failed(tr("Could not capture the main display."));
        return;
    }

    const size_t width = CGImageGetWidth(cgImage);
    const size_t height = CGImageGetHeight(cgImage);
    QImage image(static_cast<int>(width), static_cast<int>(height), QImage::Format_RGBA8888);
    image.fill(Qt::transparent);

    CGColorSpaceRef colorSpace = CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx = CGBitmapContextCreate(
        image.bits(),
        width,
        height,
        8,
        static_cast<size_t>(image.bytesPerLine()),
        colorSpace,
        kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);

    if (ctx) {
        CGContextDrawImage(ctx, CGRectMake(0, 0, width, height), cgImage);
        CGContextRelease(ctx);
    }

    CGColorSpaceRelease(colorSpace);
    CGImageRelease(cgImage);

    if (image.isNull()) {
        emit failed(tr("Could not convert captured macOS display image."));
        return;
    }

    emit captured(image);
}

} // namespace qrious
