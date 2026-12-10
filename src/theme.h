#pragma once

#include <QFileSystemWatcher>
#include <QHash>
#include <QObject>
#include <QProcess>
#include <QTimer>

// Follows the current Omarchy theme live: the whole palette from
// colors.toml, not only the accent, so the app sits in the desktop rather
// than on top of it. Falls back to a neutral dark palette without Omarchy.
class Theme : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString accent READ accent NOTIFY changed)
    Q_PROPERTY(QString accentForeground READ accentForeground NOTIFY changed)
    Q_PROPERTY(int radius READ radius NOTIFY changed)
    Q_PROPERTY(bool dark READ dark NOTIFY changed)
    Q_PROPERTY(QString background READ background NOTIFY changed)
    Q_PROPERTY(QString surface READ surface NOTIFY changed)
    Q_PROPERTY(QString raised READ raised NOTIFY changed)
    Q_PROPERTY(QString sunken READ sunken NOTIFY changed)
    Q_PROPERTY(QString border READ border NOTIFY changed)
    Q_PROPERTY(QString selection READ selection NOTIFY changed)
    Q_PROPERTY(QString text READ text NOTIFY changed)
    Q_PROPERTY(QString textStrong READ textStrong NOTIFY changed)
    Q_PROPERTY(QString textMuted READ textMuted NOTIFY changed)
    Q_PROPERTY(QString red READ red NOTIFY changed)
    Q_PROPERTY(QString orange READ orange NOTIFY changed)
    Q_PROPERTY(QString yellow READ yellow NOTIFY changed)
    Q_PROPERTY(QString green READ green NOTIFY changed)
    Q_PROPERTY(QString cyan READ cyan NOTIFY changed)
    Q_PROPERTY(QString blue READ blue NOTIFY changed)
    Q_PROPERTY(QString magenta READ magenta NOTIFY changed)
    Q_PROPERTY(QString uiFont READ uiFont CONSTANT)
    Q_PROPERTY(QString monoFont READ monoFont CONSTANT)
    Q_PROPERTY(QString iconFont READ iconFont CONSTANT)

public:
    explicit Theme(const QString &currentDirectory = {}, QObject *parent = nullptr, const QString &hyprctl = {});
    ~Theme() override;

    QString accent() const { return readable("accent"); }
    QString accentForeground() const;
    int radius() const { return m_radius; }
    bool dark() const { return m_dark; }
    QString background() const { return color("background"); }
    QString surface() const { return color("dark_background"); }
    QString raised() const { return color("lighter_background"); }
    QString sunken() const { return color("darker_background"); }
    QString border() const;
    QString selection() const { return color("selection"); }
    QString text() const { return color("foreground"); }
    QString textStrong() const { return color("bright_foreground"); }
    QString textMuted() const;
    QString red() const { return readable("red"); }
    QString orange() const { return readable("orange"); }
    QString yellow() const { return readable("yellow"); }
    QString green() const { return readable("green"); }
    QString cyan() const { return readable("cyan"); }
    QString blue() const { return readable("blue"); }
    QString magenta() const { return readable("magenta"); }
    QString uiFont() const { return m_uiFont; }
    QString monoFont() const { return m_monoFont; }
    QString iconFont() const { return QStringLiteral("Font Awesome 7 Free"); }

    QString color(const QString &name) const;

    // With contrast boost on (the default), any colour used for text is moved
    // just far enough toward the theme's text colour to reach WCAG AA (4.5:1)
    // against both the background and the surface. Themes keep their look;
    // faint text becomes readable.
    void setContrastBoost(bool on);
    bool contrastBoost() const { return m_boost; }
    static double contrast(const QString &a, const QString &b);
    QString readable(const QString &name) const;
    QString ensureContrast(const QString &fg, double minimum = 4.5) const;
    static QHash<QString, QString> readColors(const QString &path, bool *dark = nullptr);
    static QString readAccent(const QString &path);

signals:
    void changed();

private:
    void reload();
    void refreshRounding();

    QString m_directory;
    QHash<QString, QString> m_colors;
    bool m_dark = true;
    QFileSystemWatcher m_watcher;
    QTimer m_debounce;
    QString m_hyprctl;
    int m_radius = 0;
    bool m_boost = true;
    QProcess m_roundingProcess;
    QTimer m_roundingPoll, m_roundingTimeout;
    QString m_uiFont, m_monoFont;
};
