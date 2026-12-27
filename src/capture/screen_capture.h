#pragma once

#include <QImage>
#include <QObject>
#include <QString>

#include <memory>

namespace qrious {

class ScreenCapture : public QObject {
    Q_OBJECT

public:
    using QObject::QObject;
    ~ScreenCapture() override = default;

    virtual void captureFullScreen() = 0;
    virtual QString backendName() const = 0;

signals:
    void captured(const QImage &image);
    void failed(const QString &reason);
};

std::unique_ptr<ScreenCapture> createScreenCapture(QObject *parent = nullptr);

} // namespace qrious
