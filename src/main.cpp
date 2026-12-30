// SPDX-License-Identifier: MPL-2.0

#include <QApplication>
#include <QCoreApplication>
#include <QDebug>
#include <QDir>
#include <QEvent>
#include <QFile>
#include <QFileInfo>
#include <QIcon>
#include <QLibraryInfo>
#include <QLocale>
#include <QTranslator>

#include <cstdio>

#include "core/UserConfig.h"

#ifdef ABSAND_QUICK_FRONTEND
#include <QDragEnterEvent>
#include <QMimeData>
#include <QQmlApplicationEngine>
#include <QQmlComponent>
#include <QQmlContext>
#include <QQuickItem>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QTemporaryFile>

#include "app/AppBackend.h"
#include "app/ArchiveBrowser.h"
#else
#include <QWidget>

#include "ui/MainDialog.h"
#include "TestHarness.h"
#endif

namespace {

#ifdef Q_OS_WIN
QFile* g_logFile = nullptr;

// A Windows GUI application has no console, so every qDebug()/qWarning() call in
// Absand would otherwise be lost. Mirroring them into a log file keeps problems
// on end-user machines diagnosable.
void logMessageHandler(QtMsgType type, const QMessageLogContext& context, const QString& message)
{
    const QByteArray line = qFormatLogMessage(type, context, message).toUtf8() + '\n';
    std::fwrite(line.constData(), 1, static_cast<std::size_t>(line.size()), stderr);
    if (g_logFile && g_logFile->isOpen()) {
        g_logFile->write(line);
        g_logFile->flush();
    }
}

void installFileLogger()
{
    const QString logFolder = UserConfig::appConfigRoot() + QStringLiteral("/logs");
    if (!QDir().mkpath(logFolder)) {
        return;
    }

    const QString logPath = QDir(logFolder).filePath(QStringLiteral("absand.log"));
    if (QFileInfo(logPath).size() > 1024 * 1024) {
        QFile::remove(logPath);
    }

    auto* file = new QFile(logPath);
    if (!file->open(QIODevice::WriteOnly | QIODevice::Append | QIODevice::Text)) {
        delete file;
        return;
    }

    g_logFile = file;
    qSetMessagePattern(QStringLiteral("%{time yyyy-MM-dd HH:mm:ss.zzz} [%{type}] %{message}"));
    qInstallMessageHandler(&logMessageHandler);
}
#else
void installFileLogger() {}
#endif

bool loadLanguage(QApplication& app, QTranslator& translator, QTranslator& qtTranslator,
                  const QString& locale)
{
    app.removeTranslator(&translator);
    app.removeTranslator(&qtTranslator);
    QLocale::setDefault(QLocale(locale));
    const QString qtTranslations = QLibraryInfo::path(QLibraryInfo::TranslationsPath);
    if (locale != QStringLiteral("en_US")
        && (qtTranslator.load(QLocale(locale), QStringLiteral("qtbase"), QStringLiteral("_"), qtTranslations)
            || qtTranslator.load(QLocale(locale), QStringLiteral("qtbase"), QStringLiteral("_"),
                                 QDir(app.applicationDirPath()).filePath(QStringLiteral("translations"))))) {
        app.installTranslator(&qtTranslator);
    }
    if (locale == QStringLiteral("en_US")) return true;
    const QString fileName = QStringLiteral("absand_%1.qm").arg(locale);
    const QStringList roots{
        QDir(QCoreApplication::applicationDirPath()).filePath(QStringLiteral("translations")),
        QDir(QCoreApplication::applicationDirPath()).filePath(QStringLiteral("../share/absand/translations"))
    };
    for (const QString& root : roots) {
        if (translator.load(fileName, root)) {
            app.installTranslator(&translator);
            return true;
        }
    }
    qWarning() << "Could not load translation" << fileName;
    return false;
}

/// Prints the version for "--version" / "-v" and returns true when it handled the call.
bool handleVersionArgument(const QStringList& arguments)
{
    if (!arguments.contains(QStringLiteral("--version"))
        && !arguments.contains(QStringLiteral("-v"))) {
        return false;
    }
    std::printf("Absand %s\n", QCoreApplication::applicationVersion().toUtf8().constData());
    return true;
}

QStringList fileArguments(const QStringList& arguments)
{
    QStringList inputPaths;
    for (int i = 1; i < arguments.size(); ++i) {
        const QString path = arguments.at(i);
        if (path == QStringLiteral("--test") || path == QStringLiteral("-t")) {
            continue;
        }
        if (QFileInfo::exists(path)) {
            inputPaths << path;
        }
    }
    return inputPaths;
}

} // namespace

