/* Copyright (c) 2026 Magnominus
 *
 * SPDX-License-Identifier: GPL-2.0-or-later */
#include "libretro.h"
#include "files.h"
#include "options.h"
#include "patch.h"
#include "crc32.h"
#include "msx/msx.h"

#include <file/archive_file.h>
#include <file/file_path.h>
#include <lists/string_list.h>

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>

static retro_environment_t environ_cb;
static retro_video_refresh_t video_cb;
static retro_audio_sample_batch_t audio_batch_cb;
static retro_input_poll_t input_poll_cb;
static retro_input_state_t input_state_cb;
static retro_log_printf_t logger;

static struct Msx msx;
static bool loaded;
static uint16_t colors[16];
static uint16_t video[MSX_WIDTH * MSX_HEIGHT];
// The border's lines and dots left out at each edge
static int cropX, cropY;

// --- The options

// The keys a pad's button can press: the option's values, and the keys they are
static const struct OptionChoice keyChoices[] = {
	{ "none", -1 }, { "space", MSX_KEY_SPACE }, { "return", MSX_KEY_RETURN }, { "esc", MSX_KEY_ESC }, { "f1", MSX_KEY_F1 },
	{ "f2", MSX_KEY_F2 }, { "f3", MSX_KEY_F3 }, { "f4", MSX_KEY_F4 }, { "f5", MSX_KEY_F5 }, { "stop", MSX_KEY_STOP },
	{ "select", MSX_KEY_SELECT }, { "shift", MSX_KEY_SHIFT }, { "ctrl", MSX_KEY_CTRL }, { "graph", MSX_KEY_GRAPH },
	{ "code", MSX_KEY_CODE }, { "caps", MSX_KEY_CAPS }, { "tab", MSX_KEY_TAB }, { "backspace", MSX_KEY_BACKSPACE },
	{ "home", MSX_KEY_HOME }, { "insert", MSX_KEY_INSERT }, { "delete", MSX_KEY_DELETE },
	{ "0", MSX_KEY_0 }, { "1", MSX_KEY_1 }, { "2", MSX_KEY_2 }, { "3", MSX_KEY_3 }, { "4", MSX_KEY_4 }, { "5", MSX_KEY_5 },
	{ "6", MSX_KEY_6 }, { "7", MSX_KEY_7 }, { "8", MSX_KEY_8 }, { "9", MSX_KEY_9 },
	{ "a", MSX_KEY_A }, { "b", MSX_KEY_B }, { "c", MSX_KEY_C }, { "d", MSX_KEY_D }, { "e", MSX_KEY_E }, { "f", MSX_KEY_F },
	{ "g", MSX_KEY_G }, { "h", MSX_KEY_H }, { "i", MSX_KEY_I }, { "j", MSX_KEY_J }, { "k", MSX_KEY_K }, { "l", MSX_KEY_L },
	{ "m", MSX_KEY_M }, { "n", MSX_KEY_N }, { "o", MSX_KEY_O }, { "p", MSX_KEY_P }, { "q", MSX_KEY_Q }, { "r", MSX_KEY_R },
	{ "s", MSX_KEY_S }, { "t", MSX_KEY_T }, { "u", MSX_KEY_U }, { "v", MSX_KEY_V }, { "w", MSX_KEY_W }, { "x", MSX_KEY_X },
	{ "y", MSX_KEY_Y }, { "z", MSX_KEY_Z },
};
enum { KEY_CHOICES = sizeof(keyChoices) / sizeof(*keyChoices) };
#define KEY_VALUES { { "none", "None" }, { "space", "Space" }, { "return", "Return" }, { "esc", "Esc" }, { "f1", "F1" }, \
	{ "f2", "F2" }, { "f3", "F3" }, { "f4", "F4" }, { "f5", "F5" }, { "stop", "Stop" }, { "select", "Select" }, \
	{ "shift", "Shift" }, { "ctrl", "Ctrl" }, { "graph", "Graph" }, { "code", "Code / Kana" }, { "caps", "Caps" }, \
	{ "tab", "Tab" }, { "backspace", "Backspace" }, { "home", "Home" }, { "insert", "Insert" }, { "delete", "Delete" }, \
	{ "0", NULL }, { "1", NULL }, { "2", NULL }, { "3", NULL }, { "4", NULL }, { "5", NULL }, { "6", NULL }, { "7", NULL }, \
	{ "8", NULL }, { "9", NULL }, { "a", "A" }, { "b", "B" }, { "c", "C" }, { "d", "D" }, { "e", "E" }, { "f", "F" }, \
	{ "g", "G" }, { "h", "H" }, { "i", "I" }, { "j", "J" }, { "k", "K" }, { "l", "L" }, { "m", "M" }, { "n", "N" }, \
	{ "o", "O" }, { "p", "P" }, { "q", "Q" }, { "r", "R" }, { "s", "S" }, { "t", "T" }, { "u", "U" }, { "v", "V" }, \
	{ "w", "W" }, { "x", "X" }, { "y", "Y" }, { "z", "Z" }, { NULL, NULL } }
