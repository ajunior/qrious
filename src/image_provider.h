#pragma once

#include <QHash>
#include <QImage>
#include <QMutex>
#include <QSet>
#include <QQuickImageProvider>
#include <QString>

namespace qrious {

// Serves the latest captured screenshot and cropped QR thumbnails to QML via
// image://qrious/capture/<rev> and image://qrious/thumb/<id>.
class QriousImageProvider final : public QQuickImageProvider {
public:
    QriousImageProvider();

    void setCapture(const QImage &image);
    QString storeThumbnail(const QImage &thumb);
    // Drops every thumbnail whose URL is not in urls.
    void retainThumbnails(const QSet<QString> &urls);

    QImage requestImage(const QString &id, QSize *size, const QSize &requestedSize) override;

private:
    QMutex m_mutex;
    QImage m_capture;
    QHash<QString, QImage> m_thumbs;
    int m_nextThumbId = 1;
};

} // namespace qrious