#ifdef ABSAND_QUICK_FRONTEND

// Qt Quick front end: the window is described in src/qml, and AppBackend
// supplies the logic plus the plugin schemas the settings pages render.
int main(int argc, char* argv[])
{
    QApplication app(argc, argv);

    app.setApplicationName(QStringLiteral("Absand"));
    app.setApplicationVersion(QStringLiteral(ABSAND_VERSION));
    app.setOrganizationName(QStringLiteral("Absand"));
    app.setDesktopFileName(QStringLiteral("Absand"));
    app.setWindowIcon(QIcon(QStringLiteral(":/icons/absand.png")));

    if (handleVersionArgument(app.arguments())) {
        return 0;
    }

    installFileLogger();
    qInfo() << "Absand" << QCoreApplication::applicationVersion() << "starting (Qt Quick frontend)";

    QTranslator translator;
    QTranslator qtTranslator;
    loadLanguage(app, translator, qtTranslator, UserConfig::language());

    QQuickStyle::setStyle(QStringLiteral("Fusion"));

    AppBackend backend;
    ArchiveBrowser browser;
    bool qmlWarnings = false;
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("Backend"), &backend);
    engine.rootContext()->setContextProperty(QStringLiteral("Browser"), &browser);

    QObject::connect(&backend, &AppBackend::languageChanged, &app, [&app, &translator, &qtTranslator, &engine]() {
        loadLanguage(app, translator, qtTranslator, UserConfig::language());
        engine.retranslate();
    });

    const QStringList inputPaths = fileArguments(app.arguments());
    if (!inputPaths.isEmpty()) {
        backend.addFiles(inputPaths);
    }

    const bool selfTest = app.arguments().contains(QStringLiteral("--qml-selftest"));
    if (selfTest) {
        QObject::connect(&engine, &QQmlEngine::warnings, &app,
                         [&qmlWarnings] { qmlWarnings = true; });
    }
    engine.load(QUrl(QStringLiteral("qrc:/qt/qml/Absand/Main.qml")));
    if (engine.rootObjects().isEmpty()) {
        qWarning() << "The QML front end could not be loaded.";
        return 1;
    }

    // Prints the choices the UI offers; handy when checking an installation.
    if (app.arguments().contains(QStringLiteral("--print-options"))) {
        qInfo().noquote() << "Version:" << QCoreApplication::applicationVersion();
        qInfo().noquote() << "Archive formats:";
        for (const QVariant& format : backend.formats()) {
            qInfo().noquote() << "  -" << format.toMap().value(QStringLiteral("name")).toString();
        }
        qInfo().noquote() << "Destinations:";
        for (const QVariant& destination : backend.destinations()) {
            qInfo().noquote() << "  -" << destination.toMap().value(QStringLiteral("name")).toString()
                              << "[" << destination.toMap().value(QStringLiteral("key")).toString() << "]";
        }
        qInfo().noquote() << "Password channels:";
        for (const QVariant& channel : backend.channels()) {
            qInfo().noquote() << "  -" << channel.toMap().value(QStringLiteral("name")).toString()
                              << "[" << channel.toMap().value(QStringLiteral("key")).toString() << "]";
        }
        return 0;
    }

    // Headless smoke test used by CI: instantiate every QML page once and exit.
    if (selfTest) {
        bool ok = true;
        QCoreApplication::processEvents();
        auto* window = qobject_cast<QQuickWindow*>(engine.rootObjects().first());
        auto* dropArea = window ? window->findChild<QQuickItem*>(QStringLiteral("fileDropArea")) : nullptr;
        QTemporaryFile testFile;
        if (!dropArea || !testFile.open()) {
            qWarning() << "Could not set up the QML file-drop smoke test.";
            ok = false;
        } else {
            const QPoint position = dropArea->mapToScene(dropArea->boundingRect().center()).toPoint();
            QMimeData dragData;
            dragData.setUrls({QUrl::fromLocalFile(testFile.fileName())});
            QDragEnterEvent enter(position, Qt::CopyAction, &dragData, Qt::LeftButton, Qt::NoModifier);
            QCoreApplication::sendEvent(window, &enter);

            // Exercise a desktop drag that provides its URI list on entry only.
            const int previousCount = backend.inputCount();
            QMimeData dropData;
            QDropEvent drop(position, Qt::CopyAction, &dropData, Qt::LeftButton, Qt::NoModifier);
            QCoreApplication::sendEvent(window, &drop);
            if (!drop.isAccepted() || backend.inputCount() != previousCount + 1) {
                qWarning() << "The QML file-drop test did not add the dragged file.";
                ok = false;
            }
        }

        const QStringList pages{
            QStringLiteral("qrc:/qt/qml/Absand/ArchiveBrowserPage.qml"),
        };
        for (const QString& pageUrl : pages) {
            QQmlComponent component(&engine, QUrl(pageUrl));
            QObject* page = component.create();
            if (!page) {
                qWarning().noquote() << pageUrl << "failed:" << component.errorString();
                ok = false;
                continue;
            }
            delete page;
        }
        for (const bool sendMode : { true, false }) {
            QQmlComponent component(&engine, QUrl(QStringLiteral("qrc:/qt/qml/Absand/SettingsPage.qml")));
            const QString key = sendMode ? QStringLiteral("telegram") : QStringLiteral("local_folder");
            QObject* page = component.createWithInitialProperties({
                { QStringLiteral("section"), sendMode ? 2 : 1 },
                { QStringLiteral("initialKey"), key },
            });
            if (!page) {
                qWarning().noquote() << "SettingsPage failed:" << component.errorString();
                ok = false;
                continue;
            }
            const QObject* choice = page->findChild<QObject*>(QStringLiteral("settingsPluginChoice"));
            if (!choice || choice->property("currentValue").toString() != key) {
                qWarning() << "SettingsPage did not select the requested plugin:" << key;
                ok = false;
            }
            delete page;
        }
        for (const int section : { 0, 3, 4 }) {
            QQmlComponent component(&engine, QUrl(QStringLiteral("qrc:/qt/qml/Absand/SettingsPage.qml")));
            QObject* page = component.createWithInitialProperties({{ QStringLiteral("section"), section }});
            ok = ok && page;
            delete page;
        }
        for (const auto& language : UserConfig::supportedLanguages()) {
            if (!loadLanguage(app, translator, qtTranslator, language.first)) {
                ok = false;
            }
            engine.retranslate();
            const QString label = QCoreApplication::translate("SettingsPage", "Interface language");
            if (language.first != QStringLiteral("en_US") && label == QStringLiteral("Interface language")) {
                qWarning().noquote() << "Missing translated settings label for" << language.first;
                ok = false;
            }
        }
        loadLanguage(app, translator, qtTranslator, UserConfig::language());
        engine.retranslate();
        QCoreApplication::processEvents();
        ok = ok && !qmlWarnings;
        qInfo() << "QML self test" << (ok ? "passed" : "failed");
        return ok ? 0 : 1;
    }

    return app.exec();
}

