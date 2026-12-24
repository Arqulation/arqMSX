/* Copyright (c) 2026 Magnominus
 *
 * SPDX-License-Identifier: GPL-2.0-or-later */
#include "tapes.h"
#include "crc32.h"
#include "files.h"

#include <file/archive_file.h>
#include <file/file_path.h>
#include <lists/string_list.h>

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>

static struct {
	struct ArqTape* tape;
	char name[128];
} tapes[TAPES_MOST];
static unsigned count, current;
static bool out;
static uint32_t firstCrc;
static void (*insertTape)(struct ArqTape*);

static bool isTape(const char* path) {
	return arqHasExtension(path, "cas") || arqHasExtension(path, "tsx");
}

static void add(const char* path, const uint8_t* data, size_t size) {
	struct ArqTape* const tape = count < TAPES_MOST ? arqTapeOpen(data, size) : NULL;
	if (tape) {
		if (!count) {
			firstCrc = arqCrc32(data, size);
		}
		const char* const inner = strrchr(path, '#');
		const char* const name = path_basename(inner ? inner + 1 : path);
		const char* const dot = strrchr(name, '.');
		snprintf(tapes[count].name, sizeof(tapes[count].name), "%.*s", dot ? (int) (dot - name) : (int) strlen(name), name);
		tapes[count++].tape = tape;
	}
}

static int byName(const void* a, const void* b) {
	return strcasecmp(*(const char* const*) a, *(const char* const*) b);
}

// An archive's tapes, by their names; none when it has a cartridge or a disk, which are the game then
static void addArchive(const char* path) {
	struct string_list* const files = file_archive_get_file_list(path, NULL);
	const char* names[TAPES_MOST];
	unsigned found = 0;
	bool other = false;
	for (size_t i = 0; files && i < files->size; i++) {
		const char* const name = files->elems[i].data;
		if (isTape(name)) {
			if (found < TAPES_MOST) {
				names[found++] = name;
			}
		} else {
			static const char* const others[] = { "rom", "mx1", "mx2", "dsk", "di1", "di2", "dmk" };
			for (size_t k = 0; k < sizeof(others) / sizeof(*others); k++) {
				other |= arqHasExtension(name, others[k]);
			}
		}
	}
	qsort(names, found, sizeof(*names), byName);
	for (unsigned i = 0; i < found && !other; i++) {
		char inner[4096 + 256];
		snprintf(inner, sizeof(inner), "%s#%s", path, names[i]);
		void* data = NULL;
		int64_t length = 0;
		if (file_archive_compressed_read(inner, &data, NULL, &length) && length > 0) {
			add(inner, data, (size_t) length);
		}
		free(data);
	}
	string_list_free(files);
}

static void addFile(const char* path) {
	if (path_is_compressed_file(path) && !strchr(path, '#')) {
		addArchive(path);
		return;
	}
	if (!isTape(path)) {
		return;
	}
	size_t size = 0;
	uint8_t* const data = arqReadFile(path, &size);
	if (data) {
		add(path, data, size);
	}
	free(data);
}

static void addPlaylist(const char* path) {
	size_t size = 0;
	uint8_t* const text = arqReadFile(path, &size);
	if (!text) {
		return;
	}
	const char* const slash = strrchr(path, '/');
	int const folder = slash ? (int) (slash + 1 - path) : 0;
	for (size_t at = 0; at < size;) {
		size_t end = at;
		while (end < size && text[end] != '\n' && text[end] != '\r') {
			end++;
		}
		char entry[4096 * 2];
		const char* const line = (const char*) text + at;
		if (end > at && end - at < 4096 && line[0] != '#') {
			bool const whole = line[0] == '/' || (end - at > 2 && line[1] == ':');
			snprintf(entry, sizeof(entry), "%.*s%.*s", whole ? 0 : folder, path, (int) (end - at), line);
			addFile(entry);
		}
		at = end + 1;
	}
	free(text);
}

// --- Disk control

static bool setEject(bool ejected) {
	if (out && !ejected && count) {
		insertTape(tapes[current].tape);
	}
	out = ejected;
	return true;
}

static bool getEject(void) {
	return out;
}

static unsigned getIndex(void) {
	return current;
}

static bool setIndex(unsigned index) {
	if (!out || index >= count) {
		return false;
	}
	current = index;
	return true;
}

static unsigned getCount(void) {
	return count;
}

static bool replace(unsigned index, const struct retro_game_info* info) {
	(void) index, (void) info;
	return false;
}

static bool append(void) {
	return false;
}

static bool getLabel(unsigned index, char* label, size_t size) {
	if (index >= count) {
		return false;
	}
	snprintf(label, size, "%s", tapes[index].name);
	return true;
}

static bool getPath(unsigned index, char* path, size_t size) {
	return getLabel(index, path, size);
}

bool tapesOpen(retro_environment_t environment, const struct retro_game_info* game, void (*insert)(struct ArqTape*)) {
	tapesClose();
	insertTape = insert;
	const char* const path = game->path ? game->path : "";
	if (game->data && game->size && isTape(path)) {
		add(path, game->data, game->size);
	} else if (arqHasExtension(path, "m3u")) {
		addPlaylist(path);
	} else if (path[0]) {
		addFile(path);
	}
	if (!count) {
		return false;
	}
	insert(tapes[0].tape);
	unsigned version = 0;
	if (environment(RETRO_ENVIRONMENT_GET_DISK_CONTROL_INTERFACE_VERSION, &version) && version >= 1) {
		static struct retro_disk_control_ext_callback control = { .set_eject_state = setEject, .get_eject_state = getEject,
			.get_image_index = getIndex, .set_image_index = setIndex, .get_num_images = getCount, .replace_image_index = replace,
			.add_image_index = append, .get_image_path = getPath, .get_image_label = getLabel };
		environment(RETRO_ENVIRONMENT_SET_DISK_CONTROL_EXT_INTERFACE, &control);
	} else {
		static struct retro_disk_control_callback control = { .set_eject_state = setEject, .get_eject_state = getEject,
			.get_image_index = getIndex, .set_image_index = setIndex, .get_num_images = getCount, .replace_image_index = replace,
			.add_image_index = append };
		environment(RETRO_ENVIRONMENT_SET_DISK_CONTROL_INTERFACE, &control);
	}
	return true;
}

void tapesClose(void) {
	if (count && insertTape) {
		insertTape(NULL);
	}
	for (unsigned i = 0; i < count; i++) {
		arqTapeClose(tapes[i].tape);
		tapes[i].tape = NULL;
	}
	count = current = 0;
	out = false;
}

unsigned tapesCount(void) {
	return count;
}

uint32_t tapesCrc(void) {
	return count ? firstCrc : 0;
}

uint8_t tapesSave(void) {
	return (uint8_t) current;
}

bool tapesLoad(uint8_t in) {
	if (in >= count) {
		return false;
	}
	if (in != current) {
		current = in;
		insertTape(tapes[current].tape);
	}
	return true;
}