#define KEY_OPTION(key, button, first) { "arq_msx_key_" key, "Key for " button, button, \
	"The key " button " presses on controller 1.", NULL, "input_keys", KEY_VALUES, first }
#define SWITCH_VALUES { { "enabled", "On" }, { "disabled", "Off" }, { NULL, NULL } }

static struct retro_core_option_v2_definition optionDefinitions[] = {
	{ "arq_msx_bios", "BIOS", NULL,
		"Auto: a Japanese or international MSX BIOS from the system folder, to match the game's name, else "
		"C-BIOS. C-BIOS: the free one, which runs cartridges only. Applies on Restart.",
		NULL, "system", { { "auto", "Auto" }, { "international", "International" }, { "japanese", "Japanese" }, { "cbios", "C-BIOS" }, { NULL, NULL } }, "auto" },
	{ "arq_msx_region", "Region", NULL,
		"Auto: 50 Hz for a game whose name has a European country or Europe and not Japan, else 60 Hz. NTSC: 60 "
		"frames a second. PAL: 50 a second. Applies on Restart.",
		NULL, "system", { { "auto", "Auto" }, { "ntsc", "NTSC (60 Hz)" }, { "pal", "PAL (50 Hz)" }, { NULL, NULL } }, "auto" },
	{ "arq_msx_borders", "Borders", NULL,
		"How much of the border round the picture shows. It changes colour in some games.",
		NULL, "video", { { "full", "Full" }, { "small", "Small" }, { "none", "None" }, { NULL, NULL } }, "small" },
	{ "arq_msx_controller", "Controller 1", NULL,
		"Joystick and Keys: the pad is joystick 1, and presses the cursor keys, Space (A) and the keys below "
		"too, for games that read only the keyboard. Joystick: joystick 1 and the keys below. Keys: the "
		"keyboard only, with joystick 1 unplugged.",
		NULL, "input", { { "both", "Joystick and Keys" }, { "joystick", "Joystick" }, { "keys", "Keys" }, { NULL, NULL } }, "both" },
	KEY_OPTION("start", "Start", "f1"),
	KEY_OPTION("select", "Select", "f5"),
	KEY_OPTION("x", "X", "return"),
	KEY_OPTION("y", "Y", "m"),
	KEY_OPTION("l", "L", "1"),
	KEY_OPTION("r", "R", "2"),
	KEY_OPTION("l2", "L2", "3"),
	KEY_OPTION("r2", "R2", "n"),
	KEY_OPTION("l3", "L3", "esc"),
	KEY_OPTION("r3", "R3", "stop"),
	{ "arq_msx_mapper", "Cartridge Type", NULL,
		"Auto: known cartridges by their contents, others by what their program does. The rest are for a "
		"cartridge that Auto gets wrong. Applies when the game is next loaded.",
		NULL, "media", { { "auto", "Auto" }, { "plain", "Plain ROM" }, { "ascii8", "ASCII 8K" }, { "ascii16", "ASCII 16K" },
			{ "ascii8_sram", "ASCII 8K with SRAM" }, { "ascii16_sram", "ASCII 16K with SRAM" }, { "konami", "Konami" },
			{ "konami_scc", "Konami SCC" }, { NULL, NULL } }, "auto" },
	{ "arq_msx_channel_a", "PSG Channel A", NULL, "The sound chip's first channel.", NULL, "advanced", SWITCH_VALUES, "enabled" },
	{ "arq_msx_channel_b", "PSG Channel B", NULL, "The sound chip's second channel.", NULL, "advanced", SWITCH_VALUES, "enabled" },
	{ "arq_msx_channel_c", "PSG Channel C", NULL, "The sound chip's third channel.", NULL, "advanced", SWITCH_VALUES, "enabled" },
	{ "arq_msx_channel_click", "Key Click", NULL, "The one-bit sound of the keys, which some games play speech on.", NULL, "advanced", SWITCH_VALUES, "enabled" },
	{ "arq_msx_channel_cart", "Cartridge Sound", NULL, "The sound chip in a cartridge (the SCC).", NULL, "advanced", SWITCH_VALUES, "enabled" },
	{ NULL, NULL, NULL, NULL, NULL, NULL, { { NULL, NULL } }, NULL },
};

