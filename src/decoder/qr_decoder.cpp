#include "decoder/qr_decoder.h"

#if __has_include(<ZXing/ReadBarcode.h>)
#include <ZXing/ReadBarcode.h>
#else
#include <ReadBarcode.h>
#endif

#include <algorithm>

namespace qrious {

QList<QrDetection> QrDecoder::decode(const QImage &image)
{
    QList<QrDetection> results;
    if (image.isNull() || image.width() <= 0 || image.height() <= 0)
        return results;

    const QImage gray = (image.format() == QImage::Format_Grayscale8)
        ? image
        : image.convertToFormat(QImage::Format_Grayscale8);

    const ZXing::ImageView view(
        gray.constBits(),
        gray.width(),
        gray.height(),
        ZXing::ImageFormat::Lum,
        gray.bytesPerLine());

    ZXing::ReaderOptions options;
    options.setFormats(ZXing::BarcodeFormat::QRCode | ZXing::BarcodeFormat::MicroQRCode);
    options.setTryHarder(true);
    options.setTryRotate(true);
    options.setTryInvert(true);
    options.setTryDownscale(true);

    const auto barcodes = ZXing::ReadBarcodes(view, options);
    results.reserve(static_cast<qsizetype>(barcodes.size()));

    const QRect bounds(0, 0, gray.width(), gray.height());

    for (const auto &bc : barcodes) {
        if (!bc.isValid())
            continue;

        const auto pos = bc.position();
        const int minX = std::min({pos.topLeft().x, pos.topRight().x, pos.bottomLeft().x, pos.bottomRight().x});
        const int maxX = std::max({pos.topLeft().x, pos.topRight().x, pos.bottomLeft().x, pos.bottomRight().x});
        const int minY = std::min({pos.topLeft().y, pos.topRight().y, pos.bottomLeft().y, pos.bottomRight().y});
        const int maxY = std::max({pos.topLeft().y, pos.topRight().y, pos.bottomLeft().y, pos.bottomRight().y});

        QRect rect(QPoint(minX, minY), QPoint(maxX, maxY));
        rect = rect.intersected(bounds);

        QrDetection det;
        det.text = QString::fromStdString(bc.text());
        det.format = QString::fromStdString(ZXing::ToString(bc.format()));
        det.boundingRect = rect;
        results.append(std::move(det));
    }

    // Number them in reading order: rows top to bottom (codes whose tops are
    // within 40 px of the row's first share it), each row left to right. A
    // tolerance inside the sort comparator would not be a strict weak
    // ordering, which std::sort needs.
    std::sort(results.begin(), results.end(), [](const QrDetection &a, const QrDetection &b) {
        return a.boundingRect.y() < b.boundingRect.y();
    });
    for (auto row = results.begin(); row != results.end();) {
        const int top = row->boundingRect.y();
        const auto end = std::find_if(row, results.end(), [top](const QrDetection &d) {
            return d.boundingRect.y() - top > 40;
        });
        std::sort(row, end, [](const QrDetection &a, const QrDetection &b) {
            return a.boundingRect.x() < b.boundingRect.x();
        });
        row = end;
    }

    return results;
}

} // namespace qrious
