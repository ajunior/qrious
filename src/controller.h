#pragma once

#include "capture/screen_capture.h"
#include "image_provider.h"

#include <QImage>
#include <QObject>
#include <QString>
#include <QTimer>
#include <QVariantList>
#include <QVariantMap>
#include <qqmlregistration.h>

#include <memory>

namespace qrious {

class Controller final : public QObject {
    Q_OBJECT
    QML_NAMED_ELEMENT(QriousController)
    QML_UNCREATABLE("Provided by the application")

    Q_PROPERTY(QString appVersion READ appVersion CONSTANT)
    Q_PROPERTY(QString state READ state NOTIFY stateChanged)
    Q_PROPERTY(QString errorMessage READ errorMessage NOTIFY errorMessageChanged)
    Q_PROPERTY(QString captureImageUrl READ captureImageUrl NOTIFY captureChanged)
    Q_PROPERTY(int captureWidth READ captureWidth NOTIFY captureChanged)
    Q_PROPERTY(int captureHeight READ captureHeight NOTIFY captureChanged)
    Q_PROPERTY(QVariantMap currentResult READ currentResult NOTIFY currentResultChanged)
    Q_PROPERTY(QVariantList multiResults READ multiResults NOTIFY multiResultsChanged)
    Q_PROPERTY(QVariantList history READ history NOTIFY historyChanged)
    Q_PROPERTY(int activeHistoryIndex READ activeHistoryIndex NOTIFY activeHistoryIndexChanged)

public:
    explicit Controller(QriousImageProvider *imageProvider, QObject *parent = nullptr);

    QString appVersion() const;
    QString state() const { return m_state; }
    QString errorMessage() const { return m_errorMessage; }
    QString captureImageUrl() const;
    int captureWidth() const { return m_lastCapture.width(); }
    int captureHeight() const { return m_lastCapture.height(); }
    QVariantMap currentResult() const { return m_currentResult; }
    QVariantList multiResults() const { return m_multiResults; }
    QVariantList history() const { return m_history; }
    int activeHistoryIndex() const { return m_activeHistoryIndex; }

    Q_INVOKABLE void scanScreen();
    Q_INVOKABLE void scanRegion();
    Q_INVOKABLE void decodeRegion(double nx, double ny, double nw, double nh);
    Q_INVOKABLE void cancelRegion();
    Q_INVOKABLE void decodeFile(const QString &path);
    Q_INVOKABLE void selectMultiResult(int index);
    Q_INVOKABLE void selectHistoryItem(int index);
    Q_INVOKABLE void clearHistory();
    Q_INVOKABLE void copyText(const QString &text);
    Q_INVOKABLE bool openUrl(const QString &urlString);

signals:
    void stateChanged();
    void errorMessageChanged();
    void captureChanged();
    void currentResultChanged();
    void multiResultsChanged();
    void historyChanged();
    void activeHistoryIndexChanged();

    void hideForCapture();
    void restoreAfterCapture();
    void copiedFeedback(const QString &label);

private:
    enum class CaptureMode {
        FullScreen,
        RegionSelect,
    };

    void startCapture(CaptureMode mode);
    void onScreenCaptured(const QImage &image);
    void onCaptureFailed(const QString &reason);
    void processDecodedImage(const QImage &image);
    QVariantMap buildResultMap(const QImage &sourceImage, const QRect &rect,
                               const QString &rawText, const QString &format);
    void pushHistory(const QVariantMap &result);
    void releaseUnusedThumbnails();
    void setState(const QString &next);
    void setError(const QString &message);

    QriousImageProvider *m_imageProvider = nullptr; // owned by QQmlEngine
    std::unique_ptr<ScreenCapture> m_capture;
    QTimer m_captureTimeout;

    QString m_state = QStringLiteral("ready");
    QString m_previousState = QStringLiteral("ready");
    QString m_errorMessage;
    CaptureMode m_captureMode = CaptureMode::FullScreen;

    QImage m_lastCapture;
    int m_captureRev = 0;

    QVariantMap m_currentResult;
    QVariantList m_multiResults;
    QVariantList m_history;
    int m_activeHistoryIndex = -1;
};

} // namespace qrious
