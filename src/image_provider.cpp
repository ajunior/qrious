#include "image_provider.h"

#include <QMutexLocker>

namespace qrious {

QriousImageProvider::QriousImageProvider()
    : QQuickImageProvider(QQuickImageProvider::Image)
{
}

void QriousImageProvider::setCapture(const QImage &image)
{
    QMutexLocker lock(&m_mutex);
    m_capture = image;
}

QString QriousImageProvider::storeThumbnail(const QImage &thumb)
{
    QMutexLocker lock(&m_mutex);
    const QString key = QString::number(m_nextThumbId++);
    m_thumbs.insert(key, thumb);
    return QStringLiteral("image://qrious/thumb/%1").arg(key);
}

void QriousImageProvider::clearThumbnails()
{
    QMutexLocker lock(&m_mutex);
    m_thumbs.clear();
}

QImage QriousImageProvider::requestImage(const QString &id, QSize *size, const QSize &requestedSize)
{
    QImage img;
    {
        QMutexLocker lock(&m_mutex);
        if (id.startsWith(QStringLiteral("capture/"))) {
            img = m_capture;
        } else if (id.startsWith(QStringLiteral("thumb/"))) {
            img = m_thumbs.value(id.mid(6));
        }
    }

    if (size)
        *size = img.size();

    if (!img.isNull() && requestedSize.isValid() && requestedSize.width() > 0 && requestedSize.height() > 0)
        return img.scaled(requestedSize, Qt::KeepAspectRatio, Qt::SmoothTransformation);

    return img;
}

} // namespace qrious
