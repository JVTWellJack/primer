QT += core gui network qml quick quickcontrols2 sql

CONFIG += c++17 release
TARGET = primer
TEMPLATE = app

HEADERS += \
    src/ai.h \
    src/backend.h \
    src/fsrs.h \
    src/markdown.h \
    src/store.h \
    src/theme.h \
    src/translator.h

SOURCES += \
    src/main.cpp \
    src/ai.cpp \
    src/backend.cpp \
    src/fsrs.cpp \
    src/markdown.cpp \
    src/store.cpp \
    src/theme.cpp \
    src/translator.cpp

RESOURCES += src/resources.qrc
