#pragma once

#include <QImage>
#include <QList>
#include <QRect>
#include <QString>

namespace qrious {

struct QrDetection {
    QString text;
    QString format;
    QRect boundingRect;
};

class QrDecoder {
public:
    static QList<QrDetection> decode(const QImage &image);
};

} // namespace qrious
