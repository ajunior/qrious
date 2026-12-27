#include "capture/screen_capture.h"
#include "controller.h"
#include "decoder/qr_decoder.h"
#include "image_provider.h"

#include <QCommandLineOption>
#include <QCommandLineParser>
#include <QCoreApplication>
#include <QFile>
#include <QGuiApplication>
#include <QIcon>
#include <QImage>
#include <QQmlApplicationEngine>
#include <QLocale>
#include <QStandardPaths>
#include <QTimer>
#include <QTranslator>

#include <freesbee/application.h>

#include <iostream>

namespace {

// Where a packaged QRious carries its .qm files, next to the program: in the
// macOS bundle's Resources, beside qrious.exe, or under the AppImage's
// usr/share (packaging/).
QString bundledTranslationsDir()
{
    const QString appDir = QCoreApplication::applicationDirPath();
#if defined(Q_OS_MACOS)
    return appDir + QStringLiteral("/../Resources/translations");
#elif defined(Q_OS_WIN)
    return appDir + QStringLiteral("/translations");
#else
    return appDir + QStringLiteral("/../share/qrious/translations");
#endif
}

// qrious_<locale>.qm from the build tree, the package, the install prefix,
// or the data directories (share/qrious/translations).
void installTranslation(QCoreApplication &app)
{
#if defined(Q_OS_MACOS) || defined(Q_OS_WIN)
    // FreesbeeUI's own strings ship in the same folder; it looks there when
    // told to (FREESBEE_TRANSLATIONS). On Linux it finds share/freesbee/ by
    // itself.
    if (!qEnvironmentVariableIsSet("FREESBEE_TRANSLATIONS"))
        qputenv("FREESBEE_TRANSLATIONS", QFile::encodeName(bundledTranslationsDir()));
#endif
    auto *translator = new QTranslator(&app);
    QStringList dirs;
#ifdef QRIOUS_BUILD_TRANSLATIONS
    dirs.append(QStringLiteral(QRIOUS_BUILD_TRANSLATIONS));
#endif
    dirs.append(bundledTranslationsDir());
#ifdef QRIOUS_INSTALL_TRANSLATIONS
    dirs.append(QStringLiteral(QRIOUS_INSTALL_TRANSLATIONS));
#endif
    dirs.append(QStandardPaths::locateAll(QStandardPaths::GenericDataLocation,
                                          QStringLiteral("qrious/translations"),
                                          QStandardPaths::LocateDirectory));
    for (const QString &dir : std::as_const(dirs)) {
        if (translator->load(QLocale::system(), QStringLiteral("qrious"), QStringLiteral("_"), dir)) {
            app.installTranslator(translator);
            return;
        }
    }
    delete translator;
}

int printDetections(const QList<qrious::QrDetection> &detections)
{
    if (detections.isEmpty())
        return 1;

    for (const auto &det : detections)
        std::cout << det.text.toStdString() << '\n';
    return 0;
}

} // namespace

int main(int argc, char *argv[])
{
    QGuiApplication app(argc, argv);
    app.setApplicationName(QStringLiteral("qrious"));
    app.setApplicationVersion(QStringLiteral(QRIOUS_VERSION));
    app.setOrganizationDomain(QStringLiteral("freesbee.dev"));
    installTranslation(app);
    // Matches qrious.desktop so Freesbee's shell ties windows to the app.
    app.setDesktopFileName(QStringLiteral("qrious"));
    app.setWindowIcon(QIcon(QStringLiteral(":/qt/qml/Qrious/assets/icons/qrious.svg")));
    // Keep the app alive while the main window hides briefly for screen capture.
    app.setQuitOnLastWindowClosed(false);

    QCommandLineParser cli;
    cli.setApplicationDescription(
        QCoreApplication::translate("main", "Read QR codes on your screen, without reaching for your phone."));
    cli.addHelpOption();
    cli.addVersionOption();

    const QCommandLineOption scanOption(
        {QStringLiteral("s"), QStringLiteral("scan")},
        QCoreApplication::translate("main", "Scan the screen immediately on launch."));
    const QCommandLineOption regionOption(
        {QStringLiteral("r"), QStringLiteral("region")},
        QCoreApplication::translate("main", "Select a screen region immediately on launch."));
    const QCommandLineOption stdoutOption(
        QStringLiteral("stdout"),
        QCoreApplication::translate("main", "Print decoded QR payload(s) to stdout and exit."));

    cli.addOption(scanOption);
    cli.addOption(regionOption);
    cli.addOption(stdoutOption);
    cli.addPositionalArgument(
        QStringLiteral("image"),
        QCoreApplication::translate("main", "Optional image file to decode."));
    cli.process(app);

    const QStringList positional = cli.positionalArguments();
    const QString imageFile = positional.isEmpty() ? QString() : positional.first();
    const bool wantStdout = cli.isSet(stdoutOption);
    const bool wantScan = cli.isSet(scanOption);
    const bool wantRegion = cli.isSet(regionOption);

    // Headless CLI mode: decode image file or screen directly to stdout.
    if (wantStdout) {
        if (!imageFile.isEmpty()) {
            const QImage image(imageFile);
            if (image.isNull()) {
                std::cerr << "qrious: could not open image: " << imageFile.toStdString() << '\n';
                return 2;
            }
            return printDetections(qrious::QrDecoder::decode(image));
        }

        auto capture = qrious::createScreenCapture(&app);
        int exitCode = 1;
        QObject::connect(capture.get(), &qrious::ScreenCapture::captured, &app,
                         [&](const QImage &image) {
            exitCode = printDetections(qrious::QrDecoder::decode(image));
            QCoreApplication::exit(exitCode);
        });
        QObject::connect(capture.get(), &qrious::ScreenCapture::failed, &app,
                         [&](const QString &reason) {
            std::cerr << "qrious: " << reason.toStdString() << '\n';
            exitCode = 2;
            QCoreApplication::exit(exitCode);
        });
        QTimer::singleShot(0, capture.get(), &qrious::ScreenCapture::captureFullScreen);
        return app.exec();
    }

    auto *imageProvider = new qrious::QriousImageProvider();
    qrious::Controller controller(imageProvider);

    QQmlApplicationEngine engine;
    Freesbee::prepareEngine(engine);
    engine.addImageProvider(QStringLiteral("qrious"), imageProvider);
    engine.setInitialProperties({
        {QStringLiteral("controller"), QVariant::fromValue(&controller)},
    });

    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app,
                     [] { QCoreApplication::exit(1); }, Qt::QueuedConnection);
    engine.loadFromModule("Qrious", "Main");

    if (!imageFile.isEmpty()) {
        QTimer::singleShot(0, &controller, [&controller, imageFile] {
            controller.decodeFile(imageFile);
        });
    } else if (wantRegion) {
        QTimer::singleShot(0, &controller, &qrious::Controller::scanRegion);
    } else if (wantScan) {
        QTimer::singleShot(0, &controller, &qrious::Controller::scanScreen);
    }

    return app.exec();
}
