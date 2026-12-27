#include "controller.h"

#include "decoder/qr_decoder.h"
#include "parser/payload.h"

#include <QClipboard>
#include <QSet>
#include <QDesktopServices>
#include <QGuiApplication>
#include <QTimer>
#include <QUrl>

#include <algorithm>
#include <cmath>

namespace qrious {

namespace {

constexpr int kCaptureDelayMs = 160;
constexpr int kCaptureTimeoutMs = 30000;
constexpr int kMaxHistory = 20;

QString kindToString(PayloadKind kind)
{
    switch (kind) {
    case PayloadKind::Link:    return QStringLiteral("link");
    case PayloadKind::OtpAuth: return QStringLiteral("otp");
    case PayloadKind::Wifi:    return QStringLiteral("wifi");
    case PayloadKind::Email:   return QStringLiteral("email");
    case PayloadKind::VCard:   return QStringLiteral("vcard");
    case PayloadKind::Text:    return QStringLiteral("text");
    }
    return QStringLiteral("text");
}

QImage cropQrThumbnail(const QImage &source, const QRect &rect)
{
    if (source.isNull())
        return {};
    if (rect.isEmpty())
        return source.scaled(128, 128, Qt::KeepAspectRatio, Qt::SmoothTransformation);

    const int pad = std::max(8, std::max(rect.width(), rect.height()) / 10);
    const QRect padded = rect.adjusted(-pad, -pad, pad, pad).intersected(source.rect());
    return source.copy(padded).scaled(128, 128, Qt::KeepAspectRatio, Qt::SmoothTransformation);
}

} // namespace

Controller::Controller(QriousImageProvider *imageProvider, QObject *parent)
    : QObject(parent)
    , m_imageProvider(imageProvider)
    , m_capture(createScreenCapture(this))
{
    connect(m_capture.get(), &ScreenCapture::captured, this, &Controller::onScreenCaptured);
    connect(m_capture.get(), &ScreenCapture::failed, this, &Controller::onCaptureFailed);

    m_captureTimeout.setSingleShot(true);
    m_captureTimeout.setInterval(kCaptureTimeoutMs);
    connect(&m_captureTimeout, &QTimer::timeout, this, [this] {
        if (m_state == QStringLiteral("capturing"))
            onCaptureFailed(tr("Screen capture timed out."));
    });
}

QString Controller::appVersion() const
{
    return QCoreApplication::applicationVersion();
}

QString Controller::captureImageUrl() const
{
    if (m_captureRev <= 0 || m_lastCapture.isNull())
        return {};
    return QStringLiteral("image://qrious/capture/%1").arg(m_captureRev);
}

void Controller::scanScreen()
{
    startCapture(CaptureMode::FullScreen);
}

void Controller::scanRegion()
{
    startCapture(CaptureMode::RegionSelect);
}

void Controller::startCapture(CaptureMode mode)
{
    if (m_state == QStringLiteral("capturing"))
        return;

    m_previousState = m_state;
    m_captureMode = mode;
    setError(QString());
    setState(QStringLiteral("capturing"));

    emit hideForCapture();
    m_captureTimeout.start();
    QTimer::singleShot(kCaptureDelayMs, this, [this] {
        m_capture->captureFullScreen();
    });
}

void Controller::onScreenCaptured(const QImage &image)
{
    m_captureTimeout.stop();
    m_lastCapture = image;
    ++m_captureRev;
    if (m_imageProvider)
        m_imageProvider->setCapture(image);
    emit captureChanged();

    if (m_captureMode == CaptureMode::RegionSelect) {
        setState(QStringLiteral("region"));
        return;
    }

    emit restoreAfterCapture();
    processDecodedImage(image);
}

void Controller::onCaptureFailed(const QString &reason)
{
    m_captureTimeout.stop();
    emit restoreAfterCapture();
    setError(reason);
    setState(QStringLiteral("error"));
}

void Controller::decodeRegion(double nx, double ny, double nw, double nh)
{
    emit restoreAfterCapture();

    if (m_lastCapture.isNull() || nw <= 0.005 || nh <= 0.005) {
        setState(m_previousState);
        return;
    }

    const int w = m_lastCapture.width();
    const int h = m_lastCapture.height();
    const QRect cropRect(
        static_cast<int>(std::round(std::clamp(nx, 0.0, 1.0) * w)),
        static_cast<int>(std::round(std::clamp(ny, 0.0, 1.0) * h)),
        std::max(1, static_cast<int>(std::round(std::clamp(nw, 0.0, 1.0) * w))),
        std::max(1, static_cast<int>(std::round(std::clamp(nh, 0.0, 1.0) * h))));

    const QRect clamped = cropRect.intersected(m_lastCapture.rect());
    if (clamped.isEmpty()) {
        setState(m_previousState);
        return;
    }

    processDecodedImage(m_lastCapture.copy(clamped));
}

void Controller::cancelRegion()
{
    emit restoreAfterCapture();
    setState(m_previousState);
}

void Controller::decodeFile(const QString &path)
{
    setError(QString());
    QImage image(path);
    if (image.isNull()) {
        setError(tr("Could not open image file: %1").arg(path));
        setState(QStringLiteral("error"));
        return;
    }

    m_lastCapture = image;
    ++m_captureRev;
    if (m_imageProvider)
        m_imageProvider->setCapture(image);
    emit captureChanged();

    processDecodedImage(image);
}

void Controller::processDecodedImage(const QImage &image)
{
    const QList<QrDetection> detections = QrDecoder::decode(image);

    if (detections.isEmpty()) {
        m_multiResults.clear();
        emit multiResultsChanged();
        releaseUnusedThumbnails();
        setState(QStringLiteral("empty_scan"));
        return;
    }

    if (detections.size() == 1) {
        const auto &det = detections.first();
        m_multiResults.clear();
        emit multiResultsChanged();

        m_currentResult = buildResultMap(image, det.boundingRect, det.text, det.format);
        emit currentResultChanged();
        pushHistory(m_currentResult);
        setState(QStringLiteral("result"));
        return;
    }

    // Multiple QR codes found: populate normalized highlight rects + list items.
    QVariantList list;
    list.reserve(detections.size());
    const double invW = image.width() > 0 ? 1.0 / image.width() : 0.0;
    const double invH = image.height() > 0 ? 1.0 / image.height() : 0.0;

    for (int i = 0; i < detections.size(); ++i) {
        const auto &det = detections.at(i);
        QVariantMap item = buildResultMap(image, det.boundingRect, det.text, det.format);
        item.insert(QStringLiteral("index"), i + 1);
        item.insert(QStringLiteral("nx"), det.boundingRect.x() * invW);
        item.insert(QStringLiteral("ny"), det.boundingRect.y() * invH);
        item.insert(QStringLiteral("nw"), det.boundingRect.width() * invW);
        item.insert(QStringLiteral("nh"), det.boundingRect.height() * invH);
        list.append(item);
    }

    m_multiResults = std::move(list);
    emit multiResultsChanged();
    releaseUnusedThumbnails();
    setState(QStringLiteral("multi"));
}

QVariantMap Controller::buildResultMap(const QImage &sourceImage, const QRect &rect,
                                       const QString &rawText, const QString &format)
{
    const ParsedPayload parsed = parsePayload(rawText.toUtf8().toStdString());

    QVariantMap map;
    map.insert(QStringLiteral("kind"), kindToString(parsed.kind));
    map.insert(QStringLiteral("raw"), QString::fromStdString(parsed.raw));
    QString title = QString::fromStdString(parsed.title);
    if (title.isEmpty())
        title = parsed.kind == PayloadKind::VCard ? tr("Contact") : tr("Empty");
    map.insert(QStringLiteral("title"), title);
    map.insert(QStringLiteral("subtitle"), QString::fromStdString(parsed.subtitle));
    map.insert(QStringLiteral("format"), format.isEmpty() ? QStringLiteral("QR Code") : format);

    if (m_imageProvider) {
        const QImage thumb = cropQrThumbnail(sourceImage, rect);
        map.insert(QStringLiteral("thumbUrl"), m_imageProvider->storeThumbnail(thumb));
    } else {
        map.insert(QStringLiteral("thumbUrl"), QString());
    }

    switch (parsed.kind) {
    case PayloadKind::Link:
        map.insert(QStringLiteral("url"), QString::fromStdString(parsed.link.url));
        map.insert(QStringLiteral("scheme"), QString::fromStdString(parsed.link.scheme).toUpper());
        map.insert(QStringLiteral("host"), QString::fromStdString(parsed.link.host));
        map.insert(QStringLiteral("isSecure"), parsed.link.isSecure);
        map.insert(QStringLiteral("hasUserInfo"), parsed.link.hasUserInfo);
        map.insert(QStringLiteral("isPunycode"), parsed.link.isPunycode);
        break;
    case PayloadKind::OtpAuth:
        map.insert(QStringLiteral("otpType"), QString::fromStdString(parsed.otp.type));
        map.insert(QStringLiteral("issuer"), QString::fromStdString(parsed.otp.issuer));
        map.insert(QStringLiteral("account"), QString::fromStdString(parsed.otp.account));
        map.insert(QStringLiteral("secret"), QString::fromStdString(parsed.otp.secret));
        map.insert(QStringLiteral("algorithm"), QString::fromStdString(parsed.otp.algorithm));
        map.insert(QStringLiteral("digits"), parsed.otp.digits);
        map.insert(QStringLiteral("period"), parsed.otp.period);
        map.insert(QStringLiteral("counter"), static_cast<qint64>(parsed.otp.counter));
        break;
    case PayloadKind::Wifi:
        map.insert(QStringLiteral("ssid"), QString::fromStdString(parsed.wifi.ssid));
        map.insert(QStringLiteral("security"), QString::fromStdString(parsed.wifi.security));
        map.insert(QStringLiteral("password"), QString::fromStdString(parsed.wifi.password));
        map.insert(QStringLiteral("hidden"), parsed.wifi.hidden);
        map.insert(QStringLiteral("subtitle"), QStringLiteral("%1 (%2)").arg(
            QString::fromStdString(parsed.wifi.ssid),
            parsed.wifi.security == "Open" ? tr("Open") : QString::fromStdString(parsed.wifi.security)));
        break;
    case PayloadKind::Email:
        map.insert(QStringLiteral("address"), QString::fromStdString(parsed.email.address));
        map.insert(QStringLiteral("subject"), QString::fromStdString(parsed.email.subject));
        map.insert(QStringLiteral("body"), QString::fromStdString(parsed.email.body));
        break;
    case PayloadKind::VCard:
        map.insert(QStringLiteral("fullName"), QString::fromStdString(parsed.vcard.fullName));
        map.insert(QStringLiteral("organization"), QString::fromStdString(parsed.vcard.organization));
        map.insert(QStringLiteral("phone"), QString::fromStdString(parsed.vcard.phone));
        map.insert(QStringLiteral("email"), QString::fromStdString(parsed.vcard.email));
        map.insert(QStringLiteral("url"), QString::fromStdString(parsed.vcard.url));
        break;
    case PayloadKind::Text:
        break;
    }

    return map;
}

void Controller::selectMultiResult(int index)
{
    if (index < 0 || index >= m_multiResults.size())
        return;

    m_currentResult = m_multiResults.at(index).toMap();
    emit currentResultChanged();
    pushHistory(m_currentResult);
    setState(QStringLiteral("result"));
}

void Controller::selectHistoryItem(int index)
{
    if (index < 0 || index >= m_history.size())
        return;

    m_activeHistoryIndex = index;
    emit activeHistoryIndexChanged();
    m_currentResult = m_history.at(index).toMap();
    emit currentResultChanged();
    setState(QStringLiteral("result"));
}

void Controller::clearHistory()
{
    m_history.clear();
    m_activeHistoryIndex = -1;
    emit historyChanged();
    emit activeHistoryIndexChanged();

    if (m_state == QStringLiteral("result")) {
        m_currentResult.clear();
        emit currentResultChanged();
        setState(QStringLiteral("ready"));
    }
    releaseUnusedThumbnails();
}

// Thumbnails live as long as the history, the current result or the list of
// codes on screen shows them: nothing piles up over a long session.
void Controller::releaseUnusedThumbnails()
{
    if (!m_imageProvider)
        return;
    QSet<QString> used;
    const auto add = [&used](const QVariantMap &result) {
        used.insert(result.value(QStringLiteral("thumbUrl")).toString());
    };
    add(m_currentResult);
    for (const QVariant &item : std::as_const(m_history))
        add(item.toMap());
    for (const QVariant &item : std::as_const(m_multiResults))
        add(item.toMap());
    m_imageProvider->retainThumbnails(used);
}

void Controller::pushHistory(const QVariantMap &result)
{
    const QString raw = result.value(QStringLiteral("raw")).toString();
    for (int i = 0; i < m_history.size(); ++i) {
        if (m_history.at(i).toMap().value(QStringLiteral("raw")).toString() == raw) {
            m_history.removeAt(i);
            break;
        }
    }

    m_history.prepend(result);
    while (m_history.size() > kMaxHistory)
        m_history.removeLast();

    m_activeHistoryIndex = 0;
    emit historyChanged();
    emit activeHistoryIndexChanged();
    releaseUnusedThumbnails();
}

void Controller::copyText(const QString &text)
{
    if (QClipboard *cb = QGuiApplication::clipboard())
        cb->setText(text);
    emit copiedFeedback(tr("Copied to clipboard"));
}

bool Controller::openUrl(const QString &urlString)
{
    const QUrl url(urlString);
    const QString scheme = url.scheme().toLower();
    if (!url.isValid() || (scheme != QStringLiteral("https") &&
                           scheme != QStringLiteral("http") &&
                           scheme != QStringLiteral("mailto"))) {
        return false;
    }
    return QDesktopServices::openUrl(url);
}

void Controller::setState(const QString &next)
{
    if (m_state == next)
        return;
    m_state = next;
    emit stateChanged();
}

void Controller::setError(const QString &message)
{
    if (m_errorMessage == message)
        return;
    m_errorMessage = message;
    emit errorMessageChanged();
}

} // namespace qrious
