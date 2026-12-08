# Project-level configuration.
cmake_minimum_required(VERSION 3.14)
project(CodeGrove LANGUAGES CXX)

# The name of the executable created for the application. Change this to change
# the on-disk name of your application.
set(BINARY_NAME "CodeGrove")

# Explicitly opt in to modern CMake behaviors to avoid warnings with recent
# versions of CMake.
cmake_policy(VERSION 3.14...3.25)

# Define build configuration option.
get_property(IS_MULTICONFIG GLOBAL PROPERTY GENERATOR_IS_MULTI_CONFIG)
if(IS_MULTICONFIG)
  set(CMAKE_CONFIGURATION_TYPES "Debug;Profile;Release"
    CACHE STRING "" FORCE)
else()
  if(NOT CMAKE_BUILD_TYPE AND NOT CMAKE_CONFIGURATION_TYPES)
    set(CMAKE_BUILD_TYPE "Debug" CACHE
      STRING "Flutter build mode" FORCE)
    set_property(CACHE CMAKE_BUILD_TYPE PROPERTY STRINGS
      "Debug" "Profile" "Release")
  endif()
endif()
# Define settings for the Profile build mode.
set(CMAKE_EXE_LINKER_FLAGS_PROFILE "${CMAKE_EXE_LINKER_FLAGS_RELEASE}")
set(CMAKE_SHARED_LINKER_FLAGS_PROFILE "${CMAKE_SHARED_LINKER_FLAGS_RELEASE}")
set(CMAKE_C_FLAGS_PROFILE "${CMAKE_C_FLAGS_RELEASE}")
set(CMAKE_CXX_FLAGS_PROFILE "${CMAKE_CXX_FLAGS_RELEASE}")

# Use Unicode for all projects.
add_definitions(-DUNICODE -D_UNICODE)

# Compilation settings that should be applied to most targets.
#
# Be cautious about adding new options here, as plugins use this function by
# default. In most cases, you should add new options to specific targets instead
# of modifying this function.
function(APPLY_STANDARD_SETTINGS TARGET)
  target_compile_features(${TARGET} PUBLIC cxx_std_17)
  target_compile_options(${TARGET} PRIVATE /W4 /WX /wd"4100")
  target_compile_options(${TARGET} PRIVATE /EHsc)
  target_compile_definitions(${TARGET} PRIVATE "_HAS_EXCEPTIONS=0")
  target_compile_definitions(${TARGET} PRIVATE "$<$<CONFIG:Debug>:_DEBUG>")
endfunction()

# Flutter library and tool build rules.
set(FLUTTER_MANAGED_DIR "${CMAKE_CURRENT_SOURCE_DIR}/flutter")
add_subdirectory(${FLUTTER_MANAGED_DIR})

# Application build; see runner/CMakeLists.txt.
add_subdirectory("runner")


# Generated plugin build rules, which manage building the plugins and adding
# them to the application.
#
# --- WebView2 SDK bootstrap (webview_win_floating) ---------------------------
# The plugin's own CMakeLists, at CONFIGURE time, unconditionally downloads
# nuget.exe from dist.nuget.org and checks its SHA256; at BUILD time it runs
# `nuget install` for the WebView2 SDK + WIL (guarded only by a stamp file).
# dist.nuget.org is unreachable from mainland China networks, so the download
# leaves a 0-byte nuget.exe behind and every `flutter run` dies at configure
# time with "Integrity check ... failed" and no window.
#
# Pre-stage everything the plugin expects from api.nuget.org (redirects to the
# Azure China CDN, reachable):
#   * nuget.exe  -- taken from the NuGet.CommandLine package, whose
#                   tools/NuGet.exe is byte-identical to dist.nuget.org's
#                   v5.10.0 build (same SHA256), so the plugin's integrity
#                   check passes without ever touching dist.nuget.org.
#   * packages/  -- the two NuGet packages, extracted into the -ExcludeVersion
#                   layout the plugin's `nuget install` would have produced.
#   * stamp      -- makes the plugin's build-time `nuget install` a no-op.
# Everything is skipped when all three are already in place, so this only
# costs time on a fresh build directory (e.g. after `flutter clean`).
set(_WEBVIEW2_VERSION "1.0.1418.22")
set(_WIL_VERSION "1.0.220914.1")
set(_NUGET_VERSION "5.10.0")
set(_NUGET_SHA256 "852b71cc8c8c2d40d09ea49d321ff56fd2397b9d6ea9f96e532530307bbbafd3")
set(_NUGET_EXE "${CMAKE_BINARY_DIR}/nuget.exe")
set(_WEBVIEW2_STAMP "${CMAKE_BINARY_DIR}/webview_win_floating_download.stamp")
set(_WEBVIEW2_TARGETS
  "${CMAKE_BINARY_DIR}/packages/Microsoft.Web.WebView2/build/native/Microsoft.Web.WebView2.targets")
