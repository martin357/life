include(cmake/LibFuzzer.cmake)
include(CMakeDependentOption)
include(CheckCXXCompilerFlag)


include(CheckCXXSourceCompiles)


macro(life_supports_sanitizers)
  # Emscripten doesn't support sanitizers
  if(EMSCRIPTEN)
    set(SUPPORTS_UBSAN OFF)
    set(SUPPORTS_ASAN OFF)
  elseif((CMAKE_CXX_COMPILER_ID MATCHES ".*Clang.*" OR CMAKE_CXX_COMPILER_ID MATCHES ".*GNU.*") AND NOT WIN32)

    message(STATUS "Sanity checking UndefinedBehaviorSanitizer, it should be supported on this platform")
    set(TEST_PROGRAM "int main() { return 0; }")

    # Check if UndefinedBehaviorSanitizer works at link time
    set(CMAKE_REQUIRED_FLAGS "-fsanitize=undefined")
    set(CMAKE_REQUIRED_LINK_OPTIONS "-fsanitize=undefined")
    check_cxx_source_compiles("${TEST_PROGRAM}" HAS_UBSAN_LINK_SUPPORT)

    if(HAS_UBSAN_LINK_SUPPORT)
      message(STATUS "UndefinedBehaviorSanitizer is supported at both compile and link time.")
      set(SUPPORTS_UBSAN ON)
    else()
      message(WARNING "UndefinedBehaviorSanitizer is NOT supported at link time.")
      set(SUPPORTS_UBSAN OFF)
    endif()
  else()
    set(SUPPORTS_UBSAN OFF)
  endif()

  if((CMAKE_CXX_COMPILER_ID MATCHES ".*Clang.*" OR CMAKE_CXX_COMPILER_ID MATCHES ".*GNU.*") AND WIN32)
    set(SUPPORTS_ASAN OFF)
  else()
    if (NOT WIN32)
      message(STATUS "Sanity checking AddressSanitizer, it should be supported on this platform")
      set(TEST_PROGRAM "int main() { return 0; }")

      # Check if AddressSanitizer works at link time
      set(CMAKE_REQUIRED_FLAGS "-fsanitize=address")
      set(CMAKE_REQUIRED_LINK_OPTIONS "-fsanitize=address")
      check_cxx_source_compiles("${TEST_PROGRAM}" HAS_ASAN_LINK_SUPPORT)

      if(HAS_ASAN_LINK_SUPPORT)
        message(STATUS "AddressSanitizer is supported at both compile and link time.")
        set(SUPPORTS_ASAN ON)
      else()
        message(WARNING "AddressSanitizer is NOT supported at link time.")
        set(SUPPORTS_ASAN OFF)
      endif()
    else()
      set(SUPPORTS_ASAN ON)
    endif()
  endif()
endmacro()

macro(life_setup_options)
  option(life_ENABLE_HARDENING "Enable hardening" ON)
  option(life_ENABLE_COVERAGE "Enable coverage reporting" OFF)
  cmake_dependent_option(
    life_ENABLE_GLOBAL_HARDENING
    "Attempt to push hardening options to built dependencies"
    ON
    life_ENABLE_HARDENING
    OFF)

  life_supports_sanitizers()

  if(NOT PROJECT_IS_TOP_LEVEL OR life_PACKAGING_MAINTAINER_MODE)
    option(life_ENABLE_IPO "Enable IPO/LTO" OFF)
    option(life_WARNINGS_AS_ERRORS "Treat Warnings As Errors" OFF)
    option(life_ENABLE_SANITIZER_ADDRESS "Enable address sanitizer" OFF)
    option(life_ENABLE_SANITIZER_LEAK "Enable leak sanitizer" OFF)
    option(life_ENABLE_SANITIZER_UNDEFINED "Enable undefined sanitizer" OFF)
    option(life_ENABLE_SANITIZER_THREAD "Enable thread sanitizer" OFF)
    option(life_ENABLE_SANITIZER_MEMORY "Enable memory sanitizer" OFF)
    option(life_ENABLE_UNITY_BUILD "Enable unity builds" OFF)
    option(life_ENABLE_CLANG_TIDY "Enable clang-tidy" OFF)
    option(life_ENABLE_CPPCHECK "Enable cpp-check analysis" OFF)
    option(life_ENABLE_PCH "Enable precompiled headers" OFF)
    option(life_ENABLE_CACHE "Enable ccache" OFF)
  else()
    option(life_ENABLE_IPO "Enable IPO/LTO" ON)
    option(life_WARNINGS_AS_ERRORS "Treat Warnings As Errors" ON)
    option(life_ENABLE_SANITIZER_ADDRESS "Enable address sanitizer" ${SUPPORTS_ASAN})
    option(life_ENABLE_SANITIZER_LEAK "Enable leak sanitizer" OFF)
    option(life_ENABLE_SANITIZER_UNDEFINED "Enable undefined sanitizer" ${SUPPORTS_UBSAN})
    option(life_ENABLE_SANITIZER_THREAD "Enable thread sanitizer" OFF)
    option(life_ENABLE_SANITIZER_MEMORY "Enable memory sanitizer" OFF)
    option(life_ENABLE_UNITY_BUILD "Enable unity builds" OFF)
    option(life_ENABLE_CLANG_TIDY "Enable clang-tidy" ON)
    option(life_ENABLE_CPPCHECK "Enable cpp-check analysis" ON)
    option(life_ENABLE_PCH "Enable precompiled headers" OFF)
    option(life_ENABLE_CACHE "Enable ccache" ON)
  endif()

  if(NOT PROJECT_IS_TOP_LEVEL)
    mark_as_advanced(
      life_ENABLE_IPO
      life_WARNINGS_AS_ERRORS
      life_ENABLE_SANITIZER_ADDRESS
      life_ENABLE_SANITIZER_LEAK
      life_ENABLE_SANITIZER_UNDEFINED
      life_ENABLE_SANITIZER_THREAD
      life_ENABLE_SANITIZER_MEMORY
      life_ENABLE_UNITY_BUILD
      life_ENABLE_CLANG_TIDY
      life_ENABLE_CPPCHECK
      life_ENABLE_COVERAGE
      life_ENABLE_PCH
      life_ENABLE_CACHE)
  endif()

  life_check_libfuzzer_support(LIBFUZZER_SUPPORTED)
  if(LIBFUZZER_SUPPORTED AND (life_ENABLE_SANITIZER_ADDRESS OR life_ENABLE_SANITIZER_THREAD OR life_ENABLE_SANITIZER_UNDEFINED))
    set(DEFAULT_FUZZER ON)
  else()
    set(DEFAULT_FUZZER OFF)
  endif()

  option(life_BUILD_FUZZ_TESTS "Enable fuzz testing executable" ${DEFAULT_FUZZER})

