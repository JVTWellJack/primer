// Primer: capture what you hear at work and learn it from the basics up.

#include <QDate>
#include <QDir>
#include <QEventLoop>
#include <QApplication>
#include <QFont>
#include <QFontDatabase>
#include <QIcon>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkAccessManager>
#include <QNetworkRequest>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQmlNetworkAccessManagerFactory>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QStandardPaths>
#include <QTextStream>
#include <QTimer>
#include <cstdio>
#include <iostream>
#include <string>

#ifdef Q_OS_WIN
#include <windows.h>
#endif

#include "ai.h"
#include "backend.h"
#include "notifier.h"
#include "store.h"
#include "theme.h"
#include "translator.h"

namespace {
const char *kVersion = "0.1.0";

QString dataDirectory() {
    const QString home = qEnvironmentVariable("PRIMER_HOME");
    if (!home.isEmpty())
        return home;
    return QDir(QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation)).filePath("primer");
}

void usage(FILE *to) {
    std::fputs(
        "Usage: primer [command]\n\n"
        "  open                          Open the window (the default)\n"
        "  capture [text] [--context <text>] [--sensitive]\n"
        "                                Add a term to the inbox. Without text, opens a\n"
        "                                small capture window (bind it to a key).\n"
        "                                Primer builds it the next time its window is open.\n"
        "  inbox [--json]                List the inbox\n"
        "  subjects [--json]             List active subjects and their tiers\n"
        "  today [--json]                Minutes, streak, cards due and inbox\n"
        "  remind [--force]              Send the morning notification if it's due\n"
        "  export <csv|pdf> <file>       Export the learning record\n"
        "  key set                       Store the current provider's API key (read from stdin)\n"
        "  key remove                    Remove it from the keyring\n"
        "  key status                    Say whether a key is stored\n"
        "  ai [status]                   Show the AI provider and model in use\n"
        "  ai use anthropic [--model <name>]\n"
        "  ai use claude-code [--model <name>]\n"
        "                                Use your Claude plan through Claude Code\n"
        "  ai use openai --url <server> --model <name>\n"
        "                                Any OpenAI-compatible server, local or not\n"
        "  ai test                       Send a tiny request to check it works\n"
        "  ai models                     List an OpenAI-compatible server's models\n"
        "  version                       Print the version\n\n"
        "Data lives in your user data folder (~/.local/share/primer on Linux,\n"
        "%LOCALAPPDATA%\\primer on Windows), or $PRIMER_HOME when set. The API key lives in\n"
        "the system keychain under service \"primer\" and is used by Primer only.\n",
        to);
}

// Study material is Markdown written by a model, shown by Qt Quick, whose
// rich text can load images by URL. Refusing every request that isn't to a
// resource or local file means material can't make the window fetch
// anything. Links still open in the browser, only when clicked.
class OfflineNetworkAccessManager : public QNetworkAccessManager {
public:
    using QNetworkAccessManager::QNetworkAccessManager;

protected:
    QNetworkReply *createRequest(Operation op, const QNetworkRequest &request, QIODevice *data) override {
        const QString scheme = request.url().scheme();
        if (scheme == "qrc" || scheme == "file" || scheme == "data")
            return QNetworkAccessManager::createRequest(op, request, data);
        return QNetworkAccessManager::createRequest(op, QNetworkRequest(QUrl("unsupported:")), nullptr);
    }
};

class OfflineFactory : public QQmlNetworkAccessManagerFactory {
public:
    QNetworkAccessManager *create(QObject *parent) override { return new OfflineNetworkAccessManager(parent); }
};

int fail(const QString &message) {
    std::fprintf(stderr, "primer: %s\n", qPrintable(message));
    return 1;
}

QString option(QStringList &args, const QString &name) {
    const int i = args.indexOf(name);
    if (i < 0 || i + 1 >= args.size())
        return {};
    const QString value = args.at(i + 1);
    args.remove(i, 2);
    return value;
}

