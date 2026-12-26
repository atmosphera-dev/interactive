# SPDX-License-Identifier: LGPL-3.0-or-later

# Normalize a QML directory given relative to the install prefix. error_var is empty
# when the directory is usable, otherwise it says why it is not. install() treats
# backslashes as separators on every platform, so convert them before checking.
function(interactive_normalize_install_qmldir path result_var error_var)
    set(error "")
    string(REPLACE "\\" "/" normalized "${path}")
    cmake_path(NORMAL_PATH normalized)
    if(path STREQUAL "")
        set(error "must not be empty")
    elseif(IS_ABSOLUTE "${normalized}")
        set(error "must be relative to the install prefix")
    elseif(normalized MATCHES "^\\.\\.(/|$)")
        set(error "must stay inside the install prefix")
    endif()
    set(${result_var} "${normalized}" PARENT_SCOPE)
    set(${error_var} "${error}" PARENT_SCOPE)
endfunction()

# Install a QML module's backing library, plugin, metadata and source files, and
# add the library and plugin to the InterActive export sets. Install directories come
# from GNUInstallDirs and INTERACTIVE_INSTALL_QMLDIR.
function(interactive_install_qml_module target)
    qt_query_qml_module(${target}
        PLUGIN_TARGET plugin
        TARGET_PATH target_path
        QMLDIR qmldir
        TYPEINFO typeinfo
        QML_FILES qml_files
        QML_FILES_DEPLOY_PATHS qml_deploy_paths
        RESOURCES resources
        RESOURCES_DEPLOY_PATHS resource_deploy_paths
    )
    set(module_dir "${INTERACTIVE_INSTALL_QMLDIR}/${target_path}")

    # Relative run paths keep the libraries and plugins together after the
    # prefix moves.
    if(APPLE)
        set(origin "@loader_path")
    else()
        set(origin "$ORIGIN")
    endif()
    file(RELATIVE_PATH plugin_to_libdir
        "${CMAKE_INSTALL_PREFIX}/${module_dir}" "${CMAKE_INSTALL_FULL_LIBDIR}")
    set_target_properties(${target} PROPERTIES INSTALL_RPATH "${origin}")
    set_target_properties(${plugin} PROPERTIES INSTALL_RPATH "${origin}/${plugin_to_libdir}")

    install(TARGETS ${target} EXPORT InterActiveTargets
        RUNTIME DESTINATION "${CMAKE_INSTALL_BINDIR}"
        LIBRARY DESTINATION "${CMAKE_INSTALL_LIBDIR}"
        ARCHIVE DESTINATION "${CMAKE_INSTALL_LIBDIR}"
    )
    # The installed qmldir names the plugin target. Qt looks that name up when an
    # application is configured, so plugins are exported without a namespace.
    install(TARGETS ${plugin} EXPORT InterActivePluginTargets
        RUNTIME DESTINATION "${module_dir}"
        LIBRARY DESTINATION "${module_dir}"
    )
    install(FILES "${qmldir}" "${typeinfo}" DESTINATION "${module_dir}")

    foreach(source deploy_path IN ZIP_LISTS qml_files qml_deploy_paths)
        get_filename_component(directory "${deploy_path}" DIRECTORY)
        get_filename_component(name "${deploy_path}" NAME)
        install(FILES "${source}" DESTINATION "${module_dir}/${directory}" RENAME "${name}")
    endforeach()
    foreach(source deploy_path IN ZIP_LISTS resources resource_deploy_paths)
        get_filename_component(directory "${deploy_path}" DIRECTORY)
        get_filename_component(name "${deploy_path}" NAME)
        install(FILES "${source}" DESTINATION "${module_dir}/${directory}" RENAME "${name}")
    endforeach()
endfunction()