static struct retro_core_option_v2_category categories[] = {
	{ "system", "System", "The computer's BIOS and region." },
	{ "video", "Video", "The picture's borders." },
	{ "input", "Input", "What controller 1 is." },
	{ "input_keys", "Input: Keys", "The keys controller 1's other buttons press." },
	{ "media", "Media and Saves", "The cartridge in the slot." },
	{ "advanced", "Advanced", "Switches to mute sound channels, for ripping music." },
	{ NULL, NULL, NULL },
};
static struct retro_core_options_v2 options = { categories, optionDefinitions };

// The pad's buttons with a key of their own, their options and names
static struct {
	unsigned id;
	const char* option;
	const char* name;
	int key;
} buttons[] = {
	{ RETRO_DEVICE_ID_JOYPAD_START, "arq_msx_key_start", NULL, -1 }, { RETRO_DEVICE_ID_JOYPAD_SELECT, "arq_msx_key_select", NULL, -1 },
	{ RETRO_DEVICE_ID_JOYPAD_X, "arq_msx_key_x", NULL, -1 }, { RETRO_DEVICE_ID_JOYPAD_Y, "arq_msx_key_y", NULL, -1 },
	{ RETRO_DEVICE_ID_JOYPAD_L, "arq_msx_key_l", NULL, -1 }, { RETRO_DEVICE_ID_JOYPAD_R, "arq_msx_key_r", NULL, -1 },
	{ RETRO_DEVICE_ID_JOYPAD_L2, "arq_msx_key_l2", NULL, -1 }, { RETRO_DEVICE_ID_JOYPAD_R2, "arq_msx_key_r2", NULL, -1 },
	{ RETRO_DEVICE_ID_JOYPAD_L3, "arq_msx_key_l3", NULL, -1 }, { RETRO_DEVICE_ID_JOYPAD_R3, "arq_msx_key_r3", NULL, -1 },
};
enum { BUTTONS = sizeof(buttons) / sizeof(*buttons) };
static bool joystickOn = true, cursorKeys = true;

static void giveDescriptors(void) {
	static struct retro_input_descriptor d[2 * 6 + BUTTONS + 1];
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
			const char* const name = i == 4 && !port && cursorKeys ? "Trigger A / Space" : stick[i].name;
			d[n++] = (struct retro_input_descriptor) { port, RETRO_DEVICE_JOYPAD, 0, stick[i].id, name };
		}
	}
	for (int i = 0; i < BUTTONS; i++) {
		if (buttons[i].key < 0) {
			continue;
		}
		// The value's label
		for (const struct retro_core_option_v2_definition* o = optionDefinitions; o->key; o++) {
			if (strcmp(o->key, buttons[i].option)) {
				continue;
			}
			for (int v = 0; v < KEY_CHOICES; v++) {
				if (keyChoices[v].number == buttons[i].key) {
					snprintf(names[i], sizeof(names[i]), "Key %s", o->values[v].label ? o->values[v].label : o->values[v].value);
				}
			}
		}
		d[n++] = (struct retro_input_descriptor) { 0, RETRO_DEVICE_JOYPAD, 0, buttons[i].id, names[i] };
	}
	d[n] = (struct retro_input_descriptor) { 0 };
	environ_cb(RETRO_ENVIRONMENT_SET_INPUT_DESCRIPTORS, d);
}

