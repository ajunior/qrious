#include "macos_capture.h"

#include <QCoreApplication>
#include <QImage>
#include <QPointer>

#import <CoreGraphics/CoreGraphics.h>
#import <ScreenCaptureKit/ScreenCaptureKit.h>

// Built with ARC (CMakeLists.txt): the Objective-C objects below free
// themselves.

namespace qrious {

namespace {

QImage toQImage(CGImageRef cgImage)
{
    if (!cgImage)
        return {};
    const size_t width = CGImageGetWidth(cgImage);
    const size_t height = CGImageGetHeight(cgImage);
    QImage image(int(width), int(height), QImage::Format_RGBA8888_Premultiplied);
    if (image.isNull())
        return {};
    image.fill(Qt::transparent);

    CGColorSpaceRef colorSpace = CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx = CGBitmapContextCreate(image.bits(), width, height, 8,
                                             size_t(image.bytesPerLine()), colorSpace,
                                             kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
    if (ctx) {
        CGContextDrawImage(ctx, CGRectMake(0, 0, width, height), cgImage);
        CGContextRelease(ctx);
    }
    CGColorSpaceRelease(colorSpace);
    return ctx ? image : QImage();
}

// ScreenCaptureKit answers on its own queue: hand the result to the capture
// object on the main thread, if it still exists.
void deliver(const QPointer<MacOSCapture> &target, const QImage &image, const QString &error)
{
    QMetaObject::invokeMethod(qApp, [target, image, error] {
        if (!target)
            return;
        if (image.isNull())
            emit target->failed(error);
        else
            emit target->captured(image);
    }, Qt::QueuedConnection);
}

} // namespace

// The main display through ScreenCaptureKit's screenshot API (macOS 14+):
// CGDisplayCreateImage is gone from the macOS 15 SDK.
void MacOSCapture::captureFullScreen()
{
    if (!CGPreflightScreenCaptureAccess()) {
        CGRequestScreenCaptureAccess();
        emit failed(tr("Screen Recording permission is required. Enable QRious in "
                       "System Settings → Privacy & Security → Screen Recording, then try again."));
        return;
    }

    const QPointer<MacOSCapture> target(this);
    const QString noDisplay = tr("Could not capture the main display.");
    const CGDirectDisplayID mainDisplay = CGMainDisplayID();

    [SCShareableContent getShareableContentExcludingDesktopWindows:NO
                                               onScreenWindowsOnly:YES
                                                 completionHandler:^(SCShareableContent *content, NSError *error) {
        if (error || content.displays.count == 0) {
            deliver(target, {}, noDisplay);
            return;
        }
        SCDisplay *display = content.displays.firstObject;
        for (SCDisplay *candidate in content.displays) {
            if (candidate.displayID == mainDisplay)
                display = candidate;
        }

        SCContentFilter *filter = [[SCContentFilter alloc] initWithDisplay:display excludingWindows:@[]];
        SCStreamConfiguration *config = [[SCStreamConfiguration alloc] init];
        // Full pixel size, so small codes on a Retina screen stay readable.
        const CGFloat scale = filter.pointPixelScale;
        config.width = size_t(filter.contentRect.size.width * scale);
        config.height = size_t(filter.contentRect.size.height * scale);
        config.showsCursor = NO;

        [SCScreenshotManager captureImageWithFilter:filter
                                      configuration:config
                                  completionHandler:^(CGImageRef cgImage, NSError *captureError) {
            const QImage image = captureError ? QImage() : toQImage(cgImage);
            deliver(target, image, noDisplay);
        }];
    }];
}

} // namespace qrious