set(_WIL_TARGETS
  "${CMAKE_BINARY_DIR}/packages/Microsoft.Windows.ImplementationLibrary/build/native/Microsoft.Windows.ImplementationLibrary.targets")

# A 0-byte (or otherwise corrupt) nuget.exe left by a failed download must be
# treated as missing, otherwise the plugin reuses it and fails the hash check.
if(EXISTS "${_NUGET_EXE}")
  file(SIZE "${_NUGET_EXE}" _nuget_size)
  if(_nuget_size EQUAL 0)
    file(REMOVE "${_NUGET_EXE}")
  endif()
endif()

set(_need_nuget TRUE)
if(EXISTS "${_NUGET_EXE}")
  file(SHA256 "${_NUGET_EXE}" _nuget_hash)
  if(_nuget_hash STREQUAL _NUGET_SHA256)
    set(_need_nuget FALSE)
  else()
    file(REMOVE "${_NUGET_EXE}")
  endif()
endif()

if(_need_nuget OR NOT EXISTS "${_WEBVIEW2_STAMP}" OR NOT EXISTS "${_WEBVIEW2_TARGETS}" OR NOT EXISTS "${_WIL_TARGETS}")
  message(STATUS "Bootstrapping nuget.exe ${_NUGET_VERSION} + WebView2 SDK ${_WEBVIEW2_VERSION} / WIL ${_WIL_VERSION} from api.nuget.org")
  set(_NUPKG_DIR "${CMAKE_BINARY_DIR}/_nupkg")
  file(MAKE_DIRECTORY "${_NUPKG_DIR}")

  # id:version:file-to-extract  (empty file = extract the whole package)
  foreach(_pkg
      "NuGet.CommandLine:${_NUGET_VERSION}:tools/NuGet.exe"
      "Microsoft.Web.WebView2:${_WEBVIEW2_VERSION}:none"
      "Microsoft.Windows.ImplementationLibrary:${_WIL_VERSION}:none")
    string(REPLACE ":" ";" _parts "${_pkg}")
    list(GET _parts 0 _id)
    list(GET _parts 1 _ver)
    list(GET _parts 2 _member)
    string(TOLOWER "${_id}" _id_lower)
    string(TOLOWER "${_ver}" _ver_lower)
    set(_nupkg "${_NUPKG_DIR}/${_id}.${_ver}.nupkg")
    set(_url "https://api.nuget.org/v3-flatcontainer/${_id_lower}/${_ver_lower}/${_id_lower}.${_ver_lower}.nupkg")
    if(NOT EXISTS "${_nupkg}")
      file(DOWNLOAD "${_url}" "${_nupkg}"
        TIMEOUT 300
        STATUS _dl_status
        TLS_VERIFY ON)
      list(GET _dl_status 0 _dl_code)
      if(NOT _dl_code EQUAL 0)
        list(GET _dl_status 1 _dl_msg)
        file(REMOVE "${_nupkg}")
        message(FATAL_ERROR
          "Failed to download ${_id} ${_ver} from ${_url}: ${_dl_msg}\n"
          "Check your network / proxy, or place the .nupkg manually at ${_nupkg}")
      endif()
    endif()
    set(_dest "${CMAKE_BINARY_DIR}/packages/${_id}")
    file(MAKE_DIRECTORY "${_dest}")
    if(_member STREQUAL "none")
      execute_process(
        COMMAND ${CMAKE_COMMAND} -E tar xf "${_nupkg}"
        WORKING_DIRECTORY "${_dest}"
        RESULT_VARIABLE _unzip_code)
    else()
      execute_process(
        COMMAND ${CMAKE_COMMAND} -E tar xf "${_nupkg}" "${_member}"
        WORKING_DIRECTORY "${_dest}"
        RESULT_VARIABLE _unzip_code)
    endif()
    if(NOT _unzip_code EQUAL 0)
      message(FATAL_ERROR "Failed to extract ${_nupkg}")
    endif()
  endforeach()
  file(REMOVE_RECURSE "${_NUPKG_DIR}")

  # Install nuget.exe from the NuGet.CommandLine package and verify it before
  # handing it to the plugin's CMake.
  if(_need_nuget)
    if(EXISTS "${CMAKE_BINARY_DIR}/packages/NuGet.CommandLine/tools/NuGet.exe")
      file(COPY_FILE
        "${CMAKE_BINARY_DIR}/packages/NuGet.CommandLine/tools/NuGet.exe"
        "${_NUGET_EXE}")
      file(SHA256 "${_NUGET_EXE}" _nuget_hash)
      if(NOT _nuget_hash STREQUAL _NUGET_SHA256)
        file(REMOVE "${_NUGET_EXE}")
        message(FATAL_ERROR "Downloaded nuget.exe failed its SHA256 check (${_nuget_hash})")
      endif()
    else()
      message(FATAL_ERROR "NuGet.CommandLine package did not contain tools/NuGet.exe")
    endif()
  endif()
  # NuGet.CommandLine is only a vehicle for nuget.exe; the plugin never looks
  # for it under packages/, so drop it to keep the build tree tidy.
  file(REMOVE_RECURSE "${CMAKE_BINARY_DIR}/packages/NuGet.CommandLine")

  file(TOUCH "${_WEBVIEW2_STAMP}")
