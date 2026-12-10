#include "notifier.h"

#include <QtGlobal>

#ifdef Q_OS_LINUX
#include <QDBusConnection>
#include <QDBusMessage>
#include <QVariantMap>
#else
#include <QApplication>
#include <QIcon>
#include <QSystemTrayIcon>
#endif

void notify(const QString &title, const QString &body) {
#ifdef Q_OS_LINUX
    // org.freedesktop.Notifications is what notify-send uses, without needing it installed.
    QDBusMessage call = QDBusMessage::createMethodCall("org.freedesktop.Notifications", "/org/freedesktop/Notifications",
                                                       "org.freedesktop.Notifications", "Notify");
    call << QStringLiteral("Primer") << uint(0) << QStringLiteral("primer") << title << body << QStringList()
         << QVariantMap{{"desktop-entry", QStringLiteral("primer")}} << int(-1);
    QDBusConnection::sessionBus().call(call, QDBus::Block, 5000);
#else
    static QSystemTrayIcon *tray = nullptr;   // lives as long as the app, so the message stays up
    if (!tray) {
        tray = new QSystemTrayIcon(QApplication::windowIcon(), qApp);
        tray->setToolTip(QStringLiteral("Primer"));
    }
    tray->show();
    tray->showMessage(title, body, QSystemTrayIcon::Information);
#endif
}
