cmake_minimum_required(VERSION 3.16)
project(nt-seamless-ui VERSION 0.2.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)
set(CMAKE_AUTORCC ON)

find_package(Qt6 6.4 REQUIRED COMPONENTS Core Gui Qml Quick QuickControls2 Widgets)

add_executable(nt-seamless-ui
    src/main.cpp
    src/backend_bridge.h
    src/backend_bridge.cpp
    src/rail_embed.h
    src/rail_embed.cpp
    qml.qrc
)

target_compile_options(nt-seamless-ui PRIVATE -Wall -Wextra -Wpedantic)

target_link_libraries(nt-seamless-ui PRIVATE
    Qt6::Core
    Qt6::Gui
    Qt6::Qml
    Qt6::Quick
    Qt6::QuickControls2
    Qt6::Widgets
)

install(TARGETS nt-seamless-ui RUNTIME DESTINATION bin)