bool flag(QStringList &args, const QString &name) { return args.removeAll(name) > 0; }

void printJson(const QVariant &v) {
    QTextStream(stdout) << QJsonDocument::fromVariant(v).toJson(QJsonDocument::Indented);
}

// Sends the morning notification at most once a day, at or after the hour
// set in Settings. Called by the open window, and on Linux by the systemd timer.
bool remind(Store &store, Backend &backend, bool force) {
    const QString today = QDate::currentDate().toString(Qt::ISODate);
    const int hour = backend.remindHour();
    if (!force && (hour < 0 || QTime::currentTime().hour() < hour || store.setting("lastReminder") == today))
        return false;
    store.setSetting("lastReminder", today);
    const int goal = backend.dailyGoal();
    notify(QObject::tr("Primer: today's goal is %1 minutes").arg(goal), backend.digest());
    return true;
}

int runCommand(QStringList args, Store &store, Backend &backend, Ai &ai) {
    const QString command = args.takeFirst();
    const bool json = flag(args, "--json");
    QTextStream out(stdout);

    if (command == "capture") {
        const QString context = option(args, "--context");
        const bool sensitive = flag(args, "--sensitive");
        const QString text = args.join(' ').trimmed();
        if (text.isEmpty())
            return fail("nothing to capture");
        // Saved only; the open window builds it, so a quick capture never waits on the network.
        const qint64 id = store.addCapture(text.left(300), context.left(2000), sensitive);
        if (!id)
            return fail(store.error());
        if (json)
            printJson(QVariantMap{{"id", id}, {"text", text}, {"sensitive", sensitive}});
        else
            out << "Captured \"" << text << "\"" << (sensitive ? " (sensitive: it won't be sent to Claude)" : "") << "\n";
        return 0;
    }
    if (command == "inbox") {
        const QVariantList items = backend.inbox();
        if (json)
            return printJson(items), 0;
        for (const auto &v : items) {
            const QVariantMap m = v.toMap();
            out << QString("%1  %2%3\n").arg(m.value("status").toString(), -9).arg(m.value("text").toString(),
                                                                                    m.value("sensitive").toBool() ? "  [sensitive]" : "");
        }
        return 0;
    }
    if (command == "subjects") {
        const QVariantList items = backend.subjects("active");
        if (json)
            return printJson(items), 0;
        for (const auto &v : items) {
            const QVariantMap m = v.toMap();
            out << QString("%1  %2  (%3)\n").arg(m.value("tierName").toString(), -10).arg(m.value("title").toString(), m.value("domain").toString());
        }
        return 0;
    }
    if (command == "today") {
        const QVariantMap t = backend.today();
        if (json)
            return printJson(t), 0;
        out << QString("%1 of %2 minutes today · %3-day streak · %4 cards due · %5 in the inbox\n")
                   .arg(t.value("minutes").toInt()).arg(t.value("goal").toInt()).arg(t.value("streak").toInt())
                   .arg(t.value("due").toInt()).arg(t.value("inbox").toInt());
        return 0;
    }
    if (command == "remind") {
        remind(store, backend, flag(args, "--force"));
        return 0;
    }
    if (command == "export") {
        if (args.size() < 2 || (args[0] != "csv" && args[0] != "pdf"))
            return fail("usage: primer export <csv|pdf> <file>");
        QString error;
        const QString path = QDir::current().absoluteFilePath(args[1]);
        const bool ok = args[0] == "pdf" ? backend.exportPdf(path, &error) : backend.exportCsv(path, &error);
        if (!ok)
            return fail(error);
        out << "Wrote " << path << "\n";
        return 0;
    }
    if (command == "key") {
        const QString sub = args.value(0);
        if (ai.provider() == "claude-code")
            return fail("Claude Code uses its own sign-in, so there's no key to manage. Run `claude` to sign in.");
        if (sub == "status") {
            out << (ai.keyStored() ? "A key is stored in the keyring.\n" : "No key is stored.\n");
            return 0;
        }
        if (sub == "remove")
            return ai.removeKey() ? 0 : fail("couldn't remove the key");
        if (sub == "set") {
            // Read from stdin so the key never appears in shell history or the process list.
            std::string line;
            std::getline(std::cin, line);
            if (!ai.saveKey(QString::fromStdString(line)))
                return fail(ai.provider() == "anthropic"
                                ? "that doesn't look like an Anthropic API key (sk-ant-…), or the keyring refused it"
                                : "set the server address first (primer ai use openai --url …), or the keyring refused the key");
            out << "Stored in the keyring for Primer only.\n";
            return 0;
        }
        return fail("usage: primer key <set|remove|status>");
    }
    if (command == "ai") {
        const QString sub = args.isEmpty() ? QStringLiteral("status") : args.takeFirst();
        if (sub == "status") {
            const QString p = ai.provider();
            out << "Provider: " << p << "\n";
            out << "Model:    " << (ai.model().isEmpty() ? QStringLiteral("(Claude Code's default)") : ai.model()) << "\n";
            if (p == "openai")
                out << "Server:   " << ai.baseUrl() << "\n";
            out << "Ready:    " << (ai.ready() ? "yes" : "no") << "\n";
            return 0;
        }
        if (sub == "use") {
            const QString p = args.isEmpty() ? QString() : args.takeFirst();
            const QString url = option(args, "--url");
            const QString model = option(args, "--model");
            if (p != "anthropic" && p != "claude-code" && p != "openai")
                return fail("usage: primer ai use <anthropic|claude-code|openai> [--model <name>] [--url <server>]");
            if (p == "openai" && (url.isEmpty() || model.isEmpty()))
                return fail("an OpenAI-compatible provider needs --url and --model, e.g.\n"
                            "  primer ai use openai --url http://localhost:11434/v1 --model llama3.1");
            if (p == "openai" || !model.isEmpty())
                ai.configure(p, model, p == "openai" ? url : ai.baseUrl());
            else
                ai.setProvider(p);   // keeps the model last set for it
            out << "Using " << p << (ai.ready() ? ".\n" : ". It isn't ready yet: add a key with `primer key set`.\n");
            return 0;
        }
        if (sub == "test" || sub == "models") {
            QEventLoop loop;
            int code = 0;
            QObject::connect(&ai, &Ai::connectionTested, &loop, [&](bool ok, const QString &message) {
                if (ok)
                    out << message << "\n";
                else
                    std::fprintf(stderr, "primer: %s\n", qPrintable(message));
                code = ok ? 0 : 1;
                loop.quit();
            });
            QObject::connect(&ai, &Ai::modelsListed, &loop, [&](const QStringList &models, const QString &error) {
                for (const QString &m : models)
                    out << m << "\n";
                if (!error.isEmpty())
                    std::fprintf(stderr, "primer: %s\n", qPrintable(error));
                code = error.isEmpty() ? 0 : 1;
                loop.quit();
            });
            if (sub == "models") {
                if (ai.provider() != "openai")
                    return fail("listing models is for OpenAI-compatible servers");
                ai.listModels();
            } else {
                ai.testConnection();
            }
            loop.exec();
            return code;
        }
        return fail("usage: primer ai [status | use <provider> … | test | models]");
    }
    usage(stderr);
    return 1;
}
} // namespace

