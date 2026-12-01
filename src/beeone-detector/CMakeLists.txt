add_executable(beeone-detector
    main.cpp
)

target_compile_definitions(beeone-detector PRIVATE
    UNICODE
    _UNICODE
    WIN32_LEAN_AND_MEAN
    NOMINMAX
)

target_link_libraries(beeone-detector PRIVATE
    cfgmgr32
    setupapi
)

if(MSVC)
    target_compile_options(beeone-detector PRIVATE /W4 /permissive-)
else()
    target_compile_options(beeone-detector PRIVATE -Wall -Wextra -Wpedantic)
endif()