static void setGeometry(void);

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
	for (int i = 0; i < BUTTONS; i++) {
		const char* first = "none";
		for (const struct retro_core_option_v2_definition* o = optionDefinitions; o->key; o++) {
			if (!strcmp(o->key, buttons[i].option)) {
				first = o->default_value;
			}
		}
		int fallback = -1;
		for (int v = 0; v < KEY_CHOICES; v++) {
			if (!strcmp(keyChoices[v].value, first)) {
				fallback = keyChoices[v].number;
			}
		}
		buttons[i].key = optionChoice(environ_cb, buttons[i].option, keyChoices, KEY_CHOICES, fallback);
	}
	static const struct {
		const char* key;
		uint8_t bit;
	} channels[] = {
		{ "arq_msx_channel_a", MSX_MUTE_A }, { "arq_msx_channel_b", MSX_MUTE_B }, { "arq_msx_channel_c", MSX_MUTE_C },
		{ "arq_msx_channel_click", MSX_MUTE_CLICK }, { "arq_msx_channel_cart", MSX_MUTE_CART },
	};
	msx.muted = 0;
	for (size_t i = 0; i < sizeof(channels) / sizeof(*channels); i++) {
		msx.muted |= optionIs(environ_cb, channels[i].key, "disabled") ? channels[i].bit : 0;
	}
	if (loaded) {
		giveDescriptors();
	}
}

// --- The frontend

void retro_set_environment(retro_environment_t cb) {
	environ_cb = cb;
	static const struct retro_controller_description pads[] = { { "Joystick", RETRO_DEVICE_JOYPAD } };
	static const struct retro_controller_info info[] = { { pads, 1 }, { pads, 1 }, { NULL, 0 } };
	cb(RETRO_ENVIRONMENT_SET_CONTROLLER_INFO, (void*) info);
	arqVfsSetup(cb);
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
	info->library_version = "0.1";
	info->valid_extensions = "rom|mx1|mx2";
	info->need_fullpath = false;
	info->block_extract = false;
}

// The TMS9918's dots are 5.37 MHz: 8 to 7 of a square one's on a 60 Hz television, and 1.39 to 1 on a 50 Hz
// one (6.14 and 7.375 MHz being square there)
static void getGeometry(struct retro_game_geometry* g) {
	memset(g, 0, sizeof(*g));
	g->base_width = (unsigned) (MSX_WIDTH - 2 * cropX);
	g->base_height = (unsigned) (MSX_HEIGHT - 2 * cropY);
	g->max_width = MSX_WIDTH;
	g->max_height = MSX_HEIGHT;
	double const dot = msx.pal ? 7375000.0 / (MSX_CRYSTAL / 2) : 8.0 / 7.0;
	g->aspect_ratio = (float) (g->base_width * dot / g->base_height);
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
	msx.keys[key >> 3] |= (uint8_t) (1u << (key & 7));
}

