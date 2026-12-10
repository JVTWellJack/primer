#pragma once

#include <QString>

// Shows a desktop notification: through the freedesktop notification service
// on Linux, and through the system tray (Windows, macOS) elsewhere.
void notify(const QString &title, const QString &body);
