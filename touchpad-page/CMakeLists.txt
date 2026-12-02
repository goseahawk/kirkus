# kirkus's build of KDE's Touchpad settings page (kcm_touchpad, from plasma-desktop), with
# "Physical clicks: Ignore" added. Only the page and the small library it needs are built, from a
# plasma-desktop source tree that build.sh has already patched. See DEVELOPMENT.md, "Touchpad page".
cmake_minimum_required(VERSION 3.22)
project(kirkus-touchpad-page CXX)

set(PLASMA_DESKTOP_SOURCE "" CACHE PATH "plasma-desktop source tree, patched")
if(NOT EXISTS "${PLASMA_DESKTOP_SOURCE}/kcms/touchpad/CMakeLists.txt")
    message(FATAL_ERROR "Set PLASMA_DESKTOP_SOURCE to a patched plasma-desktop source tree")
endif()

# the same settings plasma-desktop builds its pages with (its own CMakeLists.txt and kcms/CMakeLists.txt)
set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

find_package(ECM 6.0 REQUIRED NO_MODULE)
set(CMAKE_MODULE_PATH ${ECM_MODULE_PATH})

include(KDEInstallDirs)
include(KDECMakeSettings)
include(KDECompilerSettings NO_POLICY_SCOPE)
include(ECMQtDeclareLoggingCategory)
include(ECMInstallIcons)

add_definitions(-DQT_NO_CONTEXTLESS_CONNECT)
remove_definitions(-DQT_NO_CAST_FROM_ASCII -DQT_STRICT_ITERATORS -DQT_NO_CAST_FROM_BYTEARRAY -DQT_NO_KEYWORDS)

find_package(Qt6 6.6 REQUIRED COMPONENTS Core DBus Gui Qml Quick Widgets)
find_package(KF6 6.0 REQUIRED COMPONENTS CoreAddons I18n KCMUtils WindowSystem)
find_package(KWinDBusInterface CONFIG REQUIRED)

add_subdirectory(${PLASMA_DESKTOP_SOURCE}/kcms/libkwindevices libkwindevices)
add_subdirectory(${PLASMA_DESKTOP_SOURCE}/kcms/touchpad touchpad)