int main(int argc, char *argv[]) {
    QStringList args;
    for (int i = 1; i < argc; ++i)
        args << QString::fromLocal8Bit(argv[i]);
    if (args.isEmpty())
        args << "open";
    const QString command = args.first();
    const bool captureWindow = command == "capture" && args.size() == 1;
#ifdef Q_OS_WIN
    // Primer is a windowed app on Windows, which has no console of its own;
    // commands run from a terminal write to that terminal instead.
    if (command != "open" && !captureWindow && AttachConsole(ATTACH_PARENT_PROCESS)) {
        std::freopen("CONOUT$", "w", stdout);
        std::freopen("CONOUT$", "w", stderr);
        std::freopen("CONIN$", "r", stdin);
        std::ios::sync_with_stdio();
    }
#endif

    if (command == "version" || command == "--version") {
        std::printf("primer %s\n", kVersion);
        return 0;
    }
    if (command == "help" || command == "--help" || command == "-h") {
        usage(stdout);
        return 0;
    }
    const bool headless = command != "open" && !captureWindow;
    if (headless)
        qputenv("QT_QPA_PLATFORM", "offscreen");

    QApplication app(argc, argv);   // QApplication, not QGuiApplication: the tray notifications need widgets
    app.setApplicationName("primer");
    app.setApplicationDisplayName("Primer");
    app.setApplicationVersion(kVersion);
    app.setDesktopFileName("primer");
    app.setWindowIcon(QIcon::fromTheme("primer", QIcon(":/icons/primer.svg")));

    Store store(dataDirectory());
    if (!store.isOpen())
        return fail(store.error());
    Ai ai(store);
    Backend backend(store, ai);
    backend.setBuildOnCapture(!captureWindow);

    if (headless)
        return runCommand(args, store, backend, ai);

    QQuickStyle::setStyle("Material");
    Translator translator;
    app.installTranslator(&translator);
    // PRIMER_THEME_DIR renders with another Omarchy theme, for visual checks.
    // The icon font ships inside the program, so icons show on any system.
    QFontDatabase::addApplicationFont(":/fonts/fa-solid-900.ttf");
    Theme theme(qEnvironmentVariable("PRIMER_THEME_DIR"));
    QFont font(theme.uiFont());
    font.setPixelSize(13);
    app.setFont(font);

    OfflineFactory offline;   // must outlive the engine
    QQmlApplicationEngine engine;
    engine.setNetworkAccessManagerFactory(&offline);
    QObject::connect(&translator, &Translator::changed, &engine, &QQmlEngine::retranslate);
    engine.rootContext()->setContextProperty("translator", &translator);
    engine.rootContext()->setContextProperty("theme", &theme);
    engine.rootContext()->setContextProperty("backend", &backend);
    engine.rootContext()->setContextProperty("ai", &ai);
    engine.rootContext()->setContextProperty("appVersion", QString::fromLatin1(kVersion));
    engine.load(QUrl(captureWindow ? "qrc:/qml/CaptureWindow.qml" : "qrc:/qml/Main.qml"));
    if (engine.rootObjects().isEmpty())
        return 1;

    // For documentation and visual checks: PRIMER_SCREENSHOT=file.png[,page]
    // renders the window offscreen, saves it and quits.
    const QString shot = qEnvironmentVariable("PRIMER_SCREENSHOT");
    if (!shot.isEmpty()) {
        auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().first());
        const QString page = shot.section(',', 1, 1);
        const QString arg = shot.section(',', 2, 2);
        QTimer::singleShot(300, window, [window, page, arg] {
            if (!page.isEmpty())
                QMetaObject::invokeMethod(window, "show", Q_ARG(QVariant, page), Q_ARG(QVariant, arg));
        });
        QTimer::singleShot(1500, window, [window, shot] {
            window->grabWindow().save(shot.section(',', 0, 0));
            QApplication::quit();
        });
        return app.exec();
    }
    if (captureWindow)
        return app.exec();

    // Captures from the capture window or the command line are built here.
    backend.processPending(true);
    QTimer pending;
    QObject::connect(&pending, &QTimer::timeout, &backend, [&backend] { backend.processPending(false); });
    pending.start(4000);
    // The morning notification, when the window is open at the reminder hour.
    QTimer reminders;
    QObject::connect(&reminders, &QTimer::timeout, &backend, [&] { remind(store, backend, false); });
    reminders.start(10 * 60 * 1000);
    return app.exec();
}
