#include "backend_bridge.h"
#include "rail_embed.h"

#include <QApplication>
#include <QCommandLineParser>
#include <QPalette>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>

int main(int argc, char *argv[]) {
    QApplication app(argc, argv);
    QApplication::setApplicationName(QStringLiteral("NT-Seamless"));
    QApplication::setOrganizationName(QStringLiteral("PenguinTruck"));

    QCommandLineParser parser;
    parser.setApplicationDescription(QStringLiteral("NT-Seamless Qt6 QML control center"));
    parser.addHelpOption();
    QCommandLineOption optScreenshot(QStringLiteral("screenshot"),
                                     QStringLiteral("Capture all UI views into <dir> and exit"),
                                     QStringLiteral("dir"));
    QCommandLineOption optDark(QStringLiteral("dark"), QStringLiteral("Force dark Bottle-glass theme"));
    QCommandLineOption optLight(QStringLiteral("light"), QStringLiteral("Force light Bottle-glass theme"));
    parser.addOption(optScreenshot);
    parser.addOption(optDark);
    parser.addOption(optLight);
    parser.process(app);

    bool dark = app.palette().color(QPalette::Window).lightness() < 128;
    if (parser.isSet(optDark)) dark = true;
    if (parser.isSet(optLight)) dark = false;

    QQuickStyle::setStyle(QStringLiteral("Basic"));

    BackendBridge backend(dark, parser.value(optScreenshot));
    RailEmbedHelper railEmbed(&backend);

    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("Backend"), &backend);
    engine.rootContext()->setContextProperty(QStringLiteral("RailEmbed"), &railEmbed);

    const QUrl url(QStringLiteral("qrc:/qml/Main.qml"));
    QObject::connect(
        &engine, &QQmlApplicationEngine::objectCreated, &app,
        [url](QObject *obj, const QUrl &objUrl) {
            if (!obj && url == objUrl) {
                QCoreApplication::exit(-1);
            }
        },
        Qt::QueuedConnection);

    engine.load(url);
    return app.exec();
}
