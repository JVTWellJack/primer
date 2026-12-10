cmake_minimum_required(VERSION 3.28)
project(primer VERSION 0.1.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)
set(CMAKE_AUTORCC ON)
if(NOT CMAKE_BUILD_TYPE AND NOT CMAKE_CONFIGURATION_TYPES)
    set(CMAKE_BUILD_TYPE Release)
endif()

find_package(Qt6 6.4 REQUIRED COMPONENTS Core Gui Network Qml Quick QuickControls2 Sql Widgets Test)
if(LINUX)
    find_package(Qt6 REQUIRED COMPONENTS DBus)
endif()

# QtKeychain keeps the API key in the platform's own store: Windows Credential
# Manager, the macOS Keychain, or the Secret Service (libsecret) on Linux.
# Use the system copy when there is one, otherwise build a pinned release.
find_package(Qt6Keychain QUIET)
if(NOT Qt6Keychain_FOUND)
    include(FetchContent)
    set(BUILD_WITH_QT6 ON CACHE BOOL "" FORCE)
    set(BUILD_TRANSLATIONS OFF CACHE BOOL "" FORCE)
    set(BUILD_TEST_APPLICATION OFF CACHE BOOL "" FORCE)
    set(BUILD_SHARED_LIBS OFF)
    set(BUILD_TESTING OFF)
    FetchContent_Declare(qtkeychain
        GIT_REPOSITORY https://github.com/frankosterfeld/qtkeychain.git
        GIT_TAG 0.15.0
        GIT_SHALLOW ON
        EXCLUDE_FROM_ALL)
    FetchContent_MakeAvailable(qtkeychain)
    unset(BUILD_SHARED_LIBS)
    unset(BUILD_TESTING)
endif()

# Everything but the UI shell, shared by the app and the tests.
add_library(primer_core STATIC
    src/ai.cpp src/ai.h
    src/backend.cpp src/backend.h
    src/fsrs.cpp src/fsrs.h
    src/markdown.cpp src/markdown.h
    src/providers.cpp src/providers.h
    src/store.cpp src/store.h)
target_include_directories(primer_core PUBLIC src)
target_link_libraries(primer_core PUBLIC Qt6::Core Qt6::Gui Qt6::Network Qt6::Sql qt6keychain)

add_executable(primer WIN32 MACOSX_BUNDLE
    src/main.cpp
    src/notifier.cpp src/notifier.h
    src/theme.cpp src/theme.h
    src/translator.cpp src/translator.h
    src/resources.qrc)
target_link_libraries(primer PRIVATE primer_core Qt6::Qml Qt6::Quick Qt6::QuickControls2 Qt6::Widgets)
if(LINUX)
    target_link_libraries(primer PRIVATE Qt6::DBus)
endif()

install(TARGETS primer BUNDLE DESTINATION . RUNTIME DESTINATION bin)

enable_testing()
add_executable(primer_tests tests/primer_tests.cpp)
target_link_libraries(primer_tests PRIVATE primer_core Qt6::Test)
target_compile_definitions(primer_tests PRIVATE PRIMER_FIXTURES="${CMAKE_CURRENT_SOURCE_DIR}/tests/fixtures")
add_test(NAME primer_tests COMMAND primer_tests)
set_tests_properties(primer_tests PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen")
