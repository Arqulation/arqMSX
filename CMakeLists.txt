cmake_minimum_required(VERSION 3.13)
project(arqMSX C)

set(CMAKE_C_STANDARD 11)
set(CMAKE_C_EXTENSIONS ON)
if(NOT CMAKE_BUILD_TYPE)
	set(CMAKE_BUILD_TYPE Release)
endif()
set(CMAKE_POSITION_INDEPENDENT_CODE ON)
add_compile_options(-Wall -Wextra -Wno-unused-parameter)

if(CMAKE_SYSTEM_PROCESSOR MATCHES "^arm" AND NOT CMAKE_SYSTEM_PROCESSOR MATCHES "aarch64|arm64")
	include(CheckCSourceCompiles)
	check_c_source_compiles("#if !defined(__ARM_ARCH) || __ARM_ARCH < 7 || __ARM_ARCH_PROFILE == 'M'
#error not ARMv7-A or later
#endif
int main(void) { return 0; }" ARQ_MSX_THUMB2)
	# Thumb-2's smaller machine code improves i-cache locality and cuts the binary's size
	if(ARQ_MSX_THUMB2)
		add_compile_options(-mthumb)
		add_link_options(-mthumb)
	endif()
endif()

# Arqulators, from the arqulators submodule (git submodule update --init): the Z80, TMS9918, AY-3-8910,
# SCC and floppy disks, libretro.h and the libretro core's options, RetroArch's archive reading, and the app.
if(NOT EXISTS ${CMAKE_CURRENT_SOURCE_DIR}/arqulators/CMakeLists.txt)
	message(FATAL_ERROR "arqMSX builds with the arqulators submodule: git submodule update --init")
endif()
add_subdirectory(arqulators)

set(ARQ_MSX_SOURCES src/msx/msx.c src/msx/turbo.c src/msx/audio.c src/msx/moon.c src/msx/unit.c src/msx/serial.c src/msx/gfx.c src/msx/port.c src/msx/tape.c src/msx/cart.c src/msx/flash.c src/msx/ide.c)
set(ARQ_MSX_PARTS arqulators-z80 arqulators-tms9918 arqulators-v9938 arqulators-v9990 arqulators-ay8910 arqulators-opl arqulators-opl4 arqulators-opll arqulators-opm arqulators-scc arqulators-floppy arqulators-tape arqulators-common m)
add_library(arq_msx STATIC ${ARQ_MSX_SOURCES})
target_include_directories(arq_msx PUBLIC src)
target_link_libraries(arq_msx PUBLIC ${ARQ_MSX_PARTS})
target_compile_options(arq_msx PRIVATE -O3 -falign-functions=64)
include(CheckIPOSupported)
check_ipo_supported(RESULT ipo)
if(ipo)
	set_property(TARGET arq_msx PROPERTY INTERPROCEDURAL_OPTIMIZATION TRUE)
endif()

# The headless runner, and how well unknown cartridges are guessed
add_executable(msxrun tests/msxrun.c)
target_link_libraries(msxrun arq_msx ZLIB::ZLIB)
add_executable(cartguess tests/cartguess.c)
target_link_libraries(cartguess arq_msx)

# The machine's own parts on programs made in the test
enable_testing()
add_executable(msxtest tests/msxtest.c src/msx/turbo.c src/msx/audio.c src/msx/moon.c src/msx/unit.c src/msx/serial.c src/msx/gfx.c src/msx/port.c src/msx/tape.c src/msx/cart.c src/msx/flash.c src/msx/ide.c)
target_include_directories(msxtest PRIVATE src)
target_link_libraries(msxtest arqulators-z80 arqulators-tms9918 arqulators-v9938 arqulators-v9990 arqulators-ay8910 arqulators-opl arqulators-opl4 arqulators-opll arqulators-opm arqulators-scc arqulators-floppy arqulators-tape arqulators-common m)
add_test(NAME msx COMMAND msxtest)

# The libretro core, with Arqulators' libretro pieces (core options, files) and RetroArch's archive reading
# for games in a .zip or .7z
add_library(arq_msx_libretro SHARED libretro/libretro.c libretro/tapes.c libretro/modem.c)
if(ANDROID)
	set_target_properties(arq_msx_libretro PROPERTIES OUTPUT_NAME arq_msx_libretro_android)
endif()
set(THREADS_PREFER_PTHREAD_FLAG ON)
find_package(Threads REQUIRED)
target_link_libraries(arq_msx_libretro arq_msx Threads::Threads ${CMAKE_DL_LIBS} arqulators-disks arqulators-libretro arqulators-archive ZLIB::ZLIB m)
set_target_properties(arq_msx_libretro PROPERTIES PREFIX "")
if(APPLE)
	# Apple's linker has no version script; it exports by name and refuses undefined names by itself
	target_link_options(arq_msx_libretro PRIVATE -Wl,-exported_symbol,_retro_*)
else()
	target_link_options(arq_msx_libretro PRIVATE -Wl,--version-script=${ARQULATORS_LINK_SCRIPT} -Wl,--no-undefined)
endif()

# The debugger: the core again, with its processors telling of what they do
if(NOT ANDROID)
	add_executable(msxdebug debug/msxdebug.c libretro/libretro.c libretro/tapes.c libretro/modem.c ${ARQ_MSX_SOURCES})
	target_compile_definitions(msxdebug PRIVATE MSX_DEBUG)
	target_include_directories(msxdebug PRIVATE src libretro)
	target_link_libraries(msxdebug ${ARQ_MSX_PARTS} arqulators-disks arqulators-libretro arqulators-archive ZLIB::ZLIB Threads::Threads ${CMAKE_DL_LIBS})
	add_test(NAME debugger COMMAND msxdebug -x ${CMAKE_CURRENT_SOURCE_DIR}/tests/debugger.txt)
	add_test(NAME openbios COMMAND msxdebug -o arq_msx_bios=open -o arq_msx_model=msx -x ${CMAKE_CURRENT_SOURCE_DIR}/tests/openbios.txt)
	add_test(NAME openarabic COMMAND msxdebug -o arq_msx_bios=arabic -o arq_msx_model=msx -x ${CMAKE_CURRENT_SOURCE_DIR}/tests/openarabic.txt)
	add_test(NAME openbios2 COMMAND msxdebug -o arq_msx_bios=open -o arq_msx_model=msx2 -x ${CMAKE_CURRENT_SOURCE_DIR}/tests/openbios2.txt)
	add_test(NAME openplus COMMAND msxdebug -o arq_msx_bios=open -o arq_msx_model=msx2plus -x ${CMAKE_CURRENT_SOURCE_DIR}/tests/openplus.txt ${CMAKE_CURRENT_SOURCE_DIR}/tests/openplus.m3u)
	add_test(NAME openmusic COMMAND msxdebug -o arq_msx_bios=open -o arq_msx_model=msx2 -x ${CMAKE_CURRENT_SOURCE_DIR}/tests/openmusic.txt)
	add_test(NAME openfm COMMAND msxdebug -o arq_msx_bios=open -o arq_msx_model=msx2 -x ${CMAKE_CURRENT_SOURCE_DIR}/tests/openfm.txt ${CMAKE_CURRENT_SOURCE_DIR}/tests/openfm.m3u)
	add_test(NAME openpic COMMAND msxdebug -o arq_msx_bios=open -o arq_msx_model=msx2 -x ${CMAKE_CURRENT_SOURCE_DIR}/tests/openpic.txt ${CMAKE_CURRENT_SOURCE_DIR}/tests/openpic.m3u)
	add_test(NAME opendos2 COMMAND msxdebug -o arq_msx_bios=open -o arq_msx_model=turbor -x ${CMAKE_CURRENT_SOURCE_DIR}/tests/opendos2.txt ${CMAKE_CURRENT_SOURCE_DIR}/tests/opendos2.m3u)
	foreach(model msx2plus turbor)
		add_test(NAME openkanji-${model} COMMAND msxdebug -o arq_msx_bios=open -o arq_msx_model=${model} -x ${CMAKE_CURRENT_SOURCE_DIR}/tests/openkanji.txt ${CMAKE_CURRENT_SOURCE_DIR}/tests/openkanji.m3u)
	endforeach()
	foreach(model msx msx2)
		add_test(NAME opendisk-${model} COMMAND msxdebug -o arq_msx_bios=open -o arq_msx_model=${model} -x ${CMAKE_CURRENT_SOURCE_DIR}/tests/opendisk.txt ${CMAKE_CURRENT_SOURCE_DIR}/tests/opendisk.m3u)
		add_test(NAME openbasic-${model} COMMAND msxdebug -o arq_msx_bios=open -o arq_msx_model=${model} -x ${CMAKE_CURRENT_SOURCE_DIR}/tests/openbasic.txt ${CMAKE_CURRENT_SOURCE_DIR}/tests/openbasic.m3u)
	endforeach()
endif()

# The modem, with a server of the test's own at the other end
add_executable(modemtest tests/modemtest.c libretro/modem.c)
target_link_libraries(modemtest Threads::Threads ${CMAKE_DL_LIBS})
add_test(NAME modem COMMAND modemtest)

# arq_msx, the standalone app: Arqulators' (arqulators/app) with the core linked in, named by app.cmake
option(ARQ_MSX_APP "Build arq_msx, the standalone SDL2 app" OFF)
if(ARQ_MSX_APP)
	arqulators_app(arq_msx-app DESCRIPTOR ${CMAKE_CURRENT_SOURCE_DIR}/app.cmake
		SOURCES libretro/libretro.c libretro/tapes.c libretro/modem.c app/hooks.c INCLUDES ${CMAKE_CURRENT_SOURCE_DIR}/libretro
		LIBS arq_msx Threads::Threads ${CMAKE_DL_LIBS} arqulators-disks arqulators-libretro)
endif()

# What 1.0 kept of its blank disk, in save states and files
add_executable(olddisk tests/olddisk.c)
target_include_directories(olddisk PRIVATE arqulators/libretro)
target_link_libraries(olddisk ${CMAKE_DL_LIBS})
add_dependencies(olddisk arq_msx_libretro)
add_test(NAME olddisk COMMAND olddisk $<TARGET_FILE:arq_msx_libretro> ${CMAKE_CURRENT_SOURCE_DIR}/tests/openfm.m3u)

# Drives the libretro core like a frontend and checks save states replay exactly
add_executable(coretest tests/coretest.c)
target_include_directories(coretest PRIVATE arqulators/libretro)
target_link_libraries(coretest ZLIB::ZLIB dl)