// A keyboard's keys, where they are on the MSX's international layout
static const struct {
	uint16_t from;
	uint8_t to;
} keyboard[] = {
	{ RETROK_MINUS, MSX_KEY_MINUS }, { RETROK_EQUALS, MSX_KEY_EQUALS }, { RETROK_BACKSLASH, MSX_KEY_BACKSLASH },
	{ RETROK_LEFTBRACKET, MSX_KEY_LEFT_BRACKET }, { RETROK_RIGHTBRACKET, MSX_KEY_RIGHT_BRACKET }, { RETROK_SEMICOLON, MSX_KEY_SEMICOLON },
	{ RETROK_QUOTE, MSX_KEY_QUOTE }, { RETROK_BACKQUOTE, MSX_KEY_BACKQUOTE }, { RETROK_COMMA, MSX_KEY_COMMA },
	{ RETROK_PERIOD, MSX_KEY_PERIOD }, { RETROK_SLASH, MSX_KEY_SLASH }, { RETROK_RCTRL, MSX_KEY_DEAD },
	{ RETROK_LSHIFT, MSX_KEY_SHIFT }, { RETROK_RSHIFT, MSX_KEY_SHIFT }, { RETROK_LCTRL, MSX_KEY_CTRL }, { RETROK_LALT, MSX_KEY_GRAPH },
	{ RETROK_CAPSLOCK, MSX_KEY_CAPS }, { RETROK_RALT, MSX_KEY_CODE }, { RETROK_F1, MSX_KEY_F1 }, { RETROK_F2, MSX_KEY_F2 },
	{ RETROK_F3, MSX_KEY_F3 }, { RETROK_F4, MSX_KEY_F4 }, { RETROK_F5, MSX_KEY_F5 }, { RETROK_ESCAPE, MSX_KEY_ESC },
	{ RETROK_TAB, MSX_KEY_TAB }, { RETROK_F8, MSX_KEY_STOP }, { RETROK_END, MSX_KEY_STOP }, { RETROK_BACKSPACE, MSX_KEY_BACKSPACE },
	{ RETROK_F7, MSX_KEY_SELECT }, { RETROK_PAGEDOWN, MSX_KEY_SELECT }, { RETROK_RETURN, MSX_KEY_RETURN }, { RETROK_KP_ENTER, MSX_KEY_RETURN },
	{ RETROK_SPACE, MSX_KEY_SPACE }, { RETROK_HOME, MSX_KEY_HOME }, { RETROK_INSERT, MSX_KEY_INSERT }, { RETROK_DELETE, MSX_KEY_DELETE },
	{ RETROK_LEFT, MSX_KEY_LEFT }, { RETROK_UP, MSX_KEY_UP }, { RETROK_DOWN, MSX_KEY_DOWN }, { RETROK_RIGHT, MSX_KEY_RIGHT },
	{ RETROK_KP_MULTIPLY, MSX_KEY_PAD_MULTIPLY }, { RETROK_KP_PLUS, MSX_KEY_PAD_PLUS }, { RETROK_KP_DIVIDE, MSX_KEY_PAD_DIVIDE },
	{ RETROK_KP_MINUS, MSX_KEY_PAD_MINUS }, { RETROK_KP_PERIOD, MSX_KEY_PAD_PERIOD },
};

static void readInput(void) {
	static const struct {
		unsigned id;
		uint8_t line, key;
	} stick[6] = {
		{ RETRO_DEVICE_ID_JOYPAD_UP, MSX_UP, MSX_KEY_UP }, { RETRO_DEVICE_ID_JOYPAD_DOWN, MSX_DOWN, MSX_KEY_DOWN },
		{ RETRO_DEVICE_ID_JOYPAD_LEFT, MSX_LEFT, MSX_KEY_LEFT }, { RETRO_DEVICE_ID_JOYPAD_RIGHT, MSX_RIGHT, MSX_KEY_RIGHT },
		{ RETRO_DEVICE_ID_JOYPAD_A, MSX_TRIGGER_A, MSX_KEY_SPACE }, { RETRO_DEVICE_ID_JOYPAD_B, MSX_TRIGGER_B, 0 },
	};
	memset(msx.keys, 0, sizeof(msx.keys));
	for (unsigned port = 0; port < 2; port++) {
		uint8_t lines = 0;
		for (int i = 0; i < 6; i++) {
			if (input_state_cb(port, RETRO_DEVICE_JOYPAD, 0, stick[i].id)) {
				lines |= stick[i].line;
				if (!port && cursorKeys && stick[i].key) {
					press(stick[i].key);
				}
			}
		}
		msx.joystick[port] = port || joystickOn ? lines : 0;
	}
	for (int i = 0; i < BUTTONS; i++) {
		if (buttons[i].key >= 0 && input_state_cb(0, RETRO_DEVICE_JOYPAD, 0, buttons[i].id)) {
			press(buttons[i].key);
		}
	}
	for (int i = 0; i < 26; i++) {
		if (input_state_cb(0, RETRO_DEVICE_KEYBOARD, 0, (unsigned) (RETROK_a + i))) {
			press(MSX_KEY_A + i);
		}
	}
	for (int i = 0; i < 10; i++) {
		if (input_state_cb(0, RETRO_DEVICE_KEYBOARD, 0, (unsigned) (RETROK_0 + i))) {
			press(MSX_KEY_0 + i);
		}
		if (input_state_cb(0, RETRO_DEVICE_KEYBOARD, 0, (unsigned) (RETROK_KP0 + i))) {
			press(MSX_KEY_PAD_0 + i);
		}
	}
	for (size_t i = 0; i < sizeof(keyboard) / sizeof(*keyboard); i++) {
		if (input_state_cb(0, RETRO_DEVICE_KEYBOARD, 0, keyboard[i].from)) {
			press(keyboard[i].to);
		}
	}
}

