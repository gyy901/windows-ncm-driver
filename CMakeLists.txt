cmake_minimum_required(VERSION 3.20)

project(windows_ncm_driver LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

include(CTest)

if(WIN32)
    add_subdirectory(src/beeone-detector)
endif()

if(BUILD_TESTING)
    add_executable(beeone-text-match-tests
        tests/text_match_tests.cpp
    )
    target_include_directories(beeone-text-match-tests PRIVATE
        ${CMAKE_CURRENT_SOURCE_DIR}/src/beeone-detector
    )
    add_test(NAME beeone-text-match-tests COMMAND beeone-text-match-tests)
endif()

