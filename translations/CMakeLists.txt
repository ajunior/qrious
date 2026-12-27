# Translations: one Qt Linguist file per language (translations/qrious_<lang>.ts),
# compiled to .qm files that qrious loads at startup. Needs Qt LinguistTools
# (qt6-tools on FreeBSD); without it, QRious builds in English only.
#
# To refresh strings after editing sources:
#   cmake --build build --target qrious_update_translations

find_package(Qt6 6.7 QUIET COMPONENTS LinguistTools)
if(NOT Qt6LinguistTools_FOUND)
    message(STATUS "qrious: Qt LinguistTools (6.7+) NOT found, building without translations")
    return()
endif()

set(qrious_ts_files
    ${CMAKE_CURRENT_SOURCE_DIR}/qrious_pt_BR.ts
)

# The capture backends are built per platform: list them all, so refreshing
# on one platform keeps the others' strings.
qt_add_lupdate(
    SOURCE_TARGETS qrious
    SOURCES
        ${PROJECT_SOURCE_DIR}/src/capture/qt_capture.cpp
        ${PROJECT_SOURCE_DIR}/src/capture/wayland_capture.cpp
        ${PROJECT_SOURCE_DIR}/src/capture/macos_capture.h
        ${PROJECT_SOURCE_DIR}/src/capture/macos_capture.mm
    TS_FILES ${qrious_ts_files}
    NO_GLOBAL_TARGET
    LUPDATE_TARGET qrious_update_translations
    OPTIONS -no-obsolete -locations relative
)

qt_add_lrelease(
    TS_FILES ${qrious_ts_files}
    QM_FILES_OUTPUT_VARIABLE qrious_qm_files
    OPTIONS -silent
)

set_source_files_properties(${qrious_qm_files} PROPERTIES GENERATED TRUE)
add_custom_target(qrious_translations ALL DEPENDS ${qrious_qm_files})
foreach(qm IN LISTS qrious_qm_files)
    get_filename_component(name ${qm} NAME)
    add_custom_command(TARGET qrious_translations POST_BUILD
        COMMAND ${CMAKE_COMMAND} -E copy_if_different ${qm} ${CMAKE_BINARY_DIR}/translations/${name})
endforeach()

install(FILES ${qrious_qm_files}
    DESTINATION ${CMAKE_INSTALL_DATADIR}/qrious/translations)
