cmake_minimum_required(VERSION 3.21)
# macOS 14 is the first with ScreenCaptureKit's screenshot API, which the
# capture backend needs (the older CGDisplayCreateImage is gone from the SDK).
set(CMAKE_OSX_DEPLOYMENT_TARGET "14.0" CACHE STRING "Oldest macOS QRious runs on")
project(qrious VERSION 0.45.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

include(CTest)

# Compiler warnings on QRious's own code (not on Freesbee, Mahina or ZXing).
function(qrious_warnings target)
    if(MSVC)
        target_compile_options(${target} PRIVATE /W4)
    else()
        target_compile_options(${target} PRIVATE -Wall -Wextra)
    endif()
endfunction()

# ---------------------------------------------------------------- Pure C++17 payload parser
# Kept free of Qt dependencies so it compiles and tests fast anywhere.
add_library(qrious_parser STATIC
    src/parser/payload.h
    src/parser/payload.cpp
)
target_include_directories(qrious_parser PUBLIC ${CMAKE_CURRENT_SOURCE_DIR}/src)
qrious_warnings(qrious_parser)

if(BUILD_TESTING)
    add_executable(test_payload tests/test_payload.cpp)
    target_link_libraries(test_payload PRIVATE qrious_parser)
    qrious_warnings(test_payload)
    add_test(NAME payload_parser COMMAND test_payload)
endif()

# A libFuzzer target for the parser (fuzz/), with AddressSanitizer and
# UndefinedBehaviorSanitizer. Needs Clang. CI fuzzes through ClusterFuzzLite,
# which builds with .clusterfuzzlite/build.sh instead.
option(QRIOUS_BUILD_FUZZERS "Build the parser fuzzer (Clang only)" OFF)
if(QRIOUS_BUILD_FUZZERS)
    if(NOT CMAKE_CXX_COMPILER_ID MATCHES "Clang")
        message(FATAL_ERROR "QRIOUS_BUILD_FUZZERS needs Clang (libFuzzer)")
    endif()
    # Its own copy of the parser, so the instrumentation stays out of
    # qrious_parser and test_payload.
    add_executable(fuzz_payload fuzz/fuzz_payload.cpp src/parser/payload.cpp)
    target_include_directories(fuzz_payload PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/src)
    target_compile_options(fuzz_payload PRIVATE -fsanitize=fuzzer,address,undefined -fno-sanitize-recover=all)
    target_link_options(fuzz_payload PRIVATE -fsanitize=fuzzer,address,undefined)
    qrious_warnings(fuzz_payload)
endif()

option(QRIOUS_BUILD_APP "Build the Qt 6 desktop application" ON)
if(NOT QRIOUS_BUILD_APP)
    return()
endif()

# ---------------------------------------------------------------- Qt 6
find_package(Qt6 6.5 REQUIRED COMPONENTS Core Gui Qml Quick)
if(UNIX AND NOT APPLE)
    find_package(Qt6 6.5 QUIET COMPONENTS DBus)
endif()
qt_standard_project_setup(REQUIRES 6.5)

if(QT_KNOWN_POLICY_QTP0004)
    qt_policy(SET QTP0004 NEW)
endif()
if(QT_KNOWN_POLICY_QTP0005)
    qt_policy(SET QTP0005 NEW)
endif()

# ---------------------------------------------------------------- FreesbeeUI
if(NOT TARGET FreesbeeUI::FreesbeeUI)
    set(FREESBEE_GIT_REPOSITORY "https://github.com/freesbee-desktop/freesbee.git"
        CACHE STRING "Freesbee git repository")
    set(FREESBEE_GIT_TAG "v0.45.0"
        CACHE STRING "Freesbee branch or tag")

    include(FetchContent)
    FetchContent_Declare(freesbee
        GIT_REPOSITORY ${FREESBEE_GIT_REPOSITORY}
        GIT_TAG        ${FREESBEE_GIT_TAG}
    )
    FetchContent_MakeAvailable(freesbee)
endif()

# ---------------------------------------------------------------- zxing-cpp
option(QRIOUS_USE_SYSTEM_ZXING "Prefer system-installed zxing-cpp" ON)
if(QRIOUS_USE_SYSTEM_ZXING)
    find_package(ZXing QUIET)
endif()

if(NOT TARGET ZXing::ZXing)
    include(FetchContent)
    set(ZXING_EXAMPLES OFF CACHE BOOL "" FORCE)
    set(ZXING_BLACKBOX_TESTS OFF CACHE BOOL "" FORCE)
    set(ZXING_UNIT_TESTS OFF CACHE BOOL "" FORCE)
    set(ZXING_WRITERS OFF CACHE BOOL "" FORCE)
    set(ZXING_READERS ON CACHE BOOL "" FORCE)
    FetchContent_Declare(zxing-cpp
        GIT_REPOSITORY https://github.com/zxing-cpp/zxing-cpp.git
        GIT_TAG        v2.3.0
    )
    FetchContent_MakeAvailable(zxing-cpp)
endif()

# ---------------------------------------------------------------- Sources
set(QRIOUS_SOURCES
    src/main.cpp
    src/controller.h
    src/controller.cpp
    src/image_provider.h
    src/image_provider.cpp
    src/decoder/qr_decoder.h
    src/decoder/qr_decoder.cpp
    src/capture/screen_capture.h
    src/capture/screen_capture.cpp
    src/capture/qt_capture.h
    src/capture/qt_capture.cpp
)

if(APPLE)
    enable_language(OBJCXX)
    list(APPEND QRIOUS_SOURCES
        src/capture/macos_capture.h
        src/capture/macos_capture.mm
    )
    set_source_files_properties(src/capture/macos_capture.mm PROPERTIES COMPILE_OPTIONS "-fobjc-arc")
elseif(UNIX)
    list(APPEND QRIOUS_SOURCES
        src/capture/wayland_capture.h
        src/capture/wayland_capture.cpp
    )
endif()

if(WIN32)
    # The icon Explorer and the taskbar show for qrious.exe.
    list(APPEND QRIOUS_SOURCES packaging/windows/qrious.rc)
endif()

qt_add_executable(qrious ${QRIOUS_SOURCES})

if(WIN32)
    set_target_properties(qrious PROPERTIES WIN32_EXECUTABLE TRUE)
elseif(APPLE)
    # packaging/macos/Info.plist.in holds the bundle's keys (identifier,
    # icon, minimum macOS); package.sh adds the icon and the signature.
    set_target_properties(qrious PROPERTIES
        MACOSX_BUNDLE TRUE
        MACOSX_BUNDLE_INFO_PLIST ${CMAKE_CURRENT_SOURCE_DIR}/packaging/macos/Info.plist.in
        MACOSX_BUNDLE_BUNDLE_VERSION "${PROJECT_VERSION}"
        MACOSX_BUNDLE_SHORT_VERSION_STRING "${PROJECT_VERSION}"
    )
endif()

set(QRIOUS_QML_FILES
    qml/Main.qml
    qml/QriousView.qml
    qml/EmptyState.qml
    qml/ResultCard.qml
    qml/MultiResultView.qml
    qml/RegionOverlay.qml
    qml/AboutDialog.qml
)
foreach(_qml IN LISTS QRIOUS_QML_FILES)
    get_filename_component(_qml_name "${_qml}" NAME)
    set_source_files_properties("${_qml}" PROPERTIES QT_RESOURCE_ALIAS "${_qml_name}")
endforeach()

qt_add_qml_module(qrious
    URI Qrious
    VERSION 1.0
    DEPENDENCIES TARGET FreesbeeUI TARGET Mahina
    QML_FILES ${QRIOUS_QML_FILES}
    RESOURCES
        assets/icons/qrious.svg
        assets/icons/qrious-symbolic.svg
)

target_include_directories(qrious PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/src)
qrious_warnings(qrious)
include(GNUInstallDirs)
target_compile_definitions(qrious PRIVATE
    QRIOUS_VERSION="${PROJECT_VERSION}"
    QRIOUS_BUILD_TRANSLATIONS="${CMAKE_BINARY_DIR}/translations"
    QRIOUS_INSTALL_TRANSLATIONS="${CMAKE_INSTALL_FULL_DATADIR}/qrious/translations"
)
target_link_libraries(qrious PRIVATE
    Qt6::Core
    Qt6::Gui
    Qt6::Qml
    Qt6::Quick
    FreesbeeUI::FreesbeeUI
    ZXing::ZXing
    qrious_parser
)

if(UNIX AND NOT APPLE AND TARGET Qt6::DBus)
    target_link_libraries(qrious PRIVATE Qt6::DBus)
    target_compile_definitions(qrious PRIVATE QRIOUS_HAVE_DBUS)
endif()

if(APPLE)
    target_link_libraries(qrious PRIVATE
        "-framework CoreGraphics"
        "-framework CoreFoundation"
        "-framework Foundation"
        "-framework ScreenCaptureKit"
    )
endif()

add_subdirectory(translations)

# ---------------------------------------------------------------- Install
install(TARGETS qrious
    RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR}
    BUNDLE  DESTINATION .
)

if(UNIX AND NOT APPLE)
    install(FILES qrious.desktop
        DESTINATION ${CMAKE_INSTALL_DATADIR}/applications)
    install(FILES assets/icons/qrious.svg
        DESTINATION ${CMAKE_INSTALL_DATADIR}/icons/hicolor/scalable/apps)
    install(FILES assets/icons/qrious-symbolic.svg
        DESTINATION ${CMAKE_INSTALL_DATADIR}/icons/hicolor/symbolic/apps)
    # Offline help for F1, read by Freesbee's Help app (freesbee-help).
    install(DIRECTORY docs/help/
        DESTINATION ${CMAKE_INSTALL_DATADIR}/freesbee/help)
endif()
