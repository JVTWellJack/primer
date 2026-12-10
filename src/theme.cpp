// Theme watching follows Omacut (MIT, David Heinemeier Hansson).
#include "theme.h"

#include <QColor>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QFontDatabase>
#include <QJsonDocument>
#include <QJsonObject>
#include <QRegularExpression>
#include <QStandardPaths>
#include <cmath>

namespace {
// A neutral dark palette for machines without Omarchy, keyed like
// colors.toml so a theme can override any part of it.
const QHash<QString, QString> &fallback() {
    static const QHash<QString, QString> colors = {
        {"accent", "#FFD60A"}, {"selection", "#2c2f36"}, {"muted", "#4a4f5a"},
        {"background", "#16181c"}, {"dark_background", "#111317"}, {"darker_background", "#0c0d10"},
        {"lighter_background", "#1e2126"}, {"foreground", "#b9bec7"}, {"dark_foreground", "#6b7280"},
        {"light_foreground", "#cfd3da"}, {"bright_foreground", "#e8eaee"},
        {"red", "#e5626f"}, {"orange", "#e8925b"}, {"yellow", "#e4b95b"}, {"green", "#7fbf7a"},
        {"cyan", "#5fb3b3"}, {"blue", "#6ea8fe"}, {"magenta", "#b48ead"},
    };
    return colors;
}

double luminance(const QColor &c) {
    auto linear = [](double v) { return v <= .04045 ? v / 12.92 : std::pow((v + .055) / 1.055, 2.4); };
    return .2126 * linear(c.redF()) + .7152 * linear(c.greenF()) + .0722 * linear(c.blueF());
}

QString mix(const QString &a, const QString &b, double t) {
    const QColor x(a), y(b);
    return QColor::fromRgbF(x.redF() + (y.redF() - x.redF()) * t, x.greenF() + (y.greenF() - x.greenF()) * t,
                            x.blueF() + (y.blueF() - x.blueF()) * t).name();
}

QString firstFamily(const QStringList &candidates, const QString &fallbackFamily) {
    const QStringList families = QFontDatabase::families();
    for (const auto &c : candidates)
        if (families.contains(c, Qt::CaseInsensitive))
            return c;
    return fallbackFamily;
}
}

Theme::Theme(const QString &directory, QObject *parent, const QString &hyprctl)
    : QObject(parent),
      m_directory(directory.isEmpty() ? QDir::homePath() + "/.local/state/omarchy/current" : directory) {
    // Adwaita Sans ships with Omarchy and reads well at the small sizes a
    // dense compliance view needs; identifiers use a monospace face so
    // control numbers line up.
    m_uiFont = firstFamily({"Adwaita Sans", "Inter", "Noto Sans", "Liberation Sans"}, "sans-serif");
    m_monoFont = firstFamily({"Adwaita Mono", "JetBrainsMono Nerd Font", "JetBrains Mono", "Liberation Mono"},
                             "monospace");

    m_debounce.setSingleShot(true);
    m_debounce.setInterval(80);
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, this, [this] { m_debounce.start(); });
    connect(&m_watcher, &QFileSystemWatcher::fileChanged, this, [this] { m_debounce.start(); });
    connect(&m_debounce, &QTimer::timeout, this, &Theme::reload);

    // Corners follow Hyprland's effective rounding, which themes and personal
    // overrides can both set, so ask hyprctl rather than reading its config.
    m_hyprctl = !hyprctl.isEmpty() ? hyprctl
              : directory.isEmpty() && !qEnvironmentVariableIsEmpty("HYPRLAND_INSTANCE_SIGNATURE")
                  ? QStandardPaths::findExecutable("hyprctl") : QString();
    m_roundingTimeout.setSingleShot(true);
    m_roundingTimeout.setInterval(500);
    connect(&m_roundingTimeout, &QTimer::timeout, &m_roundingProcess, &QProcess::kill);
    connect(&m_roundingProcess, &QProcess::errorOccurred, this, [this] { m_roundingTimeout.stop(); });
    connect(&m_roundingProcess, &QProcess::finished, this, [this](int code, QProcess::ExitStatus status) {
        m_roundingTimeout.stop();
        const auto value = QJsonDocument::fromJson(m_roundingProcess.readAllStandardOutput()).object().value("int");
        if (code != 0 || status != QProcess::NormalExit || !value.isDouble() || value.toInt(-1) < 0)
            return;
        if (value.toInt() != m_radius) {
            m_radius = value.toInt();
            emit changed();
        }
    });
    m_roundingPoll.setInterval(1000);
    connect(&m_roundingPoll, &QTimer::timeout, this, &Theme::refreshRounding);
    if (!m_hyprctl.isEmpty())
        m_roundingPoll.start();
    reload();
}

