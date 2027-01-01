// olddisk CORE PLAYLIST: what arqMSX 1.0 kept of its blank disk, which goes by another CRC-32 than today's, is still taken
#include "libretro.h"

#include <dlfcn.h>
#include <stdarg.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static bool environment(unsigned command, void* data) {
	if (command == RETRO_ENVIRONMENT_GET_VARIABLE) {
		struct retro_variable* const v = data;
		v->value = !strcmp(v->key, "arq_msx_bios") ? "open" : !strcmp(v->key, "arq_msx_model") ? "msx2" : NULL;
		return v->value;
	}
	return command == RETRO_ENVIRONMENT_SET_PIXEL_FORMAT;
}

static void video(const void* data, unsigned width, unsigned height, size_t pitch) { (void) data, (void) width, (void) height, (void) pitch; }
static void sample(int16_t left, int16_t right) { (void) left, (void) right; }
static size_t batch(const int16_t* data, size_t frames) { (void) data; return frames; }
static void poll(void) {}
static int16_t state(unsigned port, unsigned device, unsigned index, unsigned id) { (void) port, (void) device, (void) index, (void) id; return 0; }

#define SYM(name) __typeof__(&name) const p_##name = (__typeof__(&name)) dlsym(core, #name)

int main(int argc, char** argv) {
	void* const core = argc == 3 ? dlopen(argv[1], RTLD_NOW) : NULL;
	if (!core) {
		return 2;
	}
	SYM(retro_set_environment);
	SYM(retro_set_video_refresh);
	SYM(retro_set_audio_sample);
	SYM(retro_set_audio_sample_batch);
	SYM(retro_set_input_poll);
	SYM(retro_set_input_state);
	SYM(retro_init);
	SYM(retro_load_game);
	SYM(retro_run);
	SYM(retro_serialize_size);
	SYM(retro_serialize);
	SYM(retro_unserialize);
	p_retro_set_environment(environment);
	p_retro_init();
	p_retro_set_video_refresh(video);
	p_retro_set_audio_sample(sample);
	p_retro_set_audio_sample_batch(batch);
	p_retro_set_input_poll(poll);
	p_retro_set_input_state(state);
	struct retro_game_info const game = { argv[2], NULL, 0, NULL };
	if (!p_retro_load_game(&game)) {
		puts("not loaded");
		return 1;
	}
	for (int i = 0; i < 60; i++) {
		p_retro_run();
	}
	size_t const size = p_retro_serialize_size();
	uint8_t* const kept = malloc(size);
	if (!kept || !p_retro_serialize(kept, size)) {
		return 1;
	}
	// The blank disk's part in the state: this, and its image's CRC-32
	static const uint8_t now[] = { 'A', 'R', 'Q', 'D', 'I', 'S', 'K', '1', 0x4B, 0xE7, 0xC9, 0x72 }, before[] = { 0x5F, 0x1E, 0x2B, 0xE4 };
	uint8_t* at = NULL;
	for (size_t i = 0; i + sizeof(now) <= size && !at; i++) {
		at = memcmp(kept + i, now, sizeof(now)) ? NULL : kept + i + 8;
	}
	if (!at) {
		puts("no blank disk in the state");
		return 1;
	}
	memcpy(at, before, sizeof(before));
	bool const old = p_retro_unserialize(kept, size);
	at[0]++;
	bool const another = p_retro_unserialize(kept, size);
	printf("1.0's blank disk: %s; another disk: %s\n", old ? "taken" : "refused", another ? "taken" : "refused");
	return !old || another;
}