#else

// Classic widget front end.
int main(int argc, char *argv[])
{
    QApplication app(argc, argv);

    app.setApplicationName("Absand");
    app.setApplicationVersion(QStringLiteral(ABSAND_VERSION));
    app.setOrganizationName("Absand");
    app.setDesktopFileName(QStringLiteral("Absand"));
    app.setWindowIcon(QIcon(QStringLiteral(":/icons/absand.png")));

    installFileLogger();
    qInfo() << "Absand" << QCoreApplication::applicationVersion() << "starting";

    QTranslator translator;
    QTranslator qtTranslator;
    loadLanguage(app, translator, qtTranslator, UserConfig::language());

    QStringList arguments = app.arguments();
    if (handleVersionArgument(arguments)) {
        return 0;
    }
    // "-h" is left out on purpose: users type it expecting help, and it used to
    // open the developer test harness window.
    const bool showTestHarness = arguments.contains(QStringLiteral("--harness"));
    if (showTestHarness) {
        TestHarness harness;
        harness.exec();
        return 0;
    }

    const QStringList inputPaths = fileArguments(arguments);

    qDebug() << "Absand starting with" << inputPaths.size() << "input path(s)";
    MainDialog dialog(inputPaths);
    QObject::connect(&dialog, &MainDialog::languageChangeRequested, &app,
                     [&app, &translator, &qtTranslator](const QString& locale) {
        loadLanguage(app, translator, qtTranslator, locale);
        const auto widgets = app.topLevelWidgets();
        for (QWidget* widget : widgets) {
            QEvent event(QEvent::LanguageChange);
            QCoreApplication::sendEvent(widget, &event);
        }
    });
    return dialog.exec();
}

#endif