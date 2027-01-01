/* Copyright (c) 2026 Magnominus
 *
 * SPDX-License-Identifier: GPL-2.0-or-later */
#include "disks.h"
#include "libretro.h"
#include "files.h"
#include "keys.h"
#include "modem.h"
#include "options.h"
#include "osk.h"
#include "patch.h"
#include "stickdpad.h"
#include "tapes.h"
#include "crc32.h"
#include "msx/msx.h"

#include <file/archive_file.h>
#include <file/file_path.h>
#include <lists/string_list.h>

#include <ctype.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <time.h>

static retro_environment_t environ_cb;
static retro_video_refresh_t video_cb;
static retro_audio_sample_batch_t audio_batch_cb;
static retro_input_poll_t input_poll_cb;
static retro_input_state_t input_state_cb;
static retro_log_printf_t logger;

static struct Msx msx;
#ifdef MSX_DEBUG
time_t debugTime(void);
#endif
static bool loaded;
static bool gameOnDisk, gameOnTape;
static uint32_t firstDisk;  // the CRC-32 of the disk the game started with
static uint16_t colors[16];
static uint16_t video[V9990_WIDTH * V9990_HEIGHT];
// The border's lines and dots left out at each edge
static int cropX, cropY;

// --- The options

// The machine's keys as the options name them
enum { KEY_PAUSE = MSX_KEYS };

static const struct KeysName keyNames[] = {
	{ "Space", MSX_KEY_SPACE }, { "Return", MSX_KEY_RETURN }, { "Esc", MSX_KEY_ESC }, { "F1", MSX_KEY_F1 },
	{ "F2", MSX_KEY_F2 }, { "F3", MSX_KEY_F3 }, { "F4", MSX_KEY_F4 }, { "F5", MSX_KEY_F5 }, { "Stop", MSX_KEY_STOP },
	{ "Select", MSX_KEY_SELECT }, { "Shift", MSX_KEY_SHIFT }, { "Ctrl", MSX_KEY_CTRL }, { "Graph", MSX_KEY_GRAPH },
	{ "Code / Kana", MSX_KEY_CODE }, { "Caps", MSX_KEY_CAPS }, { "Tab", MSX_KEY_TAB }, { "Backspace", MSX_KEY_BACKSPACE },
	{ "Home", MSX_KEY_HOME }, { "Insert", MSX_KEY_INSERT }, { "Delete", MSX_KEY_DELETE }, { "0", MSX_KEY_0 },
	{ "1", MSX_KEY_1 }, { "2", MSX_KEY_2 }, { "3", MSX_KEY_3 }, { "4", MSX_KEY_4 }, { "5", MSX_KEY_5 }, { "6", MSX_KEY_6 },
	{ "7", MSX_KEY_7 }, { "8", MSX_KEY_8 }, { "9", MSX_KEY_9 }, { "A", MSX_KEY_A }, { "B", MSX_KEY_B }, { "C", MSX_KEY_C },
	{ "D", MSX_KEY_D }, { "E", MSX_KEY_E }, { "F", MSX_KEY_F }, { "G", MSX_KEY_G }, { "H", MSX_KEY_H }, { "I", MSX_KEY_I },
	{ "J", MSX_KEY_J }, { "K", MSX_KEY_K }, { "L", MSX_KEY_L }, { "M", MSX_KEY_M }, { "N", MSX_KEY_N }, { "O", MSX_KEY_O },
	{ "P", MSX_KEY_P }, { "Q", MSX_KEY_Q }, { "R", MSX_KEY_R }, { "S", MSX_KEY_S }, { "T", MSX_KEY_T }, { "U", MSX_KEY_U },
	{ "V", MSX_KEY_V }, { "W", MSX_KEY_W }, { "X", MSX_KEY_X }, { "Y", MSX_KEY_Y }, { "Z", MSX_KEY_Z },
	{ "Pause (turbo R)", KEY_PAUSE }, { NULL, -1 },
};
#define KEY_OPTION(key, button, first) { "arq_msx_key_" key, button " Button's Key", button " Button", \
	"The key this button of controller 1 presses.", NULL, "input_keys", { { NULL, NULL } }, first }
#define SWITCH_VALUES { { "enabled", "On" }, { "disabled", "Off" }, { NULL, NULL } }

#define VOLUME_VALUES { { "0", "0%" }, { "25", "25%" }, { "50", "50%" }, { "75", "75%" }, { "100", "100%" }, { "125", "125%" }, { "150", "150%" }, { "200", "200%" }, { NULL, NULL } }, "100"
#define POSITION_VALUES { { "-100", "Left" }, { "-50", "Half Left" }, { "0", "Middle" }, { "50", "Half Right" }, { "100", "Right" }, { NULL, NULL } }, "0"

static struct retro_core_option_v2_definition optionDefinitions[] = {
	{ "arq_msx_model", "Computer", NULL,
		"Auto: an MSX2 for the games made for one, an MSX2+ or a turbo R for those known to need it, else an MSX. MSX2 runs nearly every "
		"MSX game too. A turbo R runs most of its games only with its own ROMs in the system folder. Applies on Restart.",
		NULL, "system", { { "auto", "Auto" }, { "msx", "MSX" }, { "msx2", "MSX2" }, { "msx2plus", "MSX2+" }, { "turbor", "MSX turbo R" }, { NULL, NULL } }, "auto" },
	{ "arq_msx_bios", "BIOS", NULL,
		"Auto: a Japanese or international MSX BIOS from the system folder, to match the game's name, or an Arabic MSX's "
		"for the cartridges that need it. Without one, arqMSX's own, which is built in. arqMSX: always that one. It has BASIC, and "
		"runs the cartridges, disks and tapes of an MSX, an MSX2 and an MSX2+. Applies on Restart.",
		NULL, "system", { { "auto", "Auto" }, { "international", "International" }, { "japanese", "Japanese" }, { "arabic", "Arabic" }, { "open", "arqMSX" }, { NULL, NULL } }, "auto" },
	{ "arq_msx_cpu_speed", "CPU Speed", NULL,
		"How fast the Z80 runs. Faster, games that slow down when much is going on don't. Those that keep time by their "
		"own loops run fast, and some go wrong. A turbo R's R800 and a turning tape keep their speed.",
		NULL, "system", { { "normal", "3.58 MHz (Normal)" }, { "5", "5.37 MHz" }, { "10", "10.74 MHz" }, { NULL, NULL } }, "normal" },
	{ "arq_msx_ram_slot", "MSX Memory Slot", NULL,
		"Where an MSX has its memory, which differed by maker. Auto: slot 3, or slot 2 for the games on tape known to need "
		"it there. Slot 2: for another tape that stops as it starts. Applies on Restart.",
		NULL, "system", { { "auto", "Auto" }, { "slot2", "Slot 2" }, { "slot3", "Slot 3" }, { NULL, NULL } }, "auto" },
	{ "arq_msx_ram_part", "MSX2 Memory Slot", NULL,
		"Where an MSX2 has its memory. Auto: slot 3-2, as Philips's have it, or where the game is known to "
		"need it. Slot 3-0 or 3-3: for another game on disk that restarts or stops as it loads. Applies on Restart.",
		NULL, "system", { { "auto", "Auto" }, { "0", "Slot 3-0" }, { "2", "Slot 3-2" }, { "3", "Slot 3-3" }, { NULL, NULL } }, "auto" },
	{ "arq_msx_region", "Region", NULL,
		"Auto: 50 Hz for a game whose name has a European country or Europe and not Japan, else 60 Hz. NTSC: 60 "
		"frames a second. PAL: 50 a second. Applies on Restart.",
		NULL, "system", { { "auto", "Auto" }, { "ntsc", "NTSC (60 Hz)" }, { "pal", "PAL (50 Hz)" }, { NULL, NULL } }, "auto" },
	{ "arq_msx_borders", "Borders", NULL,
		"How much of the border round the picture shows. It changes colour in some games.",
		NULL, "video", { { "full", "Full" }, { "small", "Small" }, { "none", "None" }, { NULL, NULL } }, "small" },
	{ "arq_msx_palette", "MSX Colors", NULL,
		"The fixed colors of the first MSXs. Original: as Texas Instruments gives them for its video chip. MSX2: those an "
		"MSX2 shows the same games in. MSX2 games choose their own.",
		NULL, "video", { { "original", "Original" }, { "msx2", "MSX2" }, { NULL, NULL } }, "original" },
	{ "arq_msx_screen", "Screen", NULL,
		"The screen the computer is plugged into: a color one, or a monitor with one color.",
		NULL, "video", { { "color", "Color" }, { "white", "Black and White" }, { "green", "Green" }, { "amber", "Amber" }, { NULL, NULL } }, "color" },
	{ "arq_msx_graphics9000", "Graphics9000", NULL,
		"The cartridge with Yamaha's V9990, a video chip with a picture of its own. Auto: for the programs known to use it. "
		"On: for others that can. Applies on Restart.",
		NULL, "video", { { "auto", "Auto" }, { "enabled", "On" }, { "disabled", "Off" }, { NULL, NULL } }, "auto" },
	{ "arq_msx_graphics9000_picture", "Graphics9000 Picture", NULL,
		"Which picture to show with the Graphics9000 in. Auto: its own while a program has it on, and otherwise the computer's.",
		NULL, "video", { { "auto", "Auto" }, { "computer", "Computer" }, { "graphics9000", "Graphics9000" }, { NULL, NULL } }, "auto" },
	{ "arq_msx_music", "MSX-MUSIC", NULL,
		"The FM sound chip many MSX2 games play their music on. A few need its ROM (MSX2PMUS.ROM) in the system "
		"folder. FM-PAC: on Panasonic's cartridge in slot 2, which some games also save in, kept with this game. It "
		"needs FMPAC.ROM. Off: the computer's own sound chip only. FM-PAC applies when the game is next loaded, the rest on Restart.",
		NULL, "audio", { { "enabled", "On" }, { "fmpac", "FM-PAC" }, { "disabled", "Off" }, { NULL, NULL } }, "enabled" },
	{ "arq_msx_audio", "MSX-AUDIO", NULL,
		"Yamaha's other FM sound chip, on a cartridge few had, which plays recorded sound too. Auto: for the games known to "
		"need it. On: for others that can use it, which may then play on it in place of MSX-MUSIC. Applies on Restart.",
		NULL, "audio", { { "auto", "Auto" }, { "enabled", "On" }, { "disabled", "Off" }, { NULL, NULL } }, "auto" },
	{ "arq_msx_moonsound", "Moonsound", NULL,
		"The cartridge with Yamaha's OPL4: more FM voices, and 24 that play recorded instruments, which it needs MOONSOUND.rom "
		"in the system folder for. Auto: for the games known to use it. On: for others, and music players. Applies on Restart.",
		NULL, "audio", { { "auto", "Auto" }, { "enabled", "On" }, { "disabled", "Off" }, { NULL, NULL } }, "auto" },
	{ "arq_msx_fm_unit", "Yamaha FM Unit", NULL,
		"Yamaha's FM Sound Synthesizer Unit (SFG-01 or SFG-05) in a free slot: eight FM voices and MIDI, for its music "
		"programs. It needs its ROM, SFG05.ROM or SFG01.ROM, in the system folder. Auto: for the programs known to need it. "
		"On: for others, and BASIC. Applies on Restart.",
		NULL, "audio", { { "auto", "Auto" }, { "enabled", "On" }, { "disabled", "Off" }, { NULL, NULL } }, "auto" },
	{ "arq_msx_sound_cartridge", "Sound Cartridge", NULL,
		"Konami's sound cartridge in a free slot: 128 KB of memory and the SCC-I, for a few of their games on disk. "
		"Auto: for the disks known to use it. On: for others that can, though some games stop with it in. "
		"An FM-PAC with a cartridge game leaves no slot for it. Applies on Restart.",
		NULL, "audio", { { "auto", "Auto" }, { "enabled", "On" }, { "disabled", "Off" }, { NULL, NULL } }, "auto" },
	{ "arq_msx_stereo", "PSG Stereo", NULL,
		"The computer gives one sound for both sides. Narrow and Wide move its own sound chip's first channel to the left "
		"and its third to the right.",
		NULL, "audio_channels", { { "disabled", "Off" }, { "narrow", "Narrow" }, { "wide", "Wide" }, { NULL, NULL } }, "disabled" },
	{ "arq_msx_volume_psg", "PSG Volume", NULL, "How loud the computer's own sound chip is.", NULL, "audio_channels", VOLUME_VALUES },
	{ "arq_msx_volume_music", "MSX-MUSIC Volume", NULL, "How loud MSX-MUSIC and the FM-PAC are.", NULL, "audio_channels", VOLUME_VALUES },
	{ "arq_msx_volume_audio", "MSX-AUDIO Volume", NULL, "How loud MSX-AUDIO is.", NULL, "audio_channels", VOLUME_VALUES },
	{ "arq_msx_volume_moonsound", "Moonsound Volume", NULL, "How loud Moonsound is. It has two sides of its own.", NULL, "audio_channels", VOLUME_VALUES },
	{ "arq_msx_volume_cart", "Cartridge Volume", NULL, "How loud a cartridge's sound chip is.", NULL, "audio_channels", VOLUME_VALUES },
	{ "arq_msx_position_music", "MSX-MUSIC Position", NULL, "Which side MSX-MUSIC and the FM-PAC are heard from.", NULL, "audio_channels", POSITION_VALUES },
	{ "arq_msx_position_audio", "MSX-AUDIO Position", NULL, "Which side MSX-AUDIO is heard from.", NULL, "audio_channels", POSITION_VALUES },
	{ "arq_msx_position_cart", "Cartridge Position", NULL, "Which side a cartridge's sound chip is heard from.", NULL, "audio_channels", POSITION_VALUES },
	{ "arq_msx_controller", "Controller 1", NULL,
		"Joystick and Keys: the pad is joystick 1, and presses the cursor keys, Space (A) and the keys below "
		"too, for games that read only the keyboard. Joystick: joystick 1 and the keys below. Keys: the "
		"keyboard only, with joystick 1 unplugged.",
		NULL, "input", { { "both", "Joystick and Keys" }, { "joystick", "Joystick" }, { "keys", "Keys" }, { NULL, NULL } }, "both" },
	{ "arq_msx_left_stick_dpad", "Left Stick as D-Pad", NULL,
		"The left stick presses the D-pad too. Off: the game ignores the left stick. A mouse, the dial and the light guns are "
		"always moved with it.",
		NULL, "input", SWITCH_VALUES, "enabled" },
	{ "arq_msx_port1", "Joystick Port 1", NULL,
		"Auto: the mouse or the dial for games known to need it, else the joystick. Mouse: for others that can use one. "
		"Dial: the controller sold with a few games that knock bricks out. Either is moved with a mouse, the sticks or the "
		"D-pad; A and B are its buttons. Gunstick and Terminator Laser: the light guns, for Spanish games and one Japanese.",
		NULL, "input", { { "auto", "Auto" }, { "joystick", "Joystick" }, { "mouse", "Mouse" }, { "dial", "Dial" },
			{ "gunstick", "Gunstick" }, { "laser", "Terminator Laser" }, { NULL, NULL } }, "auto" },
	{ "arq_msx_printer", "Printer Port", NULL,
		"Printer: what a program prints goes on the end of a .prn file with the game's name, in the save folder. Text is text; "
		"pictures are the printer's own codes. Simpl: a sound converter that a few programs play recorded sound on.",
		NULL, "input", { { "nothing", "Nothing" }, { "file", "Printer" }, { "simpl", "Simpl" }, { NULL, NULL } }, "nothing" },
	{ "arq_msx_mouse_speed", "Mouse Speed", NULL,
		"How far the mouse or the dial goes for a move of yours, of a stick or of the D-pad.",
		NULL, "input", { { "50", "50%" }, { "75", "75%" }, { "100", "100%" }, { "150", "150%" }, { "200", "200%" }, { NULL, NULL } }, "100" },
	{ "arq_msx_osk", "On-Screen Keyboard", NULL,
		"Select opens a keyboard over the picture. Each stick moves over half of it and L2 and R2 type, or the D-pad and A. "
		"Y holds a key down, X deletes, Start enters, and L and R change pages. On a touch screen, touch the keys.",
		NULL, "input", SWITCH_VALUES, "enabled" },
	{ "arq_msx_osk_thumbs", "Two-Thumb Typing", NULL,
		"How two thumbs type on the on-screen keyboard. Buttons, for a controller without sticks: the D-pad moves over the "
		"left half and A, B, X and Y over the right, and L and R type.",
		NULL, "input", { { "sticks", "Sticks" }, { "buttons", "Buttons" }, { NULL, NULL } }, "sticks" },
	{ "arq_msx_osk_opacity", "Keyboard Opacity", NULL,
		"How much of the picture the on-screen keyboard's keys hide.",
		NULL, "input", { OSK_OPACITY_VALUES, { NULL, NULL } }, "50" },
	{ "arq_msx_osk_place", "Keyboard Position", NULL,
		"Where the on-screen keyboard opens. Top: for what a game shows at the bottom. R3, or a touch on the arrow in its "
		"title, moves it to the other end.",
		NULL, "input", { { "bottom", "Bottom" }, { "top", "Top" }, { NULL, NULL } }, "bottom" },
	{ "arq_msx_osk_type", "Keyboard Typing Buttons", NULL,
		"Which buttons press the highlighted keys. The other two then do what these did. Auto: L2 and R2 with sticks, L and R "
		"with Two-Thumb Typing on Buttons.",
		NULL, "input", { { "auto", "Auto" }, { "l_r", "L and R" }, { "l2_r2", "L2 and R2" }, { NULL, NULL } }, "auto" },
	{ "arq_msx_letters", "D-Pad Letters", NULL,
		"The D-pad presses Q, A, O and P too, which many games on tape move up, down, left and right with. Auto: for the "
		"games known to need it. On: for another that does, though they are typed where a game asks for a name.",
		NULL, "input", { { "auto", "Auto" }, { "enabled", "On" }, { "disabled", "Off" }, { NULL, NULL } }, "auto" },
	{ "arq_msx_key_start", "Start Button's Key", "Start Button",
		"The key this button of controller 1 presses. Auto: the one that starts the game or picks the joystick in it, "
		"for games known to need another, else F1.", NULL, "input_keys", { { NULL, NULL } }, "Auto" },
	KEY_OPTION("x", "X", "Return"),
	KEY_OPTION("y", "Y", "M"),
	KEY_OPTION("l", "L", "1"),
	KEY_OPTION("r", "R", "2"),
	KEY_OPTION("l2", "L2", "3"),
	KEY_OPTION("r2", "R2", "N"),
	KEY_OPTION("l3", "L3", "Esc"),
	KEY_OPTION("r3", "R3", "F5"),
	{ "arq_msx_gun_aim", "Light Gun Aim", NULL,
		"Pointer: a mouse, a touch, the sticks or the D-pad move the aim, and a touch, the mouse's button or A shoots. Light Gun: a "
		"real one.",
		NULL, "input_guns", { { "pointer", "Pointer" }, { "lightgun", "Light Gun" }, { NULL, NULL } }, "pointer" },
	{ "arq_msx_crosshair", "Light Gun Crosshair", NULL,
		"Shows a cross where the light gun points.",
		NULL, "input_guns", SWITCH_VALUES, "enabled" },
	{ "arq_msx_modem", "RS-232C Modem", NULL,
		"An RS-232C interface in a free slot with a modem on it, to call bulletin boards over the network from a terminal "
		"program: ATDT and the board's address, with :port if it has one. The interface needs its ROM, RS232.ROM, in the "
		"system folder. While this is on, a program on the MSX can connect to any address. Applies on Restart.",
		NULL, "link", SWITCH_VALUES, "disabled" },
	{ "arq_msx_mapper", "Cartridge Type", NULL,
		"Auto: known cartridges by their contents, others by what their program does. The rest are for a "
		"cartridge that Auto gets wrong. Applies when the game is next loaded.",
		NULL, "media", { { "auto", "Auto" }, { "plain", "Plain ROM" }, { "ascii8", "ASCII 8K" }, { "ascii16", "ASCII 16K" },
			{ "ascii8_sram", "ASCII 8K with SRAM" }, { "ascii16_sram", "ASCII 16K with SRAM" }, { "ascii16x", "ASCII16-X" }, { "flash_scc", "Konami SCC with Flash" }, { "konami", "Konami" },
			{ "konami_scc", "Konami SCC" }, { NULL, NULL } }, "auto" },
	{ "arq_msx_autostart", "Start Tapes", NULL,
		"Types the command that loads a tape once BASIC is ready. Off: type it yourself. Applies on Restart.",
		NULL, "media", SWITCH_VALUES, "enabled" },
	{ "arq_msx_tape_loading", "Tape Loading", NULL,
		"Fast: the computer's own loader has the tape's bytes at once, and a game's own plays the tape several times "
		"faster. Real Time: as long as the tape took.",
		NULL, "media", { { "fast", "Fast" }, { "real", "Real Time" }, { NULL, NULL } }, "fast" },
	{ "arq_msx_disk_loading", "Disk Loading", NULL,
		"Fast: the drive's motor, its head and the wait for each sector take a sixteenth of their time, and the sectors "
		"come as they always did. Real Time: as long as on the computer.",
		NULL, "media", { { "fast", "Fast" }, { "real", "Real Time" }, { NULL, NULL } }, "fast" },
	{ "arq_msx_drive", "Floppy Drive", NULL,
		"Auto: for a game on disk, and for a cartridge that uses one (often to save on), which starts with a "
		"blank disk in. On: always. Off: only for a game on disk. It needs a disk ROM in the system folder. "
		"Applies when the game is next loaded.",
		NULL, "media", { { "auto", "Auto" }, { "enabled", "On" }, { "disabled", "Off" }, { NULL, NULL } }, "auto" },
	{ "arq_msx_ctrl", "Ctrl at Start", NULL,
		"Holds Ctrl as a game on disk starts, which frees the memory kept for a second drive. Auto: for games known "
		"to need it. On: for another that asks for Ctrl at power on or reset, or runs out of memory. Applies on Restart.",
		NULL, "media", { { "auto", "Auto" }, { "enabled", "On" }, { "disabled", "Off" }, { NULL, NULL } }, "auto" },
	{ "arq_msx_sprite_limit", "Sprite Limit", NULL,
		"The video chip shows at most 4 sprites on a line, or 8 in most MSX2 games, so crowded scenes flicker. None draws "
		"them all, against the hardware: a few games hide things with the limit, and those will show.",
		NULL, "advanced", { { "hardware", "4 or 8 a Line (Hardware)" }, { "none", "None" }, { NULL, NULL } }, "hardware" },
	{ "arq_msx_fast_writes", "Fast Video Writes", NULL,
		"Some MSX games send the video chip bytes faster than many MSXs could take them. All Arrive: none is lost, as "
		"on an MSX2. As on an MSX: those too fast damage the picture, as Texas Instruments' chip had it.",
		NULL, "advanced", { { "all", "All Arrive" }, { "real", "As on an MSX" }, { NULL, NULL } }, "all" },
	{ "arq_msx_channel_a", "PSG Channel A", NULL, "The sound chip's first channel.", NULL, "advanced", SWITCH_VALUES, "enabled" },
	{ "arq_msx_channel_b", "PSG Channel B", NULL, "The sound chip's second channel.", NULL, "advanced", SWITCH_VALUES, "enabled" },
	{ "arq_msx_channel_c", "PSG Channel C", NULL, "The sound chip's third channel.", NULL, "advanced", SWITCH_VALUES, "enabled" },
	{ "arq_msx_channel_click", "Key Click", NULL, "The one-bit sound of the keys, which some games play speech on.", NULL, "advanced", SWITCH_VALUES, "enabled" },
	{ "arq_msx_channel_music", "MSX-MUSIC Channels", NULL, "The FM sound chip's nine voices.", NULL, "advanced", SWITCH_VALUES, "enabled" },
	{ "arq_msx_channel_audio", "MSX-AUDIO Channels", NULL, "MSX-AUDIO's nine voices and its recorded sound.", NULL, "advanced", SWITCH_VALUES, "enabled" },
	{ "arq_msx_channel_moonsound", "Moonsound Channels", NULL, "Moonsound's FM voices and its recorded ones.", NULL, "advanced", SWITCH_VALUES, "enabled" },
	{ "arq_msx_channel_pcm", "PCM", NULL, "The turbo R's sampled sound.", NULL, "advanced", SWITCH_VALUES, "enabled" },
	{ "arq_msx_channel_cart", "Cartridge Sound", NULL, "The sound chip in a cartridge: the SCC, the SCC-I or Yamaha's FM unit.", NULL, "advanced", SWITCH_VALUES, "enabled" },
	{ NULL, NULL, NULL, NULL, NULL, NULL, { { NULL, NULL } }, NULL },
};

static struct retro_core_option_v2_category categories[] = {
	{ "system", "System", "The computer's BIOS and region." },
	{ "video", "Video", "The picture's borders and colors." },
	{ "audio", "Audio", "The FM sound chip and the sound cartridge." },
	{ "audio_channels", "Audio: Channels", "How loud each sound chip is, and from which side." },
	{ "input", "Input", "What controller 1 is." },
	{ "input_keys", "Input: Keys", "The keys controller 1's other buttons press." },
	{ "input_guns", "Input: Light Guns and Mice", "How a light gun is aimed." },
	{ "link", "Link", "A modem to call bulletin boards with." },
	{ "media", "Media and Saves", "The cartridge in the slot, tapes and the floppy drive." },
	{ "advanced", "Advanced", "Switches to mute sound channels, for ripping music." },
	{ NULL, NULL, NULL },
};
static struct retro_core_options_v2 options = { categories, optionDefinitions };

// The pad's buttons with a key of their own
static const struct {
	unsigned id;
	const char* option;
	int key;  // until the player picks another
} buttons[] = {
	{ RETRO_DEVICE_ID_JOYPAD_START, "arq_msx_key_start", MSX_KEY_F1 },
	{ RETRO_DEVICE_ID_JOYPAD_X, "arq_msx_key_x", MSX_KEY_RETURN },
	{ RETRO_DEVICE_ID_JOYPAD_Y, "arq_msx_key_y", MSX_KEY_M },
	{ RETRO_DEVICE_ID_JOYPAD_L, "arq_msx_key_l", MSX_KEY_1 },
	{ RETRO_DEVICE_ID_JOYPAD_R, "arq_msx_key_r", MSX_KEY_2 },
	{ RETRO_DEVICE_ID_JOYPAD_L2, "arq_msx_key_l2", MSX_KEY_3 },
	{ RETRO_DEVICE_ID_JOYPAD_R2, "arq_msx_key_r2", MSX_KEY_N },
	{ RETRO_DEVICE_ID_JOYPAD_L3, "arq_msx_key_l3", MSX_KEY_ESC },
	{ RETRO_DEVICE_ID_JOYPAD_R3, "arq_msx_key_r3", MSX_KEY_F5 },
};
enum { BUTTONS = sizeof(buttons) / sizeof(*buttons) };
static int buttonKeys[BUTTONS];
// What the game loaded is known to need of the pad
static struct MsxPad gamePad = { 0, -1, false, false };
static int gameDevice = MSX_JOYSTICK;
static bool realGun, crosshair;

static bool hasGun(void) {
	return msx.device[0] == MSX_GUNSTICK || msx.device[0] == MSX_LASER;
}
static int mouseSpeed = 100;
static bool letters;
static bool joystickOn = true, cursorKeys = true, oskWanted = true, stickDpad = true;

// The keyboard on the screen: the international MSX's, and its number pad
#define K(label, row, x, width, key) { label, row, x, width, 0, MSX_KEY_##key }
static const struct OskKey keyboardKeys[] = {
	K("ESC", 0, 0, 3, ESC), K("F1", 0, 3, 3, F1), K("F2", 0, 6, 3, F2), K("F3", 0, 9, 3, F3), K("F4", 0, 12, 3, F4),
	K("F5", 0, 15, 3, F5), K("STOP", 0, 18, 4, STOP), K("SEL", 0, 22, 3, SELECT), K("HOME", 0, 25, 4, HOME),
	K("INS", 0, 29, 3, INSERT), K("DEL", 0, 32, 3, DELETE),
	K("1\n!", 1, 0, 2, 1), K("2\n@", 1, 2, 2, 2), K("3\n#", 1, 4, 2, 3), K("4\n$", 1, 6, 2, 4), K("5\n%", 1, 8, 2, 5), K("6\n\3", 1, 10, 2, 6),
	K("7\n&", 1, 12, 2, 7), K("8\n*", 1, 14, 2, 8), K("9\n(", 1, 16, 2, 9), K("0\n)", 1, 18, 2, 0), K("-\n_", 1, 20, 2, MINUS),
	K("=\n+", 1, 22, 2, EQUALS), K("\\\n|", 1, 24, 2, BACKSLASH), K("BS", 1, 26, 3, BACKSPACE),
	K("TAB", 2, 0, 3, TAB), K("Q", 2, 3, 2, Q), K("W", 2, 5, 2, W), K("E", 2, 7, 2, E), K("R", 2, 9, 2, R),
	K("T", 2, 11, 2, T), K("Y", 2, 13, 2, Y), K("U", 2, 15, 2, U), K("I", 2, 17, 2, I), K("O", 2, 19, 2, O),
	K("P", 2, 21, 2, P), K("[\n\5", 2, 23, 2, LEFT_BRACKET), K("]\n\6", 2, 25, 2, RIGHT_BRACKET), K("RETURN", 2, 27, 5, RETURN),
	K("CTRL", 3, 0, 4, CTRL), K("A", 3, 4, 2, A), K("S", 3, 6, 2, S), K("D", 3, 8, 2, D), K("F", 3, 10, 2, F),
	K("G", 3, 12, 2, G), K("H", 3, 14, 2, H), K("J", 3, 16, 2, J), K("K", 3, 18, 2, K), K("L", 3, 20, 2, L),
	K(";\n:", 3, 22, 2, SEMICOLON), K("'\n\"", 3, 24, 2, QUOTE), K("`\n\4", 3, 26, 2, BACKQUOTE),
	K("SHIFT\n\1", 4, 0, 5, SHIFT), K("Z", 4, 5, 2, Z), K("X", 4, 7, 2, X), K("C", 4, 9, 2, C), K("V", 4, 11, 2, V),
	K("B", 4, 13, 2, B), K("N", 4, 15, 2, N), K("M", 4, 17, 2, M), K(",\n<", 4, 19, 2, COMMA), K(".\n>", 4, 21, 2, PERIOD),
	K("/\n?", 4, 23, 2, SLASH), K("DEAD", 4, 25, 4, DEAD),
	K("CAPS", 5, 0, 4, CAPS), K("GRAPH", 5, 4, 4, GRAPH), K("SPACE", 5, 8, 10, SPACE), K("CODE", 5, 18, 4, CODE),
	K("{", 5, 22, 2, LEFT), K("~", 5, 24, 2, DOWN), K("^", 5, 26, 2, UP), K("}", 5, 28, 2, RIGHT),
};
static const struct OskKey numberKeys[] = {
	K("7", 0, 0, 2, PAD_7), K("8", 0, 2, 2, PAD_8), K("9", 0, 4, 2, PAD_9), K("/", 0, 6, 2, PAD_DIVIDE),
	K("4", 1, 0, 2, PAD_4), K("5", 1, 2, 2, PAD_5), K("6", 1, 4, 2, PAD_6), K("*", 1, 6, 2, PAD_MULTIPLY),
	K("1", 2, 0, 2, PAD_1), K("2", 2, 2, 2, PAD_2), K("3", 2, 4, 2, PAD_3), K("-", 2, 6, 2, PAD_MINUS),
	K("0", 3, 0, 2, PAD_0), K(".", 3, 2, 2, PAD_PERIOD), K(",", 3, 4, 2, PAD_COMMA), K("+", 3, 6, 2, PAD_PLUS),
};
#undef K
// A Japanese MSX has other signs on some of them
static const struct {
	uint8_t key;
	const char* label;
} japaneseLabels[] = {
	{ MSX_KEY_2, "2\n\"" }, { MSX_KEY_6, "6\n&" }, { MSX_KEY_7, "7\n'" }, { MSX_KEY_8, "8\n(" }, { MSX_KEY_9, "9\n)" }, { MSX_KEY_0, "0" },
	{ MSX_KEY_MINUS, "-\n=" }, { MSX_KEY_EQUALS, "\3\n\4" }, { MSX_KEY_LEFT_BRACKET, "@\n`" }, { MSX_KEY_RIGHT_BRACKET, "[\n\5" },
	{ MSX_KEY_SEMICOLON, ";\n+" }, { MSX_KEY_QUOTE, ":\n*" }, { MSX_KEY_BACKQUOTE, "]\n\6" }, { MSX_KEY_DEAD, "_" },
};
static struct OskKey japaneseKeys[sizeof(keyboardKeys) / sizeof(*keyboardKeys)];
static const struct OskPage japanesePage = { "KEYBOARD", japaneseKeys, sizeof(japaneseKeys) / sizeof(*japaneseKeys), "BS", "RETURN" };
static const struct OskPage keyboardPage = { "KEYBOARD", keyboardKeys, sizeof(keyboardKeys) / sizeof(*keyboardKeys), "BS", "RETURN" };
static const struct OskPage numberPage = { "NUMBER PAD", numberKeys, sizeof(numberKeys) / sizeof(*numberKeys), NULL, NULL };

static void giveDescriptors(void) {
	bool const japaneseKeyboard = !(msx.bios[0x2C] & 15);
	const struct OskPage* const pages[] = { japaneseKeyboard ? &japanesePage : &keyboardPage, &numberPage };
	memcpy(japaneseKeys, keyboardKeys, sizeof(japaneseKeys));
	for (size_t i = 0; i < sizeof(japaneseKeys) / sizeof(*japaneseKeys); i++) {
		for (size_t j = 0; j < sizeof(japaneseLabels) / sizeof(*japaneseLabels); j++) {
			japaneseKeys[i].label = japaneseKeys[i].code == japaneseLabels[j].key ? japaneseLabels[j].label : japaneseKeys[i].label;
		}
	}
	oskUse(pages, loaded && oskWanted ? 2 : 0);
	static struct retro_input_descriptor d[2 * 6 + BUTTONS + 2 * 4 + 2];
	static char names[BUTTONS][24];
	static const struct {
		unsigned id;
		const char* name;
	} stick[6] = {
		{ RETRO_DEVICE_ID_JOYPAD_UP, "Up" }, { RETRO_DEVICE_ID_JOYPAD_DOWN, "Down" }, { RETRO_DEVICE_ID_JOYPAD_LEFT, "Left" },
		{ RETRO_DEVICE_ID_JOYPAD_RIGHT, "Right" }, { RETRO_DEVICE_ID_JOYPAD_A, "Trigger A" }, { RETRO_DEVICE_ID_JOYPAD_B, "Trigger B" },
	};
	unsigned n = 0;
	for (unsigned port = 0; port < 2; port++) {
		for (int i = 0; i < 6; i++) {
			static const char* const mouse[] = { "Mouse Up", "Mouse Down", "Mouse Left", "Mouse Right", "Left Button", "Right Button" };
			static const char* const gun[] = { "Aim Up", "Aim Down", "Aim Left", "Aim Right", "Light Gun Trigger", "B" };
			static const char* const dial[] = { "Up", "Down", "Turn Left", "Turn Right", "Button", "B" };
			const char* const name = !port && msx.device[0] ? (hasGun() ? gun : msx.device[0] == MSX_MOUSE ? mouse : dial)[i] :
				i == 4 && !port && cursorKeys ? "Trigger A / Space" : stick[i].name;
			d[n++] = (struct retro_input_descriptor) { port, RETRO_DEVICE_JOYPAD, 0, stick[i].id, name };
		}
	}
	for (int i = 0; i < BUTTONS; i++) {
		for (const struct KeysName* k = keyNames; k->name; k++) {
			if (k->key == buttonKeys[i]) {
				snprintf(names[i], sizeof(names[i]), "Key: %s", k->name);
				d[n++] = (struct retro_input_descriptor) { 0, RETRO_DEVICE_JOYPAD, 0, buttons[i].id, names[i] };
			}
		}
	}
	for (unsigned i = 0; stickDpad && i < 4; i++) {
		if (!msx.device[i >> 1]) {
			d[n++] = (struct retro_input_descriptor) { i >> 1, RETRO_DEVICE_ANALOG, RETRO_DEVICE_INDEX_ANALOG_LEFT, i & 1, i & 1 ? "Up / Down" : "Left / Right" };
		}
	}
	if (msx.device[0]) {
		for (unsigned i = 0; i < 4; i++) {
			d[n++] = (struct retro_input_descriptor) { 0, RETRO_DEVICE_ANALOG, i >> 1, i & 1, i & 1 ? "Move Up and Down" : "Move Left and Right" };
		}
	}
	if (oskHas()) {
		d[n++] = (struct retro_input_descriptor) { 0, RETRO_DEVICE_JOYPAD, 0, RETRO_DEVICE_ID_JOYPAD_SELECT, "On-Screen Keyboard" };
	}
	d[n] = (struct retro_input_descriptor) { 0 };
	environ_cb(RETRO_ENVIRONMENT_SET_INPUT_DESCRIPTORS, d);
}

static void setGeometry(void);

// A percentage option, in 256ths
static enum { GFX_AUTO, GFX_COMPUTER, GFX_OWN } gfxPicture;

static int16_t percent(const char* key, int otherwise) {
	const char* const v = optionValue(environ_cb, key);
	return (int16_t) ((v ? atoi(v) : otherwise) * 256 / 100);
}

static void readMix(void) {
	gfxPicture = optionIs(environ_cb, "arq_msx_graphics9000_picture", "computer") ? GFX_COMPUTER :
		optionIs(environ_cb, "arq_msx_graphics9000_picture", "graphics9000") ? GFX_OWN : GFX_AUTO;
	int16_t const psg = percent("arq_msx_volume_psg", 100);
	int16_t const wide = optionIs(environ_cb, "arq_msx_stereo", "wide") ? 256 : optionIs(environ_cb, "arq_msx_stereo", "narrow") ? 102 : 0;
	for (int i = MSX_MIX_A; i <= MSX_MIX_C; i++) {
		msx.mix[i].gain = (int16_t) (psg - 256);
		msx.mix[i].side = (int16_t) ((i - MSX_MIX_B) * wide);
	}
	msx.mix[MSX_MIX_MUSIC].gain = (int16_t) (percent("arq_msx_volume_music", 100) - 256);
	msx.mix[MSX_MIX_AUDIO].gain = (int16_t) (percent("arq_msx_volume_audio", 100) - 256);
	msx.mix[MSX_MIX_MOON].gain = (int16_t) (percent("arq_msx_volume_moonsound", 100) - 256);
	msx.mix[MSX_MIX_CART].gain = (int16_t) (percent("arq_msx_volume_cart", 100) - 256);
	msx.mix[MSX_MIX_MUSIC].side = percent("arq_msx_position_music", 0);
	msx.mix[MSX_MIX_AUDIO].side = percent("arq_msx_position_audio", 0);
	msx.mix[MSX_MIX_CART].side = percent("arq_msx_position_cart", 0);
}

// The colors shown for an MSX's 16, and with a one-color screen for each of the MSX2's 32768
static bool oneColor;
static uint16_t shades[0x8000];

static uint16_t onScreen(unsigned red, unsigned green, unsigned blue, uint32_t tint) {
	if (tint) {
		// (NTSC's luminance)
		unsigned const y = (red * 299 + green * 587 + blue * 114 + 500) / 1000;
		red = y * (tint >> 16) / 255, green = y * (tint >> 8 & 0xFF) / 255, blue = y * (tint & 0xFF) / 255;
	}
	return (uint16_t) ((red >> 3) << 11 | (green >> 2) << 5 | blue >> 3);
}

static void setColors(void) {
	// The V9938's palette at power on, three bits each of red, green and blue (its Data Book)
	static const uint16_t msx2[16] = { 0x000, 0x000, 0x161, 0x373, 0x117, 0x237, 0x511, 0x267, 0x711, 0x733, 0x661, 0x664, 0x141, 0x625, 0x555, 0x777 };
	static uint32_t made = 1;
	uint32_t const tint = optionIs(environ_cb, "arq_msx_screen", "white") ? 0xFFFFFF : optionIs(environ_cb, "arq_msx_screen", "green") ? 0x33FF66 :
		optionIs(environ_cb, "arq_msx_screen", "amber") ? 0xFFB000 : 0;
	bool const later = optionIs(environ_cb, "arq_msx_palette", "msx2");
	for (int i = 0; i < 16; i++) {
		unsigned const c = msx2[i];
		colors[i] = later ? onScreen((c >> 8) * 255 / 7, (c >> 4 & 7) * 255 / 7, (c & 7) * 255 / 7, tint) :
			onScreen(msxColors[i] >> 16, msxColors[i] >> 8 & 0xFF, msxColors[i] & 0xFF, tint);
	}
	oneColor = tint;
	for (unsigned c = 0; tint && tint != made && c < 0x8000; c++) {
		shades[c] = onScreen((c >> 10) * 255 / 31, (c >> 5 & 31) * 255 / 31, (c & 31) * 255 / 31, tint);
	}
	made = tint ? tint : made;
}

static void readOptions(void) {
	optionsRefresh(environ_cb);
	int const oldX = cropX, oldY = cropY;
	bool const none = optionIs(environ_cb, "arq_msx_borders", "none"), full = optionIs(environ_cb, "arq_msx_borders", "full");
	cropX = full ? 0 : none ? TMS9918_LEFT : 5;
	cropY = full ? 0 : none ? MSX_BORDER : 16;
	if (loaded && (cropX != oldX || cropY != oldY)) {
		setGeometry();
	}
	const char* const controller = optionValue(environ_cb, "arq_msx_controller");
	joystickOn = !controller || strcmp(controller, "keys");
	cursorKeys = !controller || strcmp(controller, "joystick");
	msx.printer = optionIs(environ_cb, "arq_msx_printer", "file") ? MSX_PRINTER : optionIs(environ_cb, "arq_msx_printer", "simpl") ? MSX_SIMPL : MSX_NO_PRINTER;
	const char* const port1 = optionValue(environ_cb, "arq_msx_port1");
	msx.device[0] = (uint8_t) (!port1 || !strcmp(port1, "auto") ? gameDevice : !strcmp(port1, "mouse") ? MSX_MOUSE :
		!strcmp(port1, "dial") ? MSX_DIAL : !strcmp(port1, "gunstick") ? MSX_GUNSTICK : !strcmp(port1, "laser") ? MSX_LASER : MSX_JOYSTICK);
	// (One game looks for the Gunstick in the other port. Two Terminator Lasers are two players, who'd fire at once)
	msx.device[1] = msx.device[0] == MSX_GUNSTICK ? MSX_GUNSTICK : MSX_JOYSTICK;
	realGun = optionIs(environ_cb, "arq_msx_gun_aim", "lightgun");
	crosshair = !optionIs(environ_cb, "arq_msx_crosshair", "disabled");
	const char* const speed = optionValue(environ_cb, "arq_msx_mouse_speed");
	mouseSpeed = speed && atoi(speed) > 0 ? atoi(speed) : 100;
	oskWanted = !optionIs(environ_cb, "arq_msx_osk", "disabled");
	oskPadThumbs(optionIs(environ_cb, "arq_msx_osk_thumbs", "buttons"));
	const char* const opacity = optionValue(environ_cb, "arq_msx_osk_opacity");
	oskOpacity(opacity && atoi(opacity) > 0 ? (unsigned) atoi(opacity) : 50);
	oskAtTop(optionIs(environ_cb, "arq_msx_osk_place", "top"));
	oskTypeWith(optionIs(environ_cb, "arq_msx_osk_type", "l_r") ? OSK_TYPE_L_R :
		optionIs(environ_cb, "arq_msx_osk_type", "l2_r2") ? OSK_TYPE_L2_R2 : OSK_TYPE_AUTO);
	stickDpad = !optionIs(environ_cb, "arq_msx_left_stick_dpad", "disabled");
	for (int i = 0; i < BUTTONS; i++) {
		buttonKeys[i] = keysOption(environ_cb, buttons[i].option, keyNames, buttons[i].key);
	}
	const char* const start = optionValue(environ_cb, buttons[0].option);
	if (!start || !strcmp(start, "Auto")) {
		buttonKeys[0] = gamePad.start >= 0 ? gamePad.start : buttons[0].key;
	}
	const char* const wantLetters = optionValue(environ_cb, "arq_msx_letters");
	letters = wantLetters && !strcmp(wantLetters, "enabled") ? true : wantLetters && !strcmp(wantLetters, "disabled") ? false : gamePad.letters && cursorKeys;
	static const struct {
		const char* key;
		uint16_t bit;
	} channels[] = {
		{ "arq_msx_channel_a", MSX_MUTE_A }, { "arq_msx_channel_b", MSX_MUTE_B }, { "arq_msx_channel_c", MSX_MUTE_C },
		{ "arq_msx_channel_click", MSX_MUTE_CLICK }, { "arq_msx_channel_cart", MSX_MUTE_CART },
		{ "arq_msx_channel_music", MSX_MUTE_MUSIC }, { "arq_msx_channel_pcm", MSX_MUTE_PCM }, { "arq_msx_channel_audio", MSX_MUTE_AUDIO },
		{ "arq_msx_channel_moonsound", MSX_MUTE_MOON },
	};
	const char* const cpu = optionValue(environ_cb, "arq_msx_cpu_speed");
	msx.faster = cpu && !strcmp(cpu, "5") ? 1 : cpu && !strcmp(cpu, "10") ? 2 : 0;
	readMix();
	setColors();
	msx.tooFast = optionIs(environ_cb, "arq_msx_fast_writes", "real");
	msx.allSprites = optionIs(environ_cb, "arq_msx_sprite_limit", "none");
	msx.fastTape = !optionIs(environ_cb, "arq_msx_tape_loading", "real");
	msx.drives.quick = msx.turboDrives.quick = !optionIs(environ_cb, "arq_msx_disk_loading", "real");
	msx.muted = 0;
	for (size_t i = 0; i < sizeof(channels) / sizeof(*channels); i++) {
		msx.muted |= optionIs(environ_cb, channels[i].key, "disabled") ? channels[i].bit : 0;
	}
	if (loaded) {
		giveDescriptors();
	}
}

// --- The frontend

#define CARTRIDGES "rom|mx1|mx2"
#define DISKS "dsk|di1|di2|dmk"
#define GAME_FILES CARTRIDGES "|" DISKS "|cas|tsx|m3u|hdd"

void retro_set_environment(retro_environment_t cb) {
	environ_cb = cb;
	static const struct retro_controller_description pads[] = { { "Joystick", RETRO_DEVICE_JOYPAD } };
	static const struct retro_controller_info info[] = { { pads, 1 }, { pads, 1 }, { NULL, 0 } };
	cb(RETRO_ENVIRONMENT_SET_CONTROLLER_INFO, (void*) info);
	arqVfsSetup(cb);
	keysOptions(optionDefinitions, "arq_msx_key_", keyNames);
	// Start has Auto before the rest
	static struct KeysName startNames[sizeof(keyNames) / sizeof(*keyNames) + 1] = { { "Auto", -1 } };
	memcpy(startNames + 1, keyNames, sizeof(keyNames));
	keysOptions(optionDefinitions, "arq_msx_key_start", startNames);
	optionsGive(cb, &options);
	struct retro_log_callback log;
	logger = cb(RETRO_ENVIRONMENT_GET_LOG_INTERFACE, &log) ? log.log : NULL;
}

void retro_set_video_refresh(retro_video_refresh_t cb) { video_cb = cb; }
void retro_set_audio_sample(retro_audio_sample_t cb) { (void) cb; }
void retro_set_audio_sample_batch(retro_audio_sample_batch_t cb) { audio_batch_cb = cb; }
void retro_set_input_poll(retro_input_poll_t cb) { input_poll_cb = cb; }
void retro_set_input_state(retro_input_state_t cb) { input_state_cb = cb; }
void retro_init(void) {}
void retro_deinit(void) {}
unsigned retro_api_version(void) { return RETRO_API_VERSION; }
void retro_set_controller_port_device(unsigned port, unsigned device) { (void) port, (void) device; }

void retro_get_system_info(struct retro_system_info* info) {
	memset(info, 0, sizeof(*info));
	info->library_name = "arqMSX";
	info->library_version = "1.0";
	info->valid_extensions = GAME_FILES;
	info->need_fullpath = false;
	info->block_extract = false;
}

// Whether the picture is the Graphics9000's
static bool showsGfx(void) {
	return msx.gfx && msx.g.used && msx.g.chip.shownWidth && gfxPicture != GFX_COMPUTER && (msx.g.chip.shown || gfxPicture == GFX_OWN);
}

static unsigned shownHeight(void) {
	return showsGfx() ? msx.g.chip.shownHeight : (unsigned) (MSX_HEIGHT - 2 * cropY);
}

// The TMS9918's dots are 5.37 MHz: 8 to 7 of a square one's on a 60 Hz television, and 1.39 to 1 on a 50 Hz
// one (6.14 and 7.375 MHz being square there)
static unsigned shownWidth(void) {
	return showsGfx() ? msx.g.chip.shownWidth : msx.msx2 ? (unsigned) (MSX2_WIDTH - 4 * cropX) : (unsigned) (MSX_WIDTH - 2 * cropX);
}

static void getGeometry(struct retro_game_geometry* g) {
	memset(g, 0, sizeof(*g));
	g->base_width = shownWidth();
	g->base_height = shownHeight();
	g->max_width = V9990_WIDTH;
	g->max_height = V9990_HEIGHT;
	double const dot = (msx.pal ? 7375000.0 / (MSX_CRYSTAL / 2) : 8.0 / 7.0) / (msx.msx2 ? 2 : 1);
	g->aspect_ratio = (float) (g->base_width * dot / g->base_height);
	if (showsGfx()) {
		// Its lines last 256 of the MSX's dots, or 288 with the borders used too; those of its finer scans fill the screen
		unsigned const lines = g->base_height > 290 ? g->base_height / 2 : g->base_height;
		g->aspect_ratio = g->base_width == 640 ? 4.0f / 3 : (float) ((g->base_width % 192 ? 256 : 288) * dot * (msx.msx2 ? 2 : 1) / lines);
	}
}

static void setGeometry(void) {
	struct retro_game_geometry g;
	getGeometry(&g);
	environ_cb(RETRO_ENVIRONMENT_SET_GEOMETRY, &g);
}

void retro_get_system_av_info(struct retro_system_av_info* info) {
	memset(info, 0, sizeof(*info));
	getGeometry(&info->geometry);
	info->timing.fps = msxFps(msx.pal);
	info->timing.sample_rate = msxSoundHz();
}

unsigned retro_get_region(void) {
	return msx.pal ? RETRO_REGION_PAL : RETRO_REGION_NTSC;
}

// --- Input

static void press(int key) {
	if (key == KEY_PAUSE) {
		msx.pauseKey = true;
		return;
	}
	msx.keys[key >> 3] |= (uint8_t) (1u << (key & 7));
}

// The player's keyboard: each key where it is on the international MSX
static const struct KeysHeld heldKeys[] = {
	{ RETROK_a, MSX_KEY_A, -1 }, { RETROK_b, MSX_KEY_B, -1 }, { RETROK_c, MSX_KEY_C, -1 }, { RETROK_d, MSX_KEY_D, -1 },
	{ RETROK_e, MSX_KEY_E, -1 }, { RETROK_f, MSX_KEY_F, -1 }, { RETROK_g, MSX_KEY_G, -1 }, { RETROK_h, MSX_KEY_H, -1 },
	{ RETROK_i, MSX_KEY_I, -1 }, { RETROK_j, MSX_KEY_J, -1 }, { RETROK_k, MSX_KEY_K, -1 }, { RETROK_l, MSX_KEY_L, -1 },
	{ RETROK_m, MSX_KEY_M, -1 }, { RETROK_n, MSX_KEY_N, -1 }, { RETROK_o, MSX_KEY_O, -1 }, { RETROK_p, MSX_KEY_P, -1 },
	{ RETROK_q, MSX_KEY_Q, -1 }, { RETROK_r, MSX_KEY_R, -1 }, { RETROK_s, MSX_KEY_S, -1 }, { RETROK_t, MSX_KEY_T, -1 },
	{ RETROK_u, MSX_KEY_U, -1 }, { RETROK_v, MSX_KEY_V, -1 }, { RETROK_w, MSX_KEY_W, -1 }, { RETROK_x, MSX_KEY_X, -1 },
	{ RETROK_y, MSX_KEY_Y, -1 }, { RETROK_z, MSX_KEY_Z, -1 }, { RETROK_0, MSX_KEY_0, -1 }, { RETROK_1, MSX_KEY_1, -1 },
	{ RETROK_2, MSX_KEY_2, -1 }, { RETROK_3, MSX_KEY_3, -1 }, { RETROK_4, MSX_KEY_4, -1 }, { RETROK_5, MSX_KEY_5, -1 },
	{ RETROK_6, MSX_KEY_6, -1 }, { RETROK_7, MSX_KEY_7, -1 }, { RETROK_8, MSX_KEY_8, -1 }, { RETROK_9, MSX_KEY_9, -1 },
	{ RETROK_KP0, MSX_KEY_PAD_0, -1 }, { RETROK_KP1, MSX_KEY_PAD_1, -1 }, { RETROK_KP2, MSX_KEY_PAD_2, -1 },
	{ RETROK_KP3, MSX_KEY_PAD_3, -1 }, { RETROK_KP4, MSX_KEY_PAD_4, -1 }, { RETROK_KP5, MSX_KEY_PAD_5, -1 },
	{ RETROK_KP6, MSX_KEY_PAD_6, -1 }, { RETROK_KP7, MSX_KEY_PAD_7, -1 }, { RETROK_KP8, MSX_KEY_PAD_8, -1 },
	{ RETROK_KP9, MSX_KEY_PAD_9, -1 }, { RETROK_MINUS, MSX_KEY_MINUS, -1 }, { RETROK_EQUALS, MSX_KEY_EQUALS, -1 },
	{ RETROK_BACKSLASH, MSX_KEY_BACKSLASH, -1 }, { RETROK_LEFTBRACKET, MSX_KEY_LEFT_BRACKET, -1 },
	{ RETROK_RIGHTBRACKET, MSX_KEY_RIGHT_BRACKET, -1 }, { RETROK_SEMICOLON, MSX_KEY_SEMICOLON, -1 },
	{ RETROK_QUOTE, MSX_KEY_QUOTE, -1 }, { RETROK_BACKQUOTE, MSX_KEY_BACKQUOTE, -1 }, { RETROK_COMMA, MSX_KEY_COMMA, -1 },
	{ RETROK_PERIOD, MSX_KEY_PERIOD, -1 }, { RETROK_SLASH, MSX_KEY_SLASH, -1 }, { RETROK_RCTRL, MSX_KEY_DEAD, -1 },
	{ RETROK_LSHIFT, MSX_KEY_SHIFT, -1 }, { RETROK_RSHIFT, MSX_KEY_SHIFT, -1 }, { RETROK_LCTRL, MSX_KEY_CTRL, -1 },
	{ RETROK_LALT, MSX_KEY_GRAPH, -1 }, { RETROK_CAPSLOCK, MSX_KEY_CAPS, -1 }, { RETROK_RALT, MSX_KEY_CODE, -1 },
	{ RETROK_F1, MSX_KEY_F1, -1 }, { RETROK_F2, MSX_KEY_F2, -1 }, { RETROK_F3, MSX_KEY_F3, -1 }, { RETROK_F4, MSX_KEY_F4, -1 },
	{ RETROK_F5, MSX_KEY_F5, -1 }, { RETROK_ESCAPE, MSX_KEY_ESC, -1 }, { RETROK_TAB, MSX_KEY_TAB, -1 },
	{ RETROK_PAUSE, KEY_PAUSE, -1 }, { RETROK_BREAK, KEY_PAUSE, -1 },
	{ RETROK_F8, MSX_KEY_STOP, -1 }, { RETROK_END, MSX_KEY_STOP, -1 }, { RETROK_BACKSPACE, MSX_KEY_BACKSPACE, -1 },
	{ RETROK_F7, MSX_KEY_SELECT, -1 }, { RETROK_PAGEDOWN, MSX_KEY_SELECT, -1 }, { RETROK_RETURN, MSX_KEY_RETURN, -1 },
	{ RETROK_KP_ENTER, MSX_KEY_RETURN, -1 }, { RETROK_SPACE, MSX_KEY_SPACE, -1 }, { RETROK_HOME, MSX_KEY_HOME, -1 },
	{ RETROK_INSERT, MSX_KEY_INSERT, -1 }, { RETROK_DELETE, MSX_KEY_DELETE, -1 }, { RETROK_LEFT, MSX_KEY_LEFT, -1 },
	{ RETROK_UP, MSX_KEY_UP, -1 }, { RETROK_DOWN, MSX_KEY_DOWN, -1 }, { RETROK_RIGHT, MSX_KEY_RIGHT, -1 },
	{ RETROK_KP_MULTIPLY, MSX_KEY_PAD_MULTIPLY, -1 }, { RETROK_KP_PLUS, MSX_KEY_PAD_PLUS, -1 },
	{ RETROK_KP_DIVIDE, MSX_KEY_PAD_DIVIDE, -1 }, { RETROK_KP_MINUS, MSX_KEY_PAD_MINUS, -1 },
	{ RETROK_KP_PERIOD, MSX_KEY_PAD_PERIOD, -1 }, { RETROK_UNKNOWN, -1, -1 },
};

static void pressOsk(const struct OskKey* key) {
	press((int) key->code);
}

// The mouse's or the dial's move this frame along an axis: a real mouse's, a stick's (finer near its middle) and the
// D-pad's
static int moved(int v, unsigned axis, int pad) {
	for (unsigned stick = 0; stick < 2 && !oskTakesPad(); stick++) {
		int const at = input_state_cb(0, RETRO_DEVICE_ANALOG, stick, axis) / 328;  // to 100
		int const past = at > 15 ? at - 15 : at < -15 ? at + 15 : 0;
		v += past ? past * abs(past) * 7 / (85 * 85) + (past > 0 ? 1 : -1) : 0;
	}
	v += pad * 3;
	int const scaled = v * mouseSpeed / 100;
	return scaled ? scaled : (v > 0) - (v < 0);
}

static int stickMove(unsigned axis, int pad) {
	return moved(0, axis, pad);
}

static int movedBy(unsigned axis, int pad) {
	return moved(input_state_cb(0, RETRO_DEVICE_MOUSE, 0, axis ? RETRO_DEVICE_ID_MOUSE_Y : RETRO_DEVICE_ID_MOUSE_X), axis, pad);
}

// Where the light gun points: a real one, or a mouse or a touch, or moved by the sticks and the D-pad from there
static void aimGun(const bool* pad) {
	static int16_t lastX, lastY;
	if (!realGun && oskTakesPad()) {
		// What touches the picture is typing
		msx.joystick[0] = 0;
		msx.joystick[1] = msx.device[1] ? 0 : msx.joystick[1];
		return;
	}
	unsigned const device = realGun ? RETRO_DEVICE_LIGHTGUN : RETRO_DEVICE_POINTER;
	int16_t const x = input_state_cb(0, device, 0, realGun ? RETRO_DEVICE_ID_LIGHTGUN_SCREEN_X : RETRO_DEVICE_ID_POINTER_X);
	int16_t const y = input_state_cb(0, device, 0, realGun ? RETRO_DEVICE_ID_LIGHTGUN_SCREEN_Y : RETRO_DEVICE_ID_POINTER_Y);
	bool const down = input_state_cb(0, device, 0, realGun ? RETRO_DEVICE_ID_LIGHTGUN_TRIGGER : RETRO_DEVICE_ID_POINTER_PRESSED);
	int const width = MSX_WIDTH - 2 * cropX, height = MSX_HEIGHT - 2 * cropY;
	bool const off = x == -0x8000 || y == -0x8000 || (realGun && input_state_cb(0, device, 0, RETRO_DEVICE_ID_LIGHTGUN_IS_OFFSCREEN));
	if (realGun || (!off && (down || x != lastX || y != lastY))) {
		msx.gunX = (int16_t) (off ? -1 : cropX + ((int32_t) x + 0x7FFF) * (width - 1) / 0xFFFE);
		msx.gunY = (int16_t) (cropY + ((int32_t) y + 0x7FFF) * (height - 1) / 0xFFFE);
		lastX = x, lastY = y;
	}
	if (!realGun) {
		int const toX = msx.gunX + stickMove(0, pad[RETRO_DEVICE_ID_JOYPAD_RIGHT] - pad[RETRO_DEVICE_ID_JOYPAD_LEFT]);
		int const toY = msx.gunY + stickMove(1, pad[RETRO_DEVICE_ID_JOYPAD_DOWN] - pad[RETRO_DEVICE_ID_JOYPAD_UP]);
		msx.gunX = (int16_t) (toX < cropX ? cropX : toX >= cropX + width ? cropX + width - 1 : toX);
		msx.gunY = (int16_t) (toY < cropY ? cropY : toY >= cropY + height ? cropY + height - 1 : toY);
	}
	bool const pulled = down || pad[RETRO_DEVICE_ID_JOYPAD_A] || input_state_cb(0, RETRO_DEVICE_MOUSE, 0, RETRO_DEVICE_ID_MOUSE_LEFT);
	msx.joystick[0] = pulled ? MSX_TRIGGER_A : 0;
	msx.joystick[1] = msx.device[1] ? msx.joystick[0] : msx.joystick[1];
}

// A cross where it points, light over dark and dark over light
static void drawCrosshair(unsigned width, unsigned height) {
	int const wide = msx.msx2 ? 2 : 1, atX = msx.gunX - cropX, atY = msx.gunY - cropY;
	for (int d = -5; d <= 5; d++) {
		for (int way = 0; way < 2; way++) {
			int const x = atX + (way ? 0 : d), y = atY + (way ? d : 0);
			if ((d >= -1 && d <= 1) || msx.gunX < 0 || y < 0 || y >= (int) height || x < 0 || x * wide >= (int) width) {
				continue;
			}
			for (int i = 0; i < wide; i++) {
				uint16_t* const p = &video[(unsigned) y * width + (unsigned) (x * wide + i)];
				*p = 2 * (*p >> 11) + (*p >> 5 & 63) + 2 * (*p & 31) > 93 ? 0x0000 : 0xFFFF;
			}
		}
	}
}

static void movePort(const bool* pad) {
	if (hasGun()) {
		aimGun(pad);
		return;
	}
	int const x = movedBy(0, pad[RETRO_DEVICE_ID_JOYPAD_RIGHT] - pad[RETRO_DEVICE_ID_JOYPAD_LEFT]);
	int const y = movedBy(1, pad[RETRO_DEVICE_ID_JOYPAD_DOWN] - pad[RETRO_DEVICE_ID_JOYPAD_UP]);
	if (msx.device[0] == MSX_MOUSE) {
		msxMouse(&msx, 0, x, y);
	} else {
		msxDial(&msx, x);
	}
	msx.joystick[0] = (uint8_t) ((msx.joystick[0] & (MSX_TRIGGER_A | MSX_TRIGGER_B)) |
		(!oskTakesPad() && input_state_cb(0, RETRO_DEVICE_MOUSE, 0, RETRO_DEVICE_ID_MOUSE_LEFT) ? MSX_TRIGGER_A : 0) |
		(!oskTakesPad() && input_state_cb(0, RETRO_DEVICE_MOUSE, 0, RETRO_DEVICE_ID_MOUSE_RIGHT) ? MSX_TRIGGER_B : 0));
}

static void readInput(void) {
	static const struct {
		unsigned id;
		uint8_t line, key, letter;
	} stick[6] = {
		{ RETRO_DEVICE_ID_JOYPAD_UP, MSX_UP, MSX_KEY_UP, MSX_KEY_Q }, { RETRO_DEVICE_ID_JOYPAD_DOWN, MSX_DOWN, MSX_KEY_DOWN, MSX_KEY_A },
		{ RETRO_DEVICE_ID_JOYPAD_LEFT, MSX_LEFT, MSX_KEY_LEFT, MSX_KEY_O }, { RETRO_DEVICE_ID_JOYPAD_RIGHT, MSX_RIGHT, MSX_KEY_RIGHT, MSX_KEY_P },
		{ RETRO_DEVICE_ID_JOYPAD_A, MSX_TRIGGER_A, MSX_KEY_SPACE, 0 }, { RETRO_DEVICE_ID_JOYPAD_B, MSX_TRIGGER_B, 0, 0 },
	};
	memset(msx.keys, 0, sizeof(msx.keys));
	msx.pauseKey = false;
	keysRead(input_state_cb, heldKeys, press);
	bool pads[2][16];
	for (unsigned port = 0; port < 2; port++) {
		for (unsigned id = 0; id < 16; id++) {
			pads[port][id] = input_state_cb(port, RETRO_DEVICE_JOYPAD, 0, id);
		}
		// (A mouse, the dial and a light gun have the stick for themselves)
		unsigned const held = stickDpad && !msx.device[port] ? stickDpadHeld(input_state_cb, port) : 0;
		for (unsigned id = RETRO_DEVICE_ID_JOYPAD_UP; id <= RETRO_DEVICE_ID_JOYPAD_RIGHT; id++) {
			pads[port][id] |= held >> id & 1;
		}
	}
	if (oskHas()) {
		oskUpdate(oskButtons(input_state_cb, 0, pads[0][RETRO_DEVICE_ID_JOYPAD_SELECT]));
		oskForEachDown(pressOsk);
	}
	if (oskTakesPad()) {
		memset(pads[0], 0, sizeof(pads[0]));
	}
	for (unsigned port = 0; port < 2; port++) {
		uint8_t lines = 0;
		for (int i = 0; i < 6; i++) {
			if (pads[port][stick[i].id]) {
				lines |= stick[i].line;
				if (!port && cursorKeys && i < 5 && (i == 4 || (msx.device[0] != MSX_MOUSE && !hasGun()))) {
					press(stick[i].key);
				}
				if (!port && letters && i < 4) {
					press(stick[i].letter);
				}
			}
		}
		msx.joystick[port] = port || joystickOn || msx.device[0] ? lines : 0;
	}
	if (msx.device[0]) {
		movePort(pads[0]);
	}
	msx.joystick[1] |= gamePad.second ? msx.joystick[0] : 0;
	for (int i = 0; i < BUTTONS; i++) {
		if (buttonKeys[i] >= 0 && pads[0][buttons[i].id]) {
			press(buttonKeys[i]);
		}
	}
}

// Frames run for each one shown while a tape is read, with Tape Loading on Fast
enum { FAST_FRAMES = 8 };

// --- Cheats: each AAAA:VV, several joined by + or on lines of their own, as arqCLSC and arqMOS have them: VV is
// written before every frame where the Z80 has RAM at AAAA. On an MSX2, whose RAM is in 16 KB that it moves about,
// that is what's in AAAA's quarter then, and PP/AAAA:VV is 16 KB number PP whether it's there or not. They're read
// again when one changes, and save states don't hold them. There can be as many as the app's lists have.
enum { CHEATS_MOST = 65536 };
static struct Cheat {
	char* text;
	bool on;
}* cheats;
static unsigned cheatRoom;
static struct CheatWrite {
	int16_t segment;  // -1: whichever is there
	uint16_t address;
	uint8_t value;
}* cheatWrites;
static size_t cheatWriteCount, cheatWriteRoom;
static bool cheatsOn, cheatsChanged;

// Up to most hex digits, moving past them: -1 without one, or with more
static long cheatNumber(const char** at, int most) {
	long value = 0;
	int digits = 0;
	for (; isxdigit((unsigned char) **at); ++*at, digits++) {
		int const c = tolower((unsigned char) **at);
		value = digits < most ? value << 4 | (c <= '9' ? c - '0' : c - 'a' + 10) : 0;
	}
	return digits && digits <= most ? value : -1;
}

static bool cheatParse(const char* code) {
	static const char* const between = " \t+\r\n,;";
	while (*(code += strspn(code, between))) {
		long segment = -1, address = cheatNumber(&code, 4);
		if (*code == '/') {
			segment = address, code++;
			address = cheatNumber(&code, 4);
			if (segment < 0 || segment > 0xFF) {
				return false;
			}
		}
		if (address < 0 || (*code != ':' && *code != '=')) {
			return false;
		}
		code++;
		long const value = cheatNumber(&code, 2);
		if (value < 0 || (*code && !strchr(between, *code))) {
			return false;
		}
		if (cheatWriteCount == cheatWriteRoom) {
			size_t const room = cheatWriteRoom ? cheatWriteRoom * 2 : 256;
			struct CheatWrite* const more = realloc(cheatWrites, room * sizeof(*more));
			if (!more) {
				return false;
			}
			cheatWrites = more;
			cheatWriteRoom = room;
		}
		cheatWrites[cheatWriteCount++] = (struct CheatWrite) { (int16_t) segment, (uint16_t) address, (uint8_t) value };
	}
	return true;
}

static void cheatsApply(void) {
	if (cheatsChanged) {
		cheatsChanged = false;
		cheatsOn = false;
		cheatWriteCount = 0;
		bool good = true;
		for (unsigned i = 0; i < cheatRoom; i++) {
			size_t const before = cheatWriteCount;
			cheatsOn |= cheats[i].on;
			if (cheats[i].on && !cheatParse(cheats[i].text)) {
				cheatWriteCount = before;  // one with a part that's wrong is left out whole
				good = false;
			}
		}
		if (!good) {
			struct retro_message message = { "arqMSX: a cheat code wasn't understood (AAAA:VV writes VV to RAM at AAAA)", 240 };
			environ_cb(RETRO_ENVIRONMENT_SET_MESSAGE, &message);
		}
	}
	for (size_t i = 0; i < cheatWriteCount; i++) {
		msxPoke(&msx, cheatWrites[i].segment, cheatWrites[i].address, cheatWrites[i].value);
	}
}

void retro_cheat_reset(void) {
	for (unsigned i = 0; i < cheatRoom; i++) {
		free(cheats[i].text);
	}
	free(cheats);
	free(cheatWrites);
	cheats = NULL;
	cheatWrites = NULL;
	cheatRoom = 0;
	cheatWriteCount = cheatWriteRoom = 0;
	cheatsOn = cheatsChanged = false;
}

void retro_cheat_set(unsigned index, bool enabled, const char* code) {
	if (index >= CHEATS_MOST) {
		return;
	}
	if (index >= cheatRoom) {
		unsigned room = cheatRoom ? cheatRoom : 64;
		while (room <= index) {
			room *= 2;
		}
		struct Cheat* const more = realloc(cheats, room * sizeof(*more));
		if (!more) {
			return;
		}
		memset(more + cheatRoom, 0, (room - cheatRoom) * sizeof(*more));
		cheats = more;
		cheatRoom = room;
	}
	free(cheats[index].text);
	cheats[index].text = code ? strdup(code) : NULL;
	cheats[index].on = enabled && cheats[index].text;
	cheatsOn = cheatsChanged = true;  // (whether any is on is found as they're read, before the next frame)
}

// --- The printer

static char gamePath[4096];

// What's printed goes on the end of a file beside the game's saves, as it was sent: text is text, and pictures are the
// printer's own codes. Not from frames run ahead, which come again
static void print(void) {
	int av = RETRO_AV_ENABLE_VIDEO;
	const char* folder = NULL;
	if (!msx.paperCount || !*gamePath || (environ_cb(RETRO_ENVIRONMENT_GET_AUDIO_VIDEO_ENABLE, &av) && !(av & RETRO_AV_ENABLE_VIDEO)) ||
		!environ_cb(RETRO_ENVIRONMENT_GET_SAVE_DIRECTORY, &folder) || !folder || !*folder) {
		return;
	}
	const char* name = gamePath;
	for (const char* p = gamePath; *p; p++) {
		name = *p == '/' || *p == '\\' || *p == '#' ? p + 1 : name;
	}
	const char* const dot = strrchr(name, '.');
	char path[4096];
	int const length = snprintf(path, sizeof(path), "%s/%.*s.prn", folder, (int) (dot ? dot - name : (ptrdiff_t) strlen(name)), name);
	FILE* const f = length > 0 && length < (int) sizeof(path) ? fopen(path, "ab") : NULL;
	if (f) {
		fwrite(msx.paper, 1, msx.paperCount, f);
		fclose(f);
	}
}

// --- MIDI

static struct retro_midi_interface midi;
static uint64_t midiFrame, midiLast;  // the clock this frame began at, and that of the last byte sent
static uint16_t midiUsed;             // the channels something has been sent on

// The frame's bytes, for the frontend to play as it's set up to. Not those of frames run ahead, which come again
static void midiSend(void) {
	int av = RETRO_AV_ENABLE_AUDIO;
	bool const heard = !environ_cb(RETRO_ENVIRONMENT_GET_AUDIO_VIDEO_ENABLE, &av) || av & RETRO_AV_ENABLE_AUDIO;
	if (!heard) {
		return;
	}
	if (msx.midiCount && midi.write && midi.output_enabled && midi.output_enabled()) {
		for (unsigned i = 0; i < msx.midiCount; i++) {
			uint64_t const at = midiFrame + (uint64_t) (msx.midi[i].clock > 0 ? msx.midi[i].clock : 0);
			uint64_t const since = at > midiLast ? at - midiLast : 0;
			midi.write(msx.midi[i].byte, since > MSX_CRYSTAL ? 1000000 : (uint32_t) ((double) since * 1000000 / MSX_CRYSTAL));
			midiLast = at > midiLast ? at : midiLast;
			if (msx.midi[i].byte >= 0x80 && msx.midi[i].byte < 0xF0) {
				midiUsed |= (uint16_t) (1u << (msx.midi[i].byte & 15));
			}
		}
		midi.flush();
	}
	midiFrame += (uint64_t) msx.frameClocks;
}

// The notes still on, off: the machine that would end them is gone
static void midiSilence(void) {
	if (midiUsed && midi.write && midi.output_enabled && midi.output_enabled()) {
		for (unsigned n = 0; n < 16; n++) {
			if (midiUsed >> n & 1) {
				midi.write((uint8_t) (0xB0 | n), 0), midi.write(123, 0), midi.write(0, 0);
			}
		}
		midi.flush();
	}
	midiUsed = 0;
}

static void modemBefore(void);
static void modemAfter(void);

void retro_run(void) {
	input_poll_cb();
	bool updated = false;
	if (environ_cb(RETRO_ENVIRONMENT_GET_VARIABLE_UPDATE, &updated) && updated) {
		readOptions();
	}
	readInput();
	if (cheatsOn) {
		cheatsApply();
	}
	bool const pal = msx.pal;
	bool const serial = msxHasSerial(&msx);
	if (serial) {
		modemBefore();
	}
	msxRunFrame(&msx);
	if (serial) {
		modemAfter();
	}
	for (int i = 1; i < FAST_FRAMES && msx.fastTape && msxTapeRuns(&msx); i++) {
		msxRunFrame(&msx);
	}
	if (msx.pal != pal) {
		// A program has changed the MSX2's VDP between 50 and 60 Hz
		struct retro_system_av_info info;
		retro_get_system_av_info(&info);
		environ_cb(RETRO_ENVIRONMENT_SET_SYSTEM_AV_INFO, &info);
	}
	disksFrame(msx.turbo ? msx.t.motors & 0x10 : msx.disk && msx.d.control & 0x80);
	audio_batch_cb(msx.samples, (size_t) msx.soundFrames);
	midiSend();
	print();
	bool const gfx = showsGfx();
	unsigned const width = shownWidth(), height = shownHeight();
	static unsigned lastWidth, lastHeight;
	if (width != lastWidth || height != lastHeight) {
		setGeometry();
		lastWidth = width, lastHeight = height;
	}
	int av = RETRO_AV_ENABLE_VIDEO;
	bool dupe = false;
	if (environ_cb(RETRO_ENVIRONMENT_GET_AUDIO_VIDEO_ENABLE, &av) && !(av & RETRO_AV_ENABLE_VIDEO) &&
		environ_cb(RETRO_ENVIRONMENT_GET_CAN_DUPE, &dupe) && dupe) {
		video_cb(NULL, width, height, width * sizeof(uint16_t));
		return;
	}
	for (unsigned y = 0; y < height; y++) {
		uint16_t* const out = video + y * width;
		if (gfx || msx.msx2) {
			const uint16_t* const in = gfx ? msx.picture9 + y * V9990_WIDTH : msx.picture2 + (y + (unsigned) cropY) * MSX2_WIDTH + 2 * cropX;
			for (unsigned x = 0; oneColor && x < width; x++) {
				out[x] = shades[in[x] & 0x7FFF];
			}
			for (unsigned x = 0; !oneColor && x < width; x++) {
				unsigned const c = in[x], green = c >> 5 & 31;
				out[x] = (uint16_t) ((c >> 10) << 11 | (green << 1 | green >> 4) << 5 | (c & 31));
			}
			continue;
		}
		const uint8_t* const in = msx.picture + (y + (unsigned) cropY) * MSX_WIDTH + cropX;
		for (unsigned x = 0; x < width; x++) {
			out[x] = colors[in[x] & 15];
		}
	}
	if (hasGun() && crosshair && !gfx) {
		drawCrosshair(width, height);
	}
	oskDraw(video, width, width, height);
	video_cb(video, width, height, width * sizeof(uint16_t));
}

// --- Loading

// The BIOSes' usual names, and what each is
enum { BIOS_INTERNATIONAL, BIOS_JAPANESE, BIOS_KINDS, BIOS_PLUS };
static const struct {
	const char* name;
	uint8_t kind;
} biosNames[] = {
	{ "msx.rom", BIOS_INTERNATIONAL }, { "MSX.ROM", BIOS_INTERNATIONAL }, { "msxj.rom", BIOS_JAPANESE }, { "MSXJ.rom", BIOS_JAPANESE },
	{ "MSXJ.ROM", BIOS_JAPANESE },
};

static bool setBios(const uint8_t* bios, size_t size, const uint8_t* logo, size_t logoSize) {
	// (Every MSX BIOS starts with DI, which keeps a file of another kind out)
	return size >= 0x8000 && bios[0] == 0xF3 && msxSetBios(&msx, bios, size, logo, logoSize);
}

// Which part of an MSX2's slot 3 has its RAM
static uint8_t ramPart(void) {
	const char* const part = optionValue(environ_cb, "arq_msx_ram_part");
	return (uint8_t) (part && strcmp(part, "auto") ? atoi(part) : msxRamPartFor(gameOnDisk ? firstDisk : 0));
}