endif()
# -----------------------------------------------------------------------------

include(flutter/generated_plugins.cmake)


# === Installation ===
# Support files are copied into place next to the executable, so that it can
# run in place. This is done instead of making a separate bundle (as on Linux)
# so that building and running from within Visual Studio will work.
set(BUILD_BUNDLE_DIR "$<TARGET_FILE_DIR:${BINARY_NAME}>")
# Make the "install" step default, as it's required to run.
set(CMAKE_VS_INCLUDE_INSTALL_TO_DEFAULT_BUILD 1)
if(CMAKE_INSTALL_PREFIX_INITIALIZED_TO_DEFAULT)
  set(CMAKE_INSTALL_PREFIX "${BUILD_BUNDLE_DIR}" CACHE PATH "..." FORCE)
endif()

set(INSTALL_BUNDLE_DATA_DIR "${CMAKE_INSTALL_PREFIX}/data")
set(INSTALL_BUNDLE_LIB_DIR "${CMAKE_INSTALL_PREFIX}")

install(TARGETS ${BINARY_NAME} RUNTIME DESTINATION "${CMAKE_INSTALL_PREFIX}"
  COMPONENT Runtime)

install(FILES "${FLUTTER_ICU_DATA_FILE}" DESTINATION "${INSTALL_BUNDLE_DATA_DIR}"
  COMPONENT Runtime)

install(FILES "${FLUTTER_LIBRARY}" DESTINATION "${INSTALL_BUNDLE_LIB_DIR}"
  COMPONENT Runtime)

if(PLUGIN_BUNDLED_LIBRARIES)
  install(FILES "${PLUGIN_BUNDLED_LIBRARIES}"
    DESTINATION "${INSTALL_BUNDLE_LIB_DIR}"
    COMPONENT Runtime)
endif()

# Copy the native assets provided by the build.dart from all packages.
set(NATIVE_ASSETS_DIR "${PROJECT_BUILD_DIR}native_assets/windows/")
install(DIRECTORY "${NATIVE_ASSETS_DIR}"
   DESTINATION "${INSTALL_BUNDLE_LIB_DIR}"
   COMPONENT Runtime)

# Fully re-copy the assets directory on each build to avoid having stale files
# from a previous install.
set(FLUTTER_ASSET_DIR_NAME "flutter_assets")
install(CODE "
  file(REMOVE_RECURSE \"${INSTALL_BUNDLE_DATA_DIR}/${FLUTTER_ASSET_DIR_NAME}\")
  " COMPONENT Runtime)
install(DIRECTORY "${PROJECT_BUILD_DIR}/${FLUTTER_ASSET_DIR_NAME}"
  DESTINATION "${INSTALL_BUNDLE_DATA_DIR}" COMPONENT Runtime)

# Install the AOT library on non-Debug builds only.
install(FILES "${AOT_LIBRARY}" DESTINATION "${INSTALL_BUNDLE_DATA_DIR}"
  CONFIGURATIONS Profile;Release
  COMPONENT Runtime)