void retro_run(void) {
	input_poll_cb();
	bool updated = false;
	if (environ_cb(RETRO_ENVIRONMENT_GET_VARIABLE_UPDATE, &updated) && updated) {
		readOptions();
	}
	readInput();
	msxRunFrame(&msx);
	audio_batch_cb(msx.samples, (size_t) msx.soundFrames);
	unsigned const width = (unsigned) (MSX_WIDTH - 2 * cropX), height = (unsigned) (MSX_HEIGHT - 2 * cropY);
	int av = RETRO_AV_ENABLE_VIDEO;
	bool dupe = false;
	if (environ_cb(RETRO_ENVIRONMENT_GET_AUDIO_VIDEO_ENABLE, &av) && !(av & RETRO_AV_ENABLE_VIDEO) &&
		environ_cb(RETRO_ENVIRONMENT_GET_CAN_DUPE, &dupe) && dupe) {
		video_cb(NULL, width, height, width * sizeof(uint16_t));
		return;
	}
	for (unsigned y = 0; y < height; y++) {
		const uint8_t* const in = msx.picture + (y + (unsigned) cropY) * MSX_WIDTH + cropX;
		uint16_t* const out = video + y * width;
		for (unsigned x = 0; x < width; x++) {
			out[x] = colors[in[x] & 15];
		}
	}
	video_cb(video, width, height, width * sizeof(uint16_t));
}

// --- Loading

// The BIOSes' usual names, and what each is
enum { BIOS_INTERNATIONAL, BIOS_JAPANESE, BIOS_KINDS };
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

static bool loadCbios(void) {
	static const char* const folders[] = { "", "Machines/MSX - C-BIOS/", "Machines/Shared Roms/" };
	for (size_t i = 0; i < sizeof(folders) / sizeof(*folders); i++) {
		char name[128];
		size_t size = 0, logoSize = 0;
		snprintf(name, sizeof(name), "%scbios_main_msx1.rom", folders[i]);
		uint8_t* const bios = arqSystemFile(environ_cb, name, &size);
		snprintf(name, sizeof(name), "%scbios_logo_msx1.rom", folders[i]);
		uint8_t* const logo = arqSystemFile(environ_cb, name, &logoSize);
		bool const good = bios && setBios(bios, size, logo, logoSize);
		free(bios), free(logo);
		if (good) {
			return true;
		}
	}
	return false;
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
	static const char* const words[] = { "Japan", "Korea", "Asia", NULL };
	return nameHas(path, words);
}

static bool european(const char* path) {
	static const char* const words[] = { "(Europe", ", Europe", "(Spain", "(France", "(Germany", "(Italy", "(UK", "(United Kingdom",
		"(Netherlands", "(Sweden", "(Finland", "(Denmark", "(Portugal", "(Belgium", NULL };
	return !japanese(path) && nameHas(path, words);
}