// An MSX2's BIOS and its sub-ROM: from the pairs' usual names
static bool loadBios2(int kind) {
	static const struct {
		const char* bios;
		const char* sub;
		uint8_t kind;
	} pairs[] = {
		{ "MSX2P.ROM", "MSX2PEXT.ROM", BIOS_PLUS }, { "MSX2P.rom", "MSX2PEXT.rom", BIOS_PLUS }, { "msx2p.rom", "msx2pext.rom", BIOS_PLUS },
		{ "MSX2.ROM", "MSX2EXT.ROM", BIOS_INTERNATIONAL }, { "msx2.rom", "msx2ext.rom", BIOS_INTERNATIONAL },
		{ "MSX2J.rom", "MSX2JEXT.rom", BIOS_JAPANESE }, { "MSX2J.ROM", "MSX2JEXT.ROM", BIOS_JAPANESE },
		{ "msx2j.rom", "msx2jext.rom", BIOS_JAPANESE },
	};
	for (size_t i = 0; i < sizeof(pairs) / sizeof(*pairs); i++) {
		if (pairs[i].kind != kind) {
			continue;
		}
		size_t size = 0, subSize = 0;
		uint8_t* const bios = arqSystemFile(environ_cb, pairs[i].bios, &size);
		uint8_t* const sub = bios ? arqSystemFile(environ_cb, pairs[i].sub, &subSize) : NULL;
		bool const good = bios && sub && bios[0] == 0xF3 && msx2SetBios(&msx, bios, size, sub, subSize);
		free(bios), free(sub);
		if (good) {
			msx.ramPart = kind == BIOS_PLUS ? 0 : ramPart();
			return true;
		}
	}
	return false;
}

static bool loadBios(int kind) {
	for (size_t i = 0; i < sizeof(biosNames) / sizeof(*biosNames); i++) {
		if (biosNames[i].kind != kind) {
			continue;
		}
		size_t size = 0;
		uint8_t* const bios = arqSystemFile(environ_cb, biosNames[i].name, &size);
		bool const good = bios && setBios(bios, size, NULL, 0);
		free(bios);
		if (good) {
			return true;
		}
	}
	// In MAME's zip
	const char* directory = NULL;
	if (environ_cb(RETRO_ENVIRONMENT_GET_SYSTEM_DIRECTORY, &directory) && directory) {
		char inner[4096];
		snprintf(inner, sizeof(inner), "%s/msx.zip#%s", directory, kind == BIOS_JAPANESE ? "msxj.rom" : "msx.rom");
		void* data = NULL;
		int64_t length = 0;
		bool const good = file_archive_compressed_read(inner, &data, NULL, &length) && data && length > 0 &&
			setBios(data, (size_t) length, NULL, 0);
		free(data);
		return good;
	}
	return false;
}

// The turbo R: Panasonic's FS-A1GT's firmware whole, or its ROMs under their usual names, put where that has them
static bool loadTurbo(void) {
	static const char* const names[] = { "fs-a1gt_firmware.rom", "openmsx/fs-a1gt_firmware.rom", "a1gtfirm.rom" };
	for (size_t i = 0; i < sizeof(names) / sizeof(*names); i++) {
		size_t size = 0;
		uint8_t* const rom = arqSystemFile(environ_cb, names[i], &size);
		bool const good = rom && msxSetTurbo(&msx, rom, size);
		free(rom);
		if (good) {
			return true;
		}
	}
	static const struct {
		const char* names[2];
		uint32_t at, size;
		bool needed;
	} parts[] = {
		{ { "MSXTR.ROM", "msxtr.rom" }, 0x50000, 0x8000, true }, { { "MSXTREXT.ROM", "msxtrext.rom" }, 0x70000, 0x4000, true },
		{ { "MSXTRMUS.ROM", "msxtrmus.rom" }, 0x7C000, 0x4000, true }, { { "MSXDOS23.ROM", "msxdos23.rom" }, 0x60000, 0x10000, true },
		{ { "MSXTROPT.ROM", "msxtropt.rom" }, 0x48000, 0x4000, false }, { { "MSXKANJI.ROM", "MSXKANJI.rom" }, 0x74000, 0x8000, false },
	};
	uint8_t* const firmware = malloc(0x80000);
	bool good = firmware != NULL;
	if (good) {
		memset(firmware, 0xFF, 0x80000);
	}
	for (size_t i = 0; good && i < sizeof(parts) / sizeof(*parts); i++) {
		bool found = false;
		for (int n = 0; n < 2 && !found; n++) {
			size_t size = 0;
			uint8_t* const rom = arqSystemFile(environ_cb, parts[i].names[n], &size);
			if (rom && size == parts[i].size) {
				memcpy(firmware + parts[i].at, rom, size);
				found = true;
			}
			free(rom);
		}
		good = found || !parts[i].needed;
	}
	good = good && msxSetTurbo(&msx, firmware, 0x80000);
	free(firmware);
	return good;
}

// The Kanji ROM, which Japanese machines from the MSX2 on have
static void loadKanji(void) {
	static uint8_t kanji[0x40000];
	static const char* const names[] = { "fs-a1gt_kanjifont.rom", "openmsx/fs-a1gt_kanjifont.rom", "KANJI.ROM", "KANJI.rom", "kanji.rom" };
	msx.kanji = NULL, msx.kanjiSize = 0;
	for (size_t i = 0; i < sizeof(names) / sizeof(*names) && msx.kanjiSize < sizeof(kanji); i++) {
		size_t size = 0;
		uint8_t* const rom = arqSystemFile(environ_cb, names[i], &size);
		if (rom && (size == 0x20000 || size == sizeof(kanji)) && size > msx.kanjiSize) {
			memcpy(kanji, rom, size);
			msx.kanji = kanji, msx.kanjiSize = size;
		}
		free(rom);
	}
}

// Moonsound's ROM: Yamaha's YRW801, 2 MB
static void loadMoonRom(void) {
	static uint8_t* kept;
	static const char* const names[] = { "MOONSOUND.rom", "MOONSOUND.ROM", "moonsound.rom", "yrw801.rom", "YRW801.ROM" };
	for (size_t i = 0; msx.moon && !kept && i < sizeof(names) / sizeof(*names); i++) {
		size_t size = 0;
		uint8_t* const rom = arqSystemFile(environ_cb, names[i], &size);
		if (rom && size == MSX_MOON_ROM) {
			kept = rom;
		} else {
			free(rom);
		}
	}
	msx.moonRom = kept;
}

// And an MSX2+'s BASIC for them
static void loadKanjiBasic(void) {
	static const char* const names[] = { "MSXKANJI.ROM", "MSXKANJI.rom", "msxkanji.rom" };
	bool good = false;
	for (size_t i = 0; i < sizeof(names) / sizeof(*names) && !good; i++) {
		size_t size = 0;
		uint8_t* const rom = arqSystemFile(environ_cb, names[i], &size);
		good = rom && msxSetKanjiBasic(&msx, rom, size);
		free(rom);
	}
}


static bool ownDrive;  // the drive has our own ROM

// The floppy drive, by its interface's ROM under its usual names
static bool loadDiskRom(void) {
	static const char* const names[] = { "PHILIPSDISK.ROM", "PHILIPSDISK.rom", "philipsdisk.rom", "DISK.ROM", "DISK.rom", "disk.rom",
		"NATIONALDISK.ROM", "NATIONALDISK.rom", "nationaldisk.rom", "MICROSOLDISK.ROM", "MICROSOLDISK.rom", "microsoldisk.rom",
		"PANASONICDISK.ROM", "PANASONICDISK.rom", "panasonicdisk.rom" };
	// Panasonic's is last, and Microsol's before it, or either first for the disks that need it
	size_t const count = sizeof(names) / sizeof(*names), first = msxWantsPanasonic(firstDisk) ? count - 3 : msxWantsMicrosol(firstDisk) ? count - 6 : 0;
	for (size_t i = 0; i < count; i++) {
		size_t size = 0;
		uint8_t* const rom = arqSystemFile(environ_cb, names[(first + i) % count], &size);
		bool const good = rom && msxSetDiskRom(&msx, rom, size);
		free(rom);
		if (good) {
			ownDrive = false;
			return true;
		}
	}
	ownDrive = true;
	return msxSetOpenDiskRom(&msx);
}

// MSX-MUSIC, by a machine's ROM for it, or our own
static void loadMusicRom(void) {
	static const char* const names[] = { "MSX2PMUS.ROM", "MSX2PMUS.rom", "msx2pmus.rom" };
	for (size_t i = 0; i < sizeof(names) / sizeof(*names); i++) {
		size_t size = 0;
		uint8_t* const rom = arqSystemFile(environ_cb, names[i], &size);
		bool const good = rom && msxSetMusicRom(&msx, rom, size);
		free(rom);
		if (good) {
			return;
		}
	}
	msxSetMusicRom(&msx, NULL, 0);
}

// Whether an MSX is to have its RAM in slot 2, for a game on tape, or one on disk or a cartridge that's known to need it
static bool wantsSlot2(void) {
	if (gameOnDisk) {
		return msxWantsSlot2(firstDisk);
	}
	if (!gameOnTape) {
		return msxWantsSlot2(msx.cart[0].crc);
	}
	const char* const ram = optionValue(environ_cb, "arq_msx_ram_slot");
	return ram && !strcmp(ram, "slot2") ? true : ram && !strcmp(ram, "slot3") ? false : msxWantsSlot2(tapesCrc());
}

// The FM-PAC in slot 2, if it's asked for and its ROM is there
static void insertFmPac(void) {
	static const char* const names[] = { "FMPAC.ROM", "FMPAC.rom", "fmpac.rom" };
	if (!optionIs(environ_cb, "arq_msx_music", "fmpac") || msx.cart[1].type != CART_NONE || msxHasFmPac(&msx) || wantsSlot2()) {
		return;
	}
	for (size_t i = 0; i < sizeof(names) / sizeof(*names); i++) {
		size_t size = 0;
		uint8_t* const rom = arqSystemFile(environ_cb, names[i], &size);
		bool const good = rom && msxInsert(&msx, 1, rom, size, CART_NONE) && msx.cart[1].type == CART_FMPAC;
		free(rom);
		if (good) {
			return;
		}
		cartUnload(&msx.cart[1]);
	}
	if (logger) {
		logger(RETRO_LOG_WARN, "arqMSX: no FMPAC.ROM in the system folder, so MSX-MUSIC is the computer's own\n");
	}
}

// Yamaha's FM unit in a slot that's free, or out of it. An SFG-05's ROM has more, and of those the one for the sound chip
// that's emulated comes first
static void insertUnit(bool in) {
	static const char* const names[] = { "sfg05a.rom", "SFG05A.ROM", "msx_cart_sfg05.zip#sfg05a.rom", "SFG05.ROM", "sfg05.rom", "SFG01.ROM", "sfg01.rom",
		"msx_cart_sfg01.zip#sfg01.rom" };  // (the zips are MAME's)
	if (msxHasUnit(&msx)) {
		if (!in) {
			cartUnload(&msx.cart[msx.cart[1].type == CART_UNIT]);
		}
		return;
	}
	const char* folder = NULL;
	(void) environ_cb(RETRO_ENVIRONMENT_GET_SYSTEM_DIRECTORY, &folder);
	int const slot = msx.cart[1].type == CART_NONE && (!msx.disk || msx.msx2) ? 1 : msx.cart[0].type == CART_NONE ? 0 : -1;
	for (size_t i = 0; in && slot >= 0 && i < sizeof(names) / sizeof(*names); i++) {
		size_t size = 0;
		void* rom = NULL;
		int64_t length = 0;
		char inner[4096];
		snprintf(inner, sizeof(inner), "%s/%s", folder ? folder : "", names[i]);
		if (!strchr(names[i], '#')) {
			rom = arqSystemFile(environ_cb, names[i], &size);
		} else if (folder && file_archive_compressed_read(inner, &rom, NULL, &length) && length > 0) {
			size = (size_t) length;
		}
		bool const good = rom && msxInsert(&msx, slot, rom, size, CART_NONE) && msx.cart[slot].type == CART_UNIT;
		free(rom);
		if (good) {
			return;
		}
		cartUnload(&msx.cart[slot]);
	}
	if (in && logger) {
		logger(RETRO_LOG_WARN, slot < 0 ? "arqMSX: no slot is free for Yamaha's FM unit\n" : "arqMSX: no SFG05.ROM or SFG01.ROM in the system folder, so there's no FM unit\n");
	}
}

// The RS-232C interface, the same way
static void insertSerial(bool in) {
	static const char* const names[] = { "RS232.ROM", "rs232.rom" };
	if (msxHasSerial(&msx)) {
		if (!in) {
			cartUnload(&msx.cart[msx.cart[1].type == CART_SERIAL]);
			modemReset();
		}
		return;
	}
	modemReset();
	int const slot = msx.cart[1].type == CART_NONE && (!msx.disk || msx.msx2) ? 1 : msx.cart[0].type == CART_NONE ? 0 : -1;
	for (size_t i = 0; in && slot >= 0 && i < sizeof(names) / sizeof(*names); i++) {
		size_t size = 0;
		uint8_t* const rom = arqSystemFile(environ_cb, names[i], &size);
		// (Some copies have a little after its 16 KB)
		size = size > 0x4000 && size < 0x5000 ? 0x4000 : size;
		bool const good = rom && size > 2 && rom[0] == 'A' && rom[1] == 'B' && msxInsert(&msx, slot, rom, size, CART_SERIAL);
		free(rom);
		if (good) {
			return;
		}
		cartUnload(&msx.cart[slot]);
	}
	if (in && logger) {
		logger(RETRO_LOG_WARN, slot < 0 ? "arqMSX: no slot is free for the RS-232C interface\n" : "arqMSX: no RS232.ROM in the system folder, so there's no modem\n");
	}
}

// The modem's bytes for this frame, before it, and the ones it sent, after
static void modemBefore(void) {
	msx.serialInCount += (unsigned) modemReceive(msx.serialIn + msx.serialInCount, MSX_SERIAL - msx.serialInCount);
	msx.serialCarrier = modemCarrier();
}

static void modemAfter(void) {
	for (unsigned i = 0; i < msx.serialOutCount; i++) {
		modemSend(msx.serialOut[i]);
	}
	modemFrame(msxFps(msx.pal), msxSerialReady(&msx));
}

// The slot whose cartridge has a battery: the game's, else the FM-PAC's
static int savingSlot(void) {
	return msx.cart[0].sramSize ? 0 : 1;
}

static void insertDisk(struct ArqDisk* disk, unsigned side) {
	(void) side;
	msxSetDisk(&msx, disk, false);
}

// 720 KB as MSX-DOS formats it, with nothing on it: a program or BASIC finds an empty disk
static uint8_t* blankDisk(size_t* size) {
	static const uint8_t boot[] = { 0xEB, 0xFE, 0x90, 'a', 'r', 'q', 'M', 'S', 'X', ' ', ' ', 0, 2, 2, 1, 0, 2, 112, 0, 0xA0, 5, 0xF9, 3, 0, 9, 0, 2, 0,
		0, 0, 0xC9, 0, 'V', 'O', 'L', '_', 'I', 'D', 0, 'a', 'r', 'q', 'M' };  // (what MSX-DOS 2 knows its own disks by)
	static const uint8_t table[] = { 0xF9, 0xFF, 0xFF };
	*size = 1440 * 512;
	uint8_t* const disk = calloc(1, *size);
	if (disk) {
		memcpy(disk, boot, sizeof(boot));
		memcpy(disk + 512, table, sizeof(table));
		memcpy(disk + 4 * 512, table, sizeof(table));
		memset(disk + 14 * 512, 0xE5, *size - 14 * 512);
	}
	return disk;
}

static bool nameHas(const char* path, const char* const* words) {
	const char* const slash = path ? strrchr(path, '/') : NULL;
	const char* const name = slash ? slash + 1 : path ? path : "";
	for (; *words; words++) {
		if (strstr(name, *words)) {
			return true;
		}
	}
	return false;
}

// The game's names for where it was sold (No-Intro's, in brackets)
static bool japanese(const char* path) {
	static const char* const words[] = { "Japan", "Korea", "Asia", "(JP)", "(KR)", NULL };
	return nameHas(path, words);
}

static bool european(const char* path) {
	static const char* const words[] = { "(Europe", ", Europe", "(Spain", "(France", "(Germany", "(Italy", "(UK", "(United Kingdom",
		"(Netherlands", "(Sweden", "(Finland", "(Denmark", "(Portugal", "(Belgium", NULL };
	return !japanese(path) && nameHas(path, words);
}