Theme::~Theme() {
    if (m_roundingProcess.state() != QProcess::NotRunning) {
        m_roundingProcess.kill();
        m_roundingProcess.waitForFinished(1000);
    }
}

void Theme::refreshRounding() {
    if (m_hyprctl.isEmpty() || m_roundingProcess.state() != QProcess::NotRunning)
        return;
    m_roundingProcess.start(m_hyprctl, {"-j", "getoption", "decoration:rounding"});
    m_roundingTimeout.start();
}

QHash<QString, QString> Theme::readColors(const QString &path, bool *dark) {
    QHash<QString, QString> colors;
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly))
        return colors;
    const QString text = QString::fromUtf8(file.readAll());
    static const QRegularExpression entry(R"re(^\s*([a-z_]+)\s*=\s*["'](#[0-9a-fA-F]{6})["'])re",
                                          QRegularExpression::MultilineOption);
    for (auto it = entry.globalMatch(text); it.hasNext();) {
        const auto m = it.next();
        colors.insert(m.captured(1), m.captured(2));
    }
    static const QRegularExpression mode(R"re(^\s*mode\s*=\s*["'](\w+)["'])re", QRegularExpression::MultilineOption);
    if (dark) {
        const auto m = mode.match(text);
        *dark = m.hasMatch() ? m.captured(1) != "light"
                             : !colors.contains("background") || luminance(QColor(colors.value("background"))) < .3;
    }
    return colors;
}

QString Theme::readAccent(const QString &path) {
    return readColors(path).value("accent", "#FFD60A");
}

QString Theme::color(const QString &name) const {
    return m_colors.value(name, fallback().value(name));
}

QString Theme::border() const {
    // A hairline between surfaces: the selection color is designed to sit on
    // the background, which makes it a reliable divider in every theme.
    return mix(color("background"), color("muted"), 0.55);
}

QString Theme::textMuted() const {
    return ensureContrast(mix(color("dark_foreground"), color("foreground"), 0.25));
}

double Theme::contrast(const QString &a, const QString &b) {
    double x = luminance(QColor(a)), y = luminance(QColor(b));
    if (x < y)
        std::swap(x, y);
    return (x + 0.05) / (y + 0.05);
}

QString Theme::ensureContrast(const QString &fg, double minimum) const {
    if (!m_boost)
        return fg;
    const QString toward = color("bright_foreground");
    for (int step = 0; step <= 20; ++step) {
        const QString c = step ? mix(fg, toward, step / 20.0) : fg;
        if (contrast(c, background()) >= minimum && contrast(c, surface()) >= minimum)
            return c;
    }
    return toward;
}

QString Theme::readable(const QString &name) const { return ensureContrast(color(name)); }

void Theme::setContrastBoost(bool on) {
    if (on == m_boost)
        return;
    m_boost = on;
    emit changed();
}

// Black or white, whichever reads on the accent (WCAG relative luminance).
QString Theme::accentForeground() const {
    return luminance(QColor(accent())) > .179 ? "black" : "white";
}

void Theme::reload() {
    refreshRounding();
    const auto paths = m_watcher.files() + m_watcher.directories();
    if (!paths.isEmpty())
        m_watcher.removePaths(paths);

    // A theme switch replaces symlinks and files, so watch the parents too and
    // re-arm after every change. Watching the nearest existing ancestor means
    // installing Omarchy later works without restarting the app.
    QString ancestor = m_directory;
    while (!QFileInfo::exists(ancestor) && ancestor != "/")
        ancestor = QFileInfo(ancestor).absolutePath();
    QStringList candidates{ancestor, QFileInfo(ancestor).absolutePath(), m_directory,
                           m_directory + "/theme", m_directory + "/theme/colors.toml"};
    candidates.removeDuplicates();
    for (const auto &path : candidates)
        if (QFileInfo::exists(path))
            m_watcher.addPath(path);

    bool dark = true;
    const auto colors = readColors(m_directory + "/theme/colors.toml", &dark);
    if (colors != m_colors || dark != m_dark) {
        m_colors = colors;
        m_dark = dark;
        emit changed();
    }
}
