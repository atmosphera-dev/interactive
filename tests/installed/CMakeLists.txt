# SPDX-License-Identifier: LGPL-3.0-or-later
# Standalone consumer of an installed InterActive package. The library build does
# not include this directory; see tests/README.md.
cmake_minimum_required(VERSION 3.21)
project(InterActiveInstalledConsumer LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
option(CONSUMER_ADD_IMPORT_PATH "Add the package's QML directory to the engine" ON)

set(CONSUMER_EXPECTED_QML_PATH "" CACHE PATH "QML directory the package must report, if set")

# InterActive comes first so its config has to find Qt itself.
find_package(InterActive CONFIG REQUIRED)
find_package(Qt6 6.12.0 REQUIRED COMPONENTS Core Gui Qml Quick Test)

# Qt's own QML directory also exists, so check for the package's modules.
foreach(module IN ITEMS InterActive InterActive/Foundation InterActive/Components)
    if(NOT EXISTS "${InterActive_QML_IMPORT_PATH}/${module}/qmldir")
        message(FATAL_ERROR "No ${module} module in \"${InterActive_QML_IMPORT_PATH}\"")
    endif()
endforeach()
if(CONSUMER_EXPECTED_QML_PATH)
    file(REAL_PATH "${InterActive_QML_IMPORT_PATH}" actual_qml_path)
    file(REAL_PATH "${CONSUMER_EXPECTED_QML_PATH}" expected_qml_path)
    if(NOT actual_qml_path STREQUAL expected_qml_path)
        message(FATAL_ERROR
            "The package reports \"${actual_qml_path}\", expected \"${expected_qml_path}\"")
    endif()
endif()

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