// The name of the folder a file is in and its own, in small letters
static void splitLower(const char* path, char* folder, size_t folderSize, char* name, size_t nameSize) {
	size_t start = 0, up = 0;  // of the name, of the folder's
	size_t const length = path ? strlen(path) : 0;
	for (size_t i = 0; i < length; i++) {
		if (path[i] == '/' || path[i] == '\\') {
			up = start, start = i + 1;
		}
	}
	size_t n = 0;
	for (size_t i = up; i + 1 < start && n + 1 < folderSize; i++) {
		folder[n++] = (char) tolower((unsigned char) path[i]);
	}
	folder[n] = 0;
	if (nameSize) {
		n = 0;
		for (size_t i = start; i < length && n + 1 < nameSize; i++) {
			name[n++] = (char) tolower((unsigned char) path[i]);
		}
		name[n] = 0;
	}
}

// Whether a cartridge is one for an MSX2: by the table, else by its folder's or its own name, or by its program. An
// MSX2 runs an MSX's games and an MSX hardly any of an MSX2's, so one with banks that nothing tells goes on an MSX2,
// but from a folder of the first MSX's.
static bool cartForMsx2(const char* path) {
	const struct Cart* const c = &msx.cart[0];
	if (gameOnDisk || gameOnTape || !c->rom || c->known || c->msx2) {
		return c->msx2;
	}
	char folder[256], name[1024];
	splitLower(path, folder, sizeof(folder), name, sizeof(name));
	return strstr(folder, "msx2") || strstr(name, "msx2") ? true : c->type != CART_PLAIN && !strstr(folder, "msx1");
}

// Whether the game is in a folder for a later machine's games (msxturbor, "MSX turbo R"; msx2+, msx2plus): those that
// run on an MSX2 as well are few, and a translation isn't in any table
static bool folderIsTurbo(const char* path) {
	char folder[256];
	splitLower(path, folder, sizeof(folder), NULL, 0);
	return strstr(folder, "msx") && (strstr(folder, "turbo") || strstr(folder, "msxtr"));
}

static bool folderIsPlus(const char* path) {
	char folder[256];
	splitLower(path, folder, sizeof(folder), NULL, 0);
	return strstr(folder, "msx2+") || strstr(folder, "msx2plus") || strstr(folder, "msx2p");
}

// Every machine setting that applies on Restart
// An Arabic MSX's two ROMs, Sakhr's
static bool loadArabic(bool msx2) {
	static const char* const pairs[][2] = { { "MSXAR.ROM", "ARAB1.ROM" }, { "msxar.rom", "arab1.rom" },
		{ "ax150bios.rom", "ax150arab.rom" }, { "ax170bios.rom", "ax170arab.rom" }, { "MSX2AR.ROM", "ARABIC.rom" } };
	if (msx.cart[1].type != CART_NONE && msx.cart[1].type != CART_SOUND) {
		return false;  // its slot is taken
	}
	size_t const count = sizeof(pairs) / sizeof(*pairs);
	for (size_t n = 0; n < count; n++) {
		size_t const i = msx2 ? count - 1 - n : n;  // (the last is an MSX2's, whose ROM isn't the same)
		size_t size = 0, ownSize = 0;
		uint8_t* const bios = arqSystemFile(environ_cb, pairs[i][0], &size);
		uint8_t* const own = bios ? arqSystemFile(environ_cb, pairs[i][1], &ownSize) : NULL;
		msx.arabic = own && ownSize == 0x8000 && (msx2 || setBios(bios, size, NULL, 0)) && msxInsert(&msx, 1, own, ownSize, CART_PLAIN);
		free(bios), free(own);
		if (msx.arabic) {
			return true;
		}
	}
	cartUnload(&msx.cart[1]);
	return false;
}

static bool wantsUnit(void) {
	const char* const unit = optionValue(environ_cb, "arq_msx_fm_unit");
	return unit && !strcmp(unit, "enabled") ? true : unit && !strcmp(unit, "disabled") ? false :
		msxWantsUnit(gameOnDisk ? firstDisk : gameOnTape ? 0 : msx.cart[0].crc);
}

static void setBiosFor(const char* path, bool own) {
	if (msx.arabic) {
		cartUnload(&msx.cart[1]);
		msx.arabic = false;
	}
	const char* const region = optionValue(environ_cb, "arq_msx_region");
	const char* const ctrl = optionValue(environ_cb, "arq_msx_ctrl");
	bool const hold = ctrl && !strcmp(ctrl, "enabled") ? true : ctrl && !strcmp(ctrl, "disabled") ? false : msxWantsCtrl(firstDisk);
	msx.holdCtrl = gameOnDisk && hold ? MSX_CTRL_FRAMES : 0;
	msx.pal = region && !strcmp(region, "pal") ? true : region && !strcmp(region, "ntsc") ? false : european(path);
	const char* const model = optionValue(environ_cb, "arq_msx_model");
	const char* const dot = path ? strrchr(path, '.') : NULL;
	bool const automatic = !model || !strcmp(model, "auto");
	bool const plus = model && !strcmp(model, "msx2plus") ? true : automatic && !gameOnTape && (folderIsPlus(path) || (gameOnDisk && msxWantsPlus(firstDisk)));
	bool const open = own || optionIs(environ_cb, "arq_msx_bios", "open");
	bool const known = automatic && !gameOnTape && (folderIsTurbo(path) || (gameOnDisk && msxWantsTurbo(firstDisk)));
	bool const msx2 = plus || (model && (!strcmp(model, "msx2") || !strcmp(model, "turbor"))) ? true : model && !strcmp(model, "msx") ? false :
		(gameOnDisk && !msxDiskWantsMsx(firstDisk)) || (gameOnTape && msxTapeWantsMsx2(tapesCrc())) || cartForMsx2(path) || (!gameOnDisk && !gameOnTape && msxCartSetWantsMsx2(msx.cart[0].crc)) || msxWantsAudio(msx.cart[0].crc) ||
		(!gameOnDisk && !gameOnTape && msx.cart[0].usesDisk && !optionIs(environ_cb, "arq_msx_drive", "disabled") && wantsUnit()) ||  // (an MSX has no slot for a drive and the FM unit)
		(dot && !strcasecmp(dot, ".mx2"));
	// The MSX2's clock starts at the player's, or for the debugger where every run has it
#ifdef MSX_DEBUG
	time_t const now = debugTime();
#else
	time_t const now = time(NULL);
#endif
	const struct tm* const t = localtime(&now);
	if (t) {
		int const date[7] = { t->tm_year + 1900, t->tm_mon + 1, t->tm_mday, t->tm_wday, t->tm_hour, t->tm_min, t->tm_sec > 59 ? 59 : t->tm_sec };
		memcpy(msx.date, date, sizeof(date));
	}
	if (known || (model && !strcmp(model, "turbor") && !gameOnTape)) {
		bool real = !open && loadTurbo();
		if (!real) {
			loadKanjiBasic();
			if (logger && !open) {
				logger(RETRO_LOG_INFO, "arqMSX: a turbo R's ROMs aren't in the system folder (fs-a1gt_firmware.rom): arqMSX's own instead\n");
			}
		}
		if (real || msxSetOpenTurbo(&msx)) {
			msx.music = !optionIs(environ_cb, "arq_msx_music", "disabled");
			loadKanji();
			return;
		}
	}
	loadMusicRom();
	msx.music = !optionIs(environ_cb, "arq_msx_music", "disabled");
	const char* const bios = optionValue(environ_cb, "arq_msx_bios");
	bool const arabic = bios && !strcmp(bios, "arabic"), wanted = !gameOnDisk && !gameOnTape && msxWantsArabic(msx.cart[0].crc);
	if (!msx2 && !gameOnDisk && (arabic || ((!bios || !strcmp(bios, "auto")) && wanted)) && loadArabic(false)) {
		return;
	}
	bool const fromJapan = bios && !strcmp(bios, "japanese") ? true : bios && !strcmp(bios, "international") ? false :
		(japanese(path) && !(gameOnDisk && msxWantsInternational(firstDisk))) || (!gameOnDisk && !gameOnTape && msxWantsJapanese(msx.cart[0].crc));
	int const first = fromJapan ? BIOS_JAPANESE : BIOS_INTERNATIONAL;
	bool (*const load)(int) = msx2 ? loadBios2 : loadBios;
	if (msx2) {
		loadKanji();
	}
	// An Arabic MSX2 has the same ROM beside an MSX2's. Without one, there's the open one
	if ((wanted || (arabic && !gameOnDisk)) && (open || !msx2 || !loadArabic(true)) && msxSetOpenArabic(&msx) && !open && logger) {
		logger(RETRO_LOG_INFO, "arqMSX: an Arabic MSX's ROMs aren't in the system folder (MSXAR.ROM and ARAB1.ROM): arqMSX's own instead\n");
	}
	if (plus && !open && loadBios2(BIOS_PLUS)) {
		msx.plus = true;
		loadKanjiBasic();
		return;
	}
	if (!open && (load(first) || load(!first))) {
		return;
	}
	// (A tape can't do without BASIC: an MSX's then, if that's what there is)
	if (!open && msx2 && gameOnTape && (loadBios(first) || loadBios(!first))) {
		return;
	}
	if (msx2) {
		msx.ramPart = plus ? 0 : ramPart();
		msx2SetOpenBios(&msx, fromJapan || (plus && !(bios && !strcmp(bios, "international"))), plus);
		if (plus) {
			loadKanjiBasic();
			if (!msx.hasKanjiBasic) {
				msxSetOpenKanjiBasic(&msx);
			}
		}
	} else {
		msxSetOpenBios(&msx, fromJapan);
	}
}

static void setMachine(const char* path) {
	bool const drive = msx.disk && !msx.turbo;
	setBiosFor(path, false);
	if (!drive && !msx.disk && disksCount()) {
		loadDiskRom();  // (the turbo R's own went with it)
	}
	if (msx.disk && msx.open) {
		msxSetOpenDiskRom(&msx);  // (the others go on in a real BIOS's BASIC)
	} else if (msx.disk && ownDrive && !msx.turbo) {
		if (logger) {
			logger(RETRO_LOG_INFO, "arqMSX: a floppy drive's ROM isn't in the system folder (PHILIPSDISK.ROM or DISK.ROM): arqMSX's own, and its own BIOS with it\n");
		}
		setBiosFor(path, true);  // (ours goes on in our own BIOS's BASIC)
	}
	if (!gameOnDisk && msx.disk && !msx.msx2 && msx.cart[1].type != CART_NONE && msx.cart[1].type != CART_SOUND) {
		// An MSX has two slots: the drive's interface would be in the second cartridge's
		msxSetDiskRom(&msx, NULL, 0);
	}
	msx.ramInSlot2 = wantsSlot2();
	msx.startTape = !optionIs(environ_cb, "arq_msx_autostart", "disabled");
	const char* const audio = optionValue(environ_cb, "arq_msx_audio");
	msx.audio = audio && !strcmp(audio, "enabled") ? true : audio && !strcmp(audio, "disabled") ? false : msxWantsAudio(gameOnDisk ? firstDisk : msx.cart[0].crc);
	const char* const moon = optionValue(environ_cb, "arq_msx_moonsound");
	msx.moon = moon && !strcmp(moon, "enabled") ? true : moon && !strcmp(moon, "disabled") ? false : gameOnDisk && msxWantsMoon(firstDisk);
	loadMoonRom();
	const char* const gfx = optionValue(environ_cb, "arq_msx_graphics9000");
	msx.gfx = gfx && !strcmp(gfx, "enabled") ? true : gfx && !strcmp(gfx, "disabled") ? false : msxWantsGfx(gameOnDisk ? firstDisk : msx.cart[0].crc);
	const char* const sound = optionValue(environ_cb, "arq_msx_sound_cartridge");
	bool const in = sound && !strcmp(sound, "enabled") ? true : sound && !strcmp(sound, "disabled") ? false : gameOnDisk && msxWantsSoundCart(firstDisk);
	msxSoundCart(&msx, !in || (!gameOnDisk && msx.cart[1].type != CART_NONE && msx.cart[1].type != CART_SOUND) ? -1 : gameOnDisk || gameOnTape ? 0 : 1);
	insertUnit(wantsUnit());
	insertSerial(optionIs(environ_cb, "arq_msx_modem", "enabled"));
}

// The game, from memory, a file or the first cartridge in an archive
static uint8_t* readGame(const struct retro_game_info* game, size_t* size) {
	if (game->path && path_is_compressed_file(game->path) && !strchr(game->path, '#')) {
		struct string_list* const games = file_archive_get_file_list(game->path, CARTRIDGES);
		void* data = NULL;
		int64_t length = 0;
		if (games && games->size) {
			char inner[4096 + 256];
			snprintf(inner, sizeof(inner), "%s#%s", game->path, games->elems[0].data);
			if (!file_archive_compressed_read(inner, &data, NULL, &length) || length <= 0) {
				free(data);
				data = NULL;
			}
		}
		string_list_free(games);
		*size = data ? (size_t) length : 0;
		return data;
	}
	if (game->data && game->size) {
		uint8_t* const copy = malloc(game->size);
		if (copy) {
			memcpy(copy, game->data, game->size);
			*size = game->size;
		}
		return copy;
	}
	return game->path ? arqReadFile(game->path, size) : NULL;
}

// arqMSX 1.0's blank disk, and its copies with a folder's files, had no number for MSX-DOS 2 in their first sector. What
// was written on those, kept in a file or in a save state, goes by the image's CRC-32, so it's taken by that one too.
enum { DISK_NUMBER = 0x20, DISK_NUMBER_SIZE = 11 };
static struct { const struct ArqDisk* disk; uint32_t crc; } olderDisks[DISKS_MOST];

static struct ArqDisk* openDisk(const uint8_t* data, size_t size, const char* name) {
	(void) name;
	struct ArqDisk* const disk = arqDiskOpen(data, size);
	if (!disk || size < 512 || memcmp(data + 3, "arqMSX", 6) || memcmp(data + DISK_NUMBER, "VOL_ID", 6)) {
		return disk;
	}
	uint8_t* const older = malloc(size);
	for (unsigned i = 0; older && i < DISKS_MOST; i++) {
		if (!olderDisks[i].disk) {
			memcpy(older, data, size);
			memset(older + DISK_NUMBER, 0, DISK_NUMBER_SIZE);
			olderDisks[i].disk = disk;
			olderDisks[i].crc = arqCrc32(older, size);
			break;
		}
	}
	free(older);
	return disk;
}

static void closeDisk(struct ArqDisk* disk) {
	for (unsigned i = 0; disk && i < DISKS_MOST; i++) {
		if (olderDisks[i].disk == disk) {
			olderDisks[i].disk = NULL;
		}
	}
	arqDiskClose(disk);
}

static bool loadDiskChanges(struct ArqDisk* disk, const uint8_t* in, size_t size) {
	for (unsigned i = 0; size >= 12 && i < DISKS_MOST; i++) {
		uint32_t const crc = in[8] | (uint32_t) in[9] << 8 | (uint32_t) in[10] << 16 | (uint32_t) in[11] << 24;
		if (olderDisks[i].disk == disk && olderDisks[i].crc == crc) {
			uint8_t* const now = malloc(size);
			if (!now) {
				return false;
			}
			memcpy(now, in, size);
			for (int b = 0; b < 4; b++) {
				now[8 + b] = (uint8_t) (arqDiskCrc(disk) >> 8 * b);
			}
			bool const good = arqDiskChangesLoad(disk, now, size);
			free(now);
			return good;
		}
	}
	return arqDiskChangesLoad(disk, in, size);
}

static const struct DisksKind diskKind = { openDisk, closeDisk, arqDiskChanged, arqDiskChangesSize, arqDiskChangesMost, arqDiskChangesSave,
	loadDiskChanges };

// Opens the game's disks, or a blank one for a cartridge
static bool openDisks(const struct retro_game_info* game, const char* extensions, bool blankAlone) {
	size_t size = 0;
	uint8_t* const blank = blankDisk(&size);
	struct DisksGame const how = { .extensions = extensions, .cylinders = MSX_CYLINDERS, .heads = 2, .insert = insertDisk,
		.blank = blank, .blankSize = size, .blankAlone = blankAlone, .kind = &diskKind, .folders = true };
	bool const good = blank && disksOpen(environ_cb, logger, game, &how);
	free(blank);
	return good;
}

