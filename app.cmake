# What the standalone app (Arqulators' app/) is for this core: its names, Android package, look and the
# games it opens. CMake writes them into app-info.h for the C code.
set(APP_ID arq_msx)
set(APP_NAME arqMSX)
set(APP_WORDMARK ARQMSX)
set(APP_ACCENT Pink)
set(APP_JAVA_PACKAGE org.arq_msx.app)
set(APP_JAVA_CLASS Arq_msx)
# Its version, and how it's built: the CMake option that turns it on, and its target.
set(APP_VERSION 1.0)
set(APP_BUILD_OPTION ARQ_MSX_APP)
set(APP_BUILD_TARGET arq_msx-app)
# For the desktop: what it is, and the files it opens.
set(APP_COMMENT "MSX emulator")
set(APP_MIME application/zip)
# The console's screen: the window is a multiple of it before a game says its own.
set(APP_WINDOW 284 240)
# The game list's files (archives too), and what's looked for inside an archive.
set(APP_EXTENSIONS rom mx1 mx2 dsk di1 di2 dmk cas tsx m3u hdd zip 7z)
set(APP_ARCHIVED rom mx1 mx2 dsk di1 di2 dmk cas tsx)
# The systems: each one's key (its folder setting is <key>_folder), name, and the folder names it's
# found by in the Games folder (its key and these, any case).
set(APP_SYSTEMS msx msx2 msxturbor)
set(APP_SYSTEM_msx "MSX" msx1 "microsoft msx" "microsoft - msx")
set(APP_SYSTEM_msx2 "MSX2" msx2+ msx2plus "microsoft msx2" "microsoft - msx2" "microsoft msx2+" "microsoft - msx2+")
set(APP_SYSTEM_msxturbor "MSX turbo R" "msx turbo r" msxtr turbor "microsoft msx turbo r" "microsoft - msx turbo r")
# The keyboard's default keys, as SDL names them (NONE for none), in libretro's order: B, Y, Select,
# Start, Up, Down, Left, Right, A, X, L, R, L2, R2, L3, R3. The rest of the keyboard is the MSX's own.
# APP_BUTTON_NAMES names them in the menus, and APP_BUTTON_ORDER lists them by libretro's numbers.
set(APP_KEYS NONE NONE NONE NONE NONE NONE NONE NONE NONE NONE NONE NONE NONE NONE NONE NONE)
set(APP_BUTTON_NAMES "Trigger B" "Key Y" "Keyboard" "Key Start" Up Down Left Right "Trigger A" "Key X" "Key L" "Key R"
	"Key L2" "Key R2" "Key L3" "Key R3")
set(APP_BUTTON_ORDER 8 0 4 5 6 7 3 2 9 1 10 11 12 13 14 15)
# Help texts that name the console's buttons and what the app draws over its picture.
set(APP_HELP_SWAP "Off: A is trigger A and B trigger B. On: A and B swap, and X and Y.")