// Every machine setting that applies on Restart; false without a BIOS
static bool setMachine(const char* path) {
	const char* const region = optionValue(environ_cb, "arq_msx_region");
	msx.pal = region && !strcmp(region, "pal") ? true : region && !strcmp(region, "ntsc") ? false : european(path);
	const char* const bios = optionValue(environ_cb, "arq_msx_bios");
	if (bios && !strcmp(bios, "cbios")) {
		return loadCbios() || loadBios(BIOS_INTERNATIONAL) || loadBios(BIOS_JAPANESE);
	}
	bool const fromJapan = bios && !strcmp(bios, "japanese") ? true : bios && !strcmp(bios, "international") ? false : japanese(path);
	int const first = fromJapan ? BIOS_JAPANESE : BIOS_INTERNATIONAL;
	return loadBios(first) || loadBios(!first) || loadCbios();
}

static char gamePath[4096];

// The game, from memory, a file or the first cartridge in an archive
static uint8_t* readGame(const struct retro_game_info* game, size_t* size) {
	if (game->path && path_is_compressed_file(game->path) && !strchr(game->path, '#')) {
		struct string_list* const games = file_archive_get_file_list(game->path, "rom|mx1|mx2");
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

bool retro_load_game(const struct retro_game_info* game) {
	if (!game) {
		return false;
	}
	enum retro_pixel_format format = RETRO_PIXEL_FORMAT_RGB565;
	if (!environ_cb(RETRO_ENVIRONMENT_SET_PIXEL_FORMAT, &format)) {
		return false;
	}
	for (int i = 0; i < 16; i++) {
		uint32_t const c = msxColors[i];
		colors[i] = (uint16_t) ((c >> 19 & 31) << 11 | (c >> 10 & 63) << 5 | (c >> 3 & 31));
	}
	readOptions();
	snprintf(gamePath, sizeof(gamePath), "%s", game->path ? game->path : "");
	size_t size = 0;
	uint8_t* rom = readGame(game, &size);
	if (!rom) {
		arqLoadError(environ_cb, logger, "arqMSX", "the game couldn't be read");
		return false;
	}
	if (gamePath[0]) {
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
	msxUnload(&msx);
	memset(&msx.m, 0, sizeof(msx.m));
	bool const fits = msxInsert(&msx, 0, rom, size, type);
	free(rom);
	if (!fits) {
		arqLoadError(environ_cb, logger, "arqMSX", "this isn't a cartridge it knows how to run (%u bytes)", (unsigned) size);
		return false;
	}
	if (!setMachine(gamePath)) {
		arqLoadError(environ_cb, logger, "arqMSX", "no BIOS for the MSX: put msx.rom, or C-BIOS's cbios_main_msx1.rom and "
			"cbios_logo_msx1.rom, in the system folder");
		msxUnload(&msx);
		return false;
	}
	if (logger) {
		logger(RETRO_LOG_INFO, "arqMSX: %08X, %s%s, %u KB, %s\n", msx.cart[0].crc, cartTypeName(msx.cart[0].type),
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
	msxUnload(&msx);
	loaded = false;
}

void retro_reset(void) {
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
	return loaded ? msxStateSize() : 0;
}

bool retro_serialize(void* data, size_t size) {
	if (!loaded || size < msxStateSize()) {
		return false;
	}
	msxSaveState(&msx, data);
	return true;
}

bool retro_unserialize(const void* data, size_t size) {
	return loaded && msxLoadState(&msx, data, size);
}

void retro_cheat_reset(void) {}
void retro_cheat_set(unsigned index, bool enabled, const char* code) {
	(void) index, (void) enabled, (void) code;
}

void* retro_get_memory_data(unsigned id) {
	return !loaded ? NULL : id == RETRO_MEMORY_SYSTEM_RAM ? msx.m.ram : id == RETRO_MEMORY_VIDEO_RAM ? msx.m.vdp.vram :
		id == RETRO_MEMORY_SAVE_RAM && msx.cart[0].sramSize ? msx.m.cart[0].sram : NULL;
}

size_t retro_get_memory_size(unsigned id) {
	return !loaded ? 0 : id == RETRO_MEMORY_SYSTEM_RAM ? sizeof(msx.m.ram) : id == RETRO_MEMORY_VIDEO_RAM ? sizeof(msx.m.vdp.vram) :
		id == RETRO_MEMORY_SAVE_RAM ? msx.cart[0].sramSize : 0;
}