static void insertTape(struct ArqTape* tape) {
	msxSetTape(&msx, tape);
}

// Whether a file that says it's a cartridge is really a disk's image: just its size, and with its boot sector
static bool diskInside(const uint8_t* data, size_t size) {
	if (size != 737280 && size != 368640) {
		return false;
	}
	// (A game's later disks can have an empty first sector: no board has a ROM of that size)
	return (data[0x15] >= 0xF8 && (data[0] == 0xEB || data[0] == 0xE9) && !data[0x0B] && data[0x0C] == 2) || data[0] != 'A' || data[1] != 'B';
}

// Whether a file is one of these kinds, or an archive with one in it
static bool kindInside(const char* path, const char* extensions) {
	if (!path_is_compressed_file(path) || strchr(path, '#')) {
		return !arqHasExtension(path, "m3u") && disksIs(path, extensions);
	}
	struct string_list* const games = file_archive_get_file_list(path, extensions);
	bool const found = games && games->size;
	string_list_free(games);
	return found;
}

// An .m3u of cartridges: the game, one for the second slot, and the disk they come with (the first after them, if it
// names one: that's the last of the three). How many of the two cartridges it names
static unsigned cartPlaylist(const char* path, char files[3][4096]) {
	size_t size = 0;
	char* const text = path && arqHasExtension(path, "m3u") ? (char*) arqReadFile(path, &size) : NULL;
	unsigned count = 0;
	files[2][0] = 0;
	for (char* line = text; line && *line;) {
		size_t const n = strcspn(line, "\r\n");
		char* const next = line + n + (line[n] != 0);
		line[n] = 0;
		line += !strncmp(line, "\xEF\xBB\xBF", 3) ? 3 : 0;
		line[strcspn(line, "|")] = 0;
		if (*line && *line != '#') {
			size_t const folder = path_is_absolute(line) ? 0 : (size_t) (path_basename(path) - path);
			char file[4096];
			int const length = snprintf(file, sizeof(file), "%.*s%s", (int) folder, path, line);
			bool const good = length > 0 && length < (int) sizeof(file);
			bool const cart = good && count < 2 && kindInside(file, CARTRIDGES);
			if (cart || (good && kindInside(file, DISKS))) {
				memcpy(files[cart ? count : 2], file, (size_t) length + 1);
			}
			if (!cart) {
				break;
			}
			count++;
		}
		line = next;
	}
	free(text);
	return count;
}

// The playlist's second cartridge, which the game may look for
static void insertSecond(const char* path) {
	struct retro_game_info const second = { .path = path };
	size_t size = 0;
	uint8_t* const rom = readGame(&second, &size);
	if (!rom || !msxInsert(&msx, 1, rom, size, CART_NONE)) {
		cartUnload(&msx.cart[1]);
		if (logger) {
			logger(RETRO_LOG_WARN, "arqMSX: the second cartridge, %s, can't be used\n", path);
		}
	} else if (logger) {
		logger(RETRO_LOG_INFO, "arqMSX: %08X, %s, in the second slot\n", msx.cart[1].crc, cartTypeName(msx.cart[1].type));
	}
	free(rom);
}

// --- A hard disk's image: an .hdd, or a .dsk larger than any floppy. It's read as it's needed.

static FILE* hardFile;
static uint8_t* hardData;  // (one from an archive)
static uint32_t hardSectors;

static bool hardRead(uint32_t sector, uint8_t* to) {
	if (hardData) {
		memcpy(to, hardData + (size_t) sector * 512, 512);
		return true;
	}
	return hardFile && !fseeko(hardFile, (off_t) sector * 512, SEEK_SET) && fread(to, 1, 512, hardFile) == 512;
}

static void hardClose(void) {
	if (hardFile) {
		fclose(hardFile);
	}
	free(hardData);
	hardFile = NULL, hardData = NULL, hardSectors = 0;
}

static bool hardOpen(const struct retro_game_info* game) {
	enum { FLOPPY_MOST = 3 << 20 };
	hardClose();
	if (!game->path || (!arqHasExtension(game->path, "hdd") && !arqHasExtension(game->path, "dsk"))) {
		return false;
	}
	off_t size = 0;
	hardFile = strchr(game->path, '#') ? NULL : fopen(game->path, "rb");
	hardFile = hardFile || strchr(game->path, '#') ? hardFile : arqVfsOpen(game->path);
	if (hardFile) {
		size = fseeko(hardFile, 0, SEEK_END) ? 0 : ftello(hardFile);
	} else if (game->data && (hardData = malloc(game->size))) {
		memcpy(hardData, game->data, game->size);
		size = (off_t) game->size;
	}
	hardSectors = size / 512 > 0x0FFFFFFF ? 0x0FFFFFFF : (uint32_t) (size / 512);
	if (!hardSectors || (size <= FLOPPY_MOST && !arqHasExtension(game->path, "hdd"))) {
		hardClose();
		return false;
	}
	return true;
}

// The cartridge's ROM
static uint8_t* hardRom(size_t* size) {
	static const char* const names[] = { "SUNRISEIDE.ROM", "SUNRISEIDE.rom", "sunriseide.rom" };
	for (size_t i = 0; i < sizeof(names) / sizeof(*names); i++) {
		uint8_t* const rom = arqSystemFile(environ_cb, names[i], size);
		if (rom && rom[0] == 'A' && rom[1] == 'B') {
			return rom;
		}
		free(rom);
	}
	return NULL;
}

bool retro_load_game(const struct retro_game_info* game) {
	if (!game) {
		return false;
	}
	enum retro_pixel_format format = RETRO_PIXEL_FORMAT_RGB565;
	if (!environ_cb(RETRO_ENVIRONMENT_SET_PIXEL_FORMAT, &format)) {
		return false;
	}
	if (!environ_cb(RETRO_ENVIRONMENT_GET_MIDI_INTERFACE, &midi)) {
		memset(&midi, 0, sizeof(midi));
	}
	readOptions();
	static char files[3][4096];
	unsigned const carts = cartPlaylist(game->path, files);
	struct retro_game_info const first = { .path = files[0] };
	game = carts ? &first : game;
	snprintf(gamePath, sizeof(gamePath), "%s", game->path ? game->path : "");
	size_t size = 0;
	disksClose();
	msxSetDiskRom(&msx, NULL, 0);
	gameOnDisk = false;
	gameOnTape = tapesOpen(environ_cb, game, insertTape);
	bool const hard = !gameOnTape && hardOpen(game);
	uint8_t* rom = hard ? hardRom(&size) : gameOnTape || disksIs(gamePath, DISKS) ? NULL : readGame(game, &size);
	if (hard && !rom) {
		hardClose();
		arqLoadError(environ_cb, logger, "arqMSX", "a hard disk needs Sunrise's IDE ROM in the system folder: SUNRISEIDE.ROM");
		return false;
	}
	if (gameOnTape) {
		firstDisk = 0;
	} else if (!hard && (!rom || diskInside(rom, size))) {
		gameOnDisk = openDisks(game, rom ? DISKS "|" CARTRIDGES : DISKS, false);
		firstDisk = gameOnDisk && msx.drives.disk[0] ? arqDiskCrc(msx.drives.disk[0]) : 0;
	}
	if (gameOnDisk) {
		loadDiskRom();
	}
	if (!rom && !gameOnDisk && !gameOnTape) {
		arqLoadError(environ_cb, logger, "arqMSX", "the game couldn't be read");
		return false;
	}
	if (rom && !gameOnDisk && !hard && gamePath[0]) {
		void* data = rom;
		char patch[256] = "";
		int const patched = patchGame(gamePath, &data, &size, patch, sizeof(patch));
		rom = data;
		if (patched < 0 && logger) {
			logger(RETRO_LOG_WARN, "arqMSX: the patch %s doesn't fit this game\n", patch);
		}
	}
	enum CartType type = CART_NONE;
	const char* const wanted = optionValue(environ_cb, "arq_msx_mapper");
	for (int i = CART_PLAIN; wanted && i < CART_TYPES; i++) {
		if (!strcmp(wanted, cartTypeName((enum CartType) i))) {
			type = (enum CartType) i;
		}
	}
	type = hard ? CART_IDE : type;
	msxUnload(&msx);
	msx.arabic = false;
	memset(&msx.m, 0, sizeof(msx.m));
	memset(&msx.m2, 0, sizeof(msx.m2));
	bool const fits = gameOnDisk || gameOnTape || msxInsert(&msx, 0, rom, size, type);
	free(rom);
	if (!fits) {
		arqLoadError(environ_cb, logger, "arqMSX", "this isn't a cartridge it knows how to run (%u bytes)", (unsigned) size);
		return false;
	}
	if (hard) {
		msx.cart[0].diskSectors = hardSectors;
		msx.cart[0].diskRead = hardRead;
	}
	const char* const drive = optionValue(environ_cb, "arq_msx_drive");
	// (A cartridge can come with a disk, in its archive or its playlist)
	static char archive[4096];
	snprintf(archive, sizeof(archive), "%.*s", (int) strcspn(gamePath, "#"), gamePath);
	struct retro_game_info const companion = { .path = carts && files[2][0] ? files[2] : archive };
	bool const comes = !gameOnDisk && !gameOnTape && !hard && (companion.path == files[2] || (path_is_compressed_file(archive) && kindInside(archive, DISKS)));
	bool const wanting = drive && !strcmp(drive, "enabled") ? true : drive && !strcmp(drive, "disabled") ? false : comes || msx.cart[0].usesDisk;
	if (!gameOnDisk && wanting && loadDiskRom() && !(comes && openDisks(&companion, DISKS, false)) && !openDisks(game, DISKS, true)) {
		msxSetDiskRom(&msx, NULL, 0);
	}
	if (carts > 1 && !gameOnDisk) {
		insertSecond(files[1]);
	}
	insertFmPac();
	uint32_t const crc = gameOnDisk ? firstDisk : gameOnTape ? tapesCrc() : msx.cart[0].crc;
	gamePad = msxPadFor(crc);
	gameDevice = msxDeviceFor(crc);
	readOptions();
	setMachine(gamePath);
	if (!gameOnDisk && !msx.disk) {
		disksClose();
	}
	if (gameOnDisk && !msx.disk) {
		retro_unload_game();
		arqLoadError(environ_cb, logger, "arqMSX", "a game on disk needs a disk ROM in the system folder: PHILIPSDISK.ROM or DISK.ROM");
		return false;
	}
	if (hard && msx.open) {
		retro_unload_game();
		arqLoadError(environ_cb, logger, "arqMSX", "a hard disk needs an MSX2 BIOS in the system folder: MSX2.ROM and MSX2EXT.ROM");
		return false;
	}
	if (gameOnTape && logger) {
		logger(RETRO_LOG_INFO, "arqMSX: %s, %u tape%s, %s\n", msx.plus ? "MSX2+" : msx.msx2 ? "MSX2" : "MSX", tapesCount(), tapesCount() == 1 ? "" : "s", msx.pal ? "50 Hz" : "60 Hz");
	} else if (gameOnDisk && logger) {
		logger(RETRO_LOG_INFO, "arqMSX: %s, %u disk%s, %s\n", msx.turbo ? "MSX turbo R" : msx.plus ? "MSX2+" : msx.msx2 ? "MSX2" : "MSX", disksCount(), disksCount() == 1 ? "" : "s",
			msx.pal ? "50 Hz" : "60 Hz");
	} else if (logger) {
		logger(RETRO_LOG_INFO, "arqMSX: %s, %08X, %s%s, %u KB, %s\n", msx.turbo ? "MSX turbo R" : msx.plus ? "MSX2+" : msx.msx2 ? "MSX2" : msx.arabic ? "Arabic MSX" : "MSX", msx.cart[0].crc, cartTypeName(msx.cart[0].type),
			msx.cart[0].known ? "" : " (guessed)", msx.cart[0].fileSize >> 10, msx.pal ? "50 Hz" : "60 Hz");
	}
	msxPower(&msx);
	loaded = true;
	giveDescriptors();
	bool yes = true;
	environ_cb(RETRO_ENVIRONMENT_SET_SUPPORT_ACHIEVEMENTS, &yes);
	return true;
}

bool retro_load_game_special(unsigned type, const struct retro_game_info* info, size_t num) {
	(void) type, (void) info, (void) num;
	return false;
}

void retro_unload_game(void) {
	modemReset();
	midiSilence();
	disksClose();
	tapesClose();
	gameOnTape = false;
	msxSetDiskRom(&msx, NULL, 0);
	gameOnDisk = false;
	msxUnload(&msx);
	hardClose();
	retro_cheat_reset();
	loaded = false;
	oskUse(NULL, 0);
}

void retro_reset(void) {
	midiSilence();
	bool const pal = msx.pal;
	setMachine(gamePath);
	msxPower(&msx);
	if (msx.pal != pal) {
		struct retro_system_av_info info;
		retro_get_system_av_info(&info);
		environ_cb(RETRO_ENVIRONMENT_SET_SYSTEM_AV_INFO, &info);
	}
}

size_t retro_serialize_size(void) {
	return loaded ? msxStateSize(&msx) + OSK_STATE_SIZE + disksStateSize() + (gameOnTape ? 1 : 0) : 0;
}

bool retro_serialize(void* data, size_t size) {
	if (!loaded || size < retro_serialize_size()) {
		return false;
	}
	msxSaveState(&msx, data);
	oskSave((uint8_t*) data + msxStateSize(&msx));
	if (gameOnTape) {
		((uint8_t*) data)[retro_serialize_size() - 1] = tapesSave();
	}
	return disksSave((uint8_t*) data + msxStateSize(&msx) + OSK_STATE_SIZE);
}

bool retro_unserialize(const void* data, size_t size) {
	// (The disks and the tape first: the machine's part has a place on the one that's in)
	if (!loaded || size < retro_serialize_size() || (gameOnTape && !tapesLoad(((const uint8_t*) data)[retro_serialize_size() - 1])) ||
		!disksLoad((const uint8_t*) data + msxStateSize(&msx) + OSK_STATE_SIZE, disksStateSize()) || !msxLoadState(&msx, data, msxStateSize(&msx))) {
		return false;
	}
	oskLoad((const uint8_t*) data + msxStateSize(&msx), OSK_STATE_SIZE);
	return true;
}

// (The clock's are what BASIC's SET keeps in its battery RAM, its last two blocks)
void* retro_get_memory_data(unsigned id) {
	return !loaded ? NULL : id == RETRO_MEMORY_SYSTEM_RAM ? (msx.turbo ? msx.t.ram : msx.msx2 ? msx.m2.ram : msx.m.ram) : id == RETRO_MEMORY_VIDEO_RAM ? (msx.msx2 ? msx.m2.vdp.vram : msx.m.vdp.vram) :
		id == RETRO_MEMORY_RTC && msx.msx2 ? (void*) msx.m2.rtc.block[2] :
		id == RETRO_MEMORY_SAVE_RAM && msx.cart[0].flash ? msx.cart[0].flash :
		id == RETRO_MEMORY_SAVE_RAM && msx.cart[savingSlot()].sramSize ? msx.m.cart[savingSlot()].sram : NULL;
}

size_t retro_get_memory_size(unsigned id) {
	return !loaded ? 0 : id == RETRO_MEMORY_SYSTEM_RAM ? (msx.turbo ? sizeof(msx.t.ram) : msx.msx2 ? sizeof(msx.m2.ram) : sizeof(msx.m.ram)) : id == RETRO_MEMORY_VIDEO_RAM ? (msx.msx2 ? sizeof(msx.m2.vdp.vram) : sizeof(msx.m.vdp.vram)) :
		id == RETRO_MEMORY_RTC ? (msx.msx2 ? 2 * sizeof(msx.m2.rtc.block[2]) : 0) : id == RETRO_MEMORY_SAVE_RAM ? (msx.cart[0].flash ? msx.cart[0].flashSize : msx.cart[savingSlot()].sramSize) : 0;
}