endmacro()

macro(life_global_options)
  if(life_ENABLE_IPO)
    include(cmake/InterproceduralOptimization.cmake)
    life_enable_ipo()
  endif()

  life_supports_sanitizers()

  if(life_ENABLE_HARDENING AND life_ENABLE_GLOBAL_HARDENING)
    include(cmake/Hardening.cmake)
    if(NOT SUPPORTS_UBSAN 
       OR life_ENABLE_SANITIZER_UNDEFINED
       OR life_ENABLE_SANITIZER_ADDRESS
       OR life_ENABLE_SANITIZER_THREAD
       OR life_ENABLE_SANITIZER_LEAK)
      set(ENABLE_UBSAN_MINIMAL_RUNTIME FALSE)
    else()
      set(ENABLE_UBSAN_MINIMAL_RUNTIME TRUE)
    endif()
    message("${life_ENABLE_HARDENING} ${ENABLE_UBSAN_MINIMAL_RUNTIME} ${life_ENABLE_SANITIZER_UNDEFINED}")
    life_enable_hardening(life_options ON ${ENABLE_UBSAN_MINIMAL_RUNTIME})
  endif()
endmacro()

macro(life_local_options)
  if(PROJECT_IS_TOP_LEVEL)
    include(cmake/StandardProjectSettings.cmake)
  endif()

  add_library(life_warnings INTERFACE)
  add_library(life_options INTERFACE)

  include(cmake/CompilerWarnings.cmake)
  life_set_project_warnings(
    life_warnings
    ${life_WARNINGS_AS_ERRORS}
    ""
    ""
    ""
    "")

  include(cmake/Linker.cmake)
  # Must configure each target with linker options, we're avoiding setting it globally for now

  if(NOT EMSCRIPTEN)
    include(cmake/Sanitizers.cmake)
    life_enable_sanitizers(
      life_options
      ${life_ENABLE_SANITIZER_ADDRESS}
      ${life_ENABLE_SANITIZER_LEAK}
      ${life_ENABLE_SANITIZER_UNDEFINED}
      ${life_ENABLE_SANITIZER_THREAD}
      ${life_ENABLE_SANITIZER_MEMORY})
  endif()

  set_target_properties(life_options PROPERTIES UNITY_BUILD ${life_ENABLE_UNITY_BUILD})

  if(life_ENABLE_PCH)
    target_precompile_headers(
      life_options
      INTERFACE
      <vector>
      <string>
      <utility>)
  endif()

  if(life_ENABLE_CACHE)
    include(cmake/Cache.cmake)
    life_enable_cache()
  endif()

  include(cmake/StaticAnalyzers.cmake)
  if(life_ENABLE_CLANG_TIDY)
    life_enable_clang_tidy(life_options ${life_WARNINGS_AS_ERRORS})
  endif()

  if(life_ENABLE_CPPCHECK)
    life_enable_cppcheck(${life_WARNINGS_AS_ERRORS} "" # override cppcheck options
    )
  endif()

  if(life_ENABLE_COVERAGE)
    include(cmake/Tests.cmake)
    life_enable_coverage(life_options)
  endif()

  if(life_WARNINGS_AS_ERRORS)
    check_cxx_compiler_flag("-Wl,--fatal-warnings" LINKER_FATAL_WARNINGS)
    if(LINKER_FATAL_WARNINGS)
      # This is not working consistently, so disabling for now
      # target_link_options(life_options INTERFACE -Wl,--fatal-warnings)
    endif()
  endif()

  if(life_ENABLE_HARDENING AND NOT life_ENABLE_GLOBAL_HARDENING)
    include(cmake/Hardening.cmake)
    if(NOT SUPPORTS_UBSAN 
       OR life_ENABLE_SANITIZER_UNDEFINED
       OR life_ENABLE_SANITIZER_ADDRESS
       OR life_ENABLE_SANITIZER_THREAD
       OR life_ENABLE_SANITIZER_LEAK)
      set(ENABLE_UBSAN_MINIMAL_RUNTIME FALSE)
    else()
      set(ENABLE_UBSAN_MINIMAL_RUNTIME TRUE)
    endif()
    life_enable_hardening(life_options OFF ${ENABLE_UBSAN_MINIMAL_RUNTIME})
  endif()

endmacro()
