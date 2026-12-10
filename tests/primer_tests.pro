QT += core gui network qml quick testlib sql
CONFIG += c++17 testcase
TARGET = primer_tests
TEMPLATE = app

INCLUDEPATH += ../src

HEADERS += ../src/ai.h ../src/backend.h ../src/fsrs.h ../src/markdown.h ../src/store.h
SOURCES += primer_tests.cpp ../src/ai.cpp ../src/backend.cpp ../src/fsrs.cpp ../src/markdown.cpp ../src/store.cpp
DEFINES += PRIMER_FIXTURES=\\\"$$PWD/fixtures\\\"
