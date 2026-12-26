# SPDX-License-Identifier: LGPL-3.0-or-later
# Standalone consumer of an installed InterActive package. The library build does
# not include this directory; see tests/README.md.
cmake_minimum_required(VERSION 3.21)
project(InterActiveInstalledConsumer LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
option(CONSUMER_ADD_IMPORT_PATH "Add the package's QML directory to the engine" ON)

find_package(Qt6 6.12.0 REQUIRED COMPONENTS Core Gui Qml Quick Test)
find_package(InterActive CONFIG REQUIRED)
qt_standard_project_setup(REQUIRES 6.12.0)

qt_add_executable(installed_consumer main.cpp)
qt_add_qml_module(installed_consumer
    URI InstalledConsumer
    QML_FILES Main.qml
    IMPORT_PATH "${InterActive_QML_IMPORT_PATH}"
)
target_link_libraries(installed_consumer PRIVATE
    Qt6::Core Qt6::Gui Qt6::Qml Qt6::Quick Qt6::Test
    InterActive::Foundation InterActive::Controls InterActive::Components)
if(CONSUMER_ADD_IMPORT_PATH)
    target_compile_definitions(installed_consumer PRIVATE
        "INTERACTIVE_QML_IMPORT_PATH=\"${InterActive_QML_IMPORT_PATH}\"")
endif()
