/* Copyright (c) 2026 Magnominus
 *
 * SPDX-License-Identifier: GPL-2.0-or-later */

// msxdebug: a debugger, and what runs scripts: the whole core with a prompt between any two instructions.
// docs/DEBUGGER.md says how it's used, "help" what there is. The machine is built a second time for it, with
// MSX_DEBUG, which has the processors tell of what they do (src/msx/machine.h): the core itself has none of that.
//
// The prompt is inside the hook called before each instruction, so the machine can be stopped anywhere in a frame.
#include "libretro.h"
#include "msx/machine.h"
#include "z80dis.h"

#include <ctype.h>
#include <setjmp.h>
#include <signal.h>
#include <stdarg.h>
#include <stdlib.h>
#include <time.h>
#include <unistd.h>

static struct Msx* o;          // the machine, from the first hook on
static struct Z80* cpu;        // whichever processor runs
static unsigned frame;
static jmp_buf toFrames;       // out of the machine, to what can only be done between frames
enum { NOTHING = 1, RESET, LOAD, QUIT };
static char loadPath[1024], savePath[1024];
static int status;             // what the program returns

// --- The frontend

enum { VARIABLES = 128, PICTURE = 1024 * 512 };
static struct { char key[64], value[64]; bool given; } variables[VARIABLES];
static int variableCount;
static const char* systemFolder;
static const char* saveFolder;
static uint16_t picture[PICTURE];
static unsigned pictureWidth, pictureHeight;
static unsigned keyUntil[RETROK_LAST], padUntil[16];  // held before this frame
static char typing[1024];
static unsigned typed, typedFrom;
enum { TYPE_EVERY = 8, TYPE_HELD = 4 };

static void setVariable(const char* key, size_t keyLength, const char* value, size_t length, bool given) {
	int i = 0;
	while (i < variableCount && (strlen(variables[i].key) != keyLength || strncmp(variables[i].key, key, keyLength))) {
		i++;
	}
	if (i == VARIABLES || (i < variableCount && variables[i].given && !given)) {
		return;
	}
	variableCount += i == variableCount;
	snprintf(variables[i].key, sizeof(variables[i].key), "%.*s", (int) keyLength, key);
	snprintf(variables[i].value, sizeof(variables[i].value), "%.*s", (int) length, value);
	variables[i].given = given;
}

static void coreSays(enum retro_log_level level, const char* format, ...) {
	va_list args;
	va_start(args, format);
	if (level >= RETRO_LOG_INFO) {
		vprintf(format, args);
	}
	va_end(args);
}

static bool environment(unsigned cmd, void* data) {
	switch (cmd) {
	case RETRO_ENVIRONMENT_SET_PIXEL_FORMAT:
		return *(const enum retro_pixel_format*) data == RETRO_PIXEL_FORMAT_RGB565;
	case RETRO_ENVIRONMENT_GET_LOG_INTERFACE:
		((struct retro_log_callback*) data)->log = coreSays;
		return true;
	case RETRO_ENVIRONMENT_SET_MESSAGE:
		printf("%s\n", ((const struct retro_message*) data)->msg);
		return true;
	case RETRO_ENVIRONMENT_GET_SYSTEM_DIRECTORY:
		*(const char**) data = systemFolder;
		return systemFolder != NULL;
	case RETRO_ENVIRONMENT_GET_SAVE_DIRECTORY:
		*(const char**) data = saveFolder;
		return saveFolder != NULL;
	case RETRO_ENVIRONMENT_SET_VARIABLES:
		// "What it is; default|another"
		for (const struct retro_variable* v = data; v->key; v++) {
			const char* const value = v->value ? strstr(v->value, "; ") : NULL;
			if (value) {
				setVariable(v->key, strlen(v->key), value + 2, strcspn(value + 2, "|"), false);
			}
		}
		return true;
	case RETRO_ENVIRONMENT_GET_VARIABLE: {
		struct retro_variable* const v = data;
		for (int i = 0; i < variableCount; i++) {
			if (!strcmp(variables[i].key, v->key)) {
				v->value = variables[i].value;
				return true;
			}
		}
		v->value = NULL;
		return false;
	}
	default:
		return false;
	}
}

// The MSX2's clock starts at the same time in every run, for all of it to go the same way, unless it's asked for the real one
static bool realTime;

time_t debugTime(void);
time_t debugTime(void) {
	struct tm first = { .tm_year = 90, .tm_mday = 1, .tm_isdst = -1 };
	return realTime ? time(NULL) : mktime(&first);
}

static void videoFrame(const void* data, unsigned width, unsigned height, size_t pitch) {
	if (data && (size_t) width * height <= PICTURE) {
		pictureWidth = width, pictureHeight = height;
		for (unsigned y = 0; y < height; y++) {
			memcpy(picture + y * width, (const uint8_t*) data + y * pitch, width * sizeof(*picture));
		}
	}
}

static size_t audioFrames(const int16_t* data, size_t frames) {
	(void) data;
	return frames;
}

static void inputPoll(void) {}

// The key a character is typed with on the international keyboard, and whether Shift is held
static unsigned keyFor(char c, bool* shift) {
	static const char shifted[] = "!1@2#3$4%5^6&7*8(9)0_-+=|\\{[}]:;\"'~`<,>.?/";
	*shift = isupper((unsigned char) c);
	for (const char* s = shifted; *s; s += 2) {
		if (c == s[0]) {
			*shift = true;
			return (unsigned char) s[1];
		}
	}
	return c == '\n' ? RETROK_RETURN : (unsigned) tolower((unsigned char) c);
}

static int16_t inputState(unsigned port, unsigned device, unsigned index, unsigned id) {
	(void) index;
	if (device == RETRO_DEVICE_JOYPAD) {
		return !port && id < 16 && frame < padUntil[id];
	}
	if (device != RETRO_DEVICE_KEYBOARD || id >= RETROK_LAST) {
		return 0;
	}
	if (frame < keyUntil[id]) {
		return 1;
	}
	unsigned const at = (frame - typedFrom) / TYPE_EVERY, into = (frame - typedFrom) % TYPE_EVERY;
	if (at < typed) {
		bool shift;
		unsigned const key = keyFor(typing[at], &shift);
		// (Shift goes down before the key and up after it)
		return id == RETROK_LSHIFT ? shift && into < TYPE_HELD + 2 : id == key && into >= 1 && into < 1 + TYPE_HELD;
	}
	return 0;
}

static void mistake(const char* format, ...);

// --- Numbers, registers and symbols

enum { SYMBOLS = 16384 };
static struct Symbol { char name[48]; uint16_t value; } symbols[SYMBOLS];
static int symbolCount;
static uint16_t accessAt;   // the last watched access, for conditions
static uint8_t accessValue;
static const char* wrong;   // what's wrong with the expression

static uint8_t flags(const struct Z80* z) {
	return (uint8_t) (z->cf | z->nf << 1 | z->pf << 2 | z->xf << 3 | z->hf << 4 | z->yf << 5 | z->zf << 6 | z->sf << 7);
}

static void setFlags(struct Z80* z, uint8_t f) {
	z->cf = f & 1, z->nf = f >> 1 & 1, z->pf = f >> 2 & 1, z->xf = f >> 3 & 1;
	z->hf = f >> 4 & 1, z->yf = f >> 5 & 1, z->zf = f >> 6 & 1, z->sf = f >> 7;
}


static unsigned slotOf(uint16_t address) {
	return o->m.portA >> (address >> 14) * 2 & 3;
}

// What's at an address, without the machine noticing. Where ROM shares its 8 KB with registers it's read as the
// processor would, but not where only looking at a register may change something: that's FF
static uint8_t peek(uint16_t address) {
	unsigned const at = address & 0x3FFF, slot = slotOf(address);
	if (o->readFrom[address >> 13] && address != 0xFFFF) {
		return o->readFrom[address >> 13][address & 0x1FFF];
	}
	if (address != 0xFFFF && (at >= 0x3FF0 || (at >= 0x3FB8 && at < 0x3FC0))) {
		return 0xFF;
	}
	for (int i = 0; i < 2 && (slot == 1 || slot == 2); i++) {
		enum CartType const type = o->cart[i].type;
		if (type == CART_SCRAMBLED || (type == CART_IDE && address >= 0x7C00 && address < 0x7F00) || cartSccAt(&o->cart[i], &o->m.cart[i], address)) {
			return 0xFF;
		}
	}
	return msxReadSlow(o, address);
}

// A register by name, read, or written with to
static bool reg(const char* name, int64_t* v, bool to) {
	struct { const char* name; union Z80Pair* pair; } const pairs[] = {
		{ "af", &cpu->af }, { "bc", &cpu->bc }, { "de", &cpu->de }, { "hl", &cpu->hl }, { "ix", &cpu->ix }, { "iy", &cpu->iy }, { "ir", &cpu->ir },
		{ "af'", &cpu->af_ }, { "bc'", &cpu->bc_ }, { "de'", &cpu->de_ }, { "hl'", &cpu->hl_ },
	};
	size_t const length = strlen(name);
	// (F is made from the flags kept apart, and put back as it was for a state to be the same)
	uint8_t const kept = cpu->af.byte.lo;
	cpu->af.byte.lo = flags(cpu);
	union Z80Pair* pair = NULL;
	int half = -1;
	for (unsigned i = 0; i < sizeof(pairs) / sizeof(*pairs); i++) {
		const char* const p = pairs[i].name;
		if (!strcasecmp(name, p)) {
			pair = pairs[i].pair;
		} else if (length == 1 && i != 4 && i != 5 && i < 7 && (tolower((unsigned char) *name) == p[0] || tolower((unsigned char) *name) == p[1])) {
			pair = pairs[i].pair, half = tolower((unsigned char) *name) == p[0];
		} else if (length == 3 && (i == 4 || i == 5) && !strncasecmp(name, p, 2) && strchr("hlHL", name[2])) {
			pair = pairs[i].pair, half = tolower((unsigned char) name[2]) == 'h';
		}
	}
	if (pair) {
		if (to) {
			half < 0 ? (void) (pair->word = (uint16_t) *v) : half ? (void) (pair->byte.hi = (uint8_t) *v) : (void) (pair->byte.lo = (uint8_t) *v);
			setFlags(cpu, cpu->af.byte.lo);
		}
		*v = half < 0 ? pair->word : half ? pair->byte.hi : pair->byte.lo;
	}
	cpu->af.byte.lo = kept;
	if (pair) {
		return true;
	}
	uint16_t* const word = !strcasecmp(name, "sp") ? &cpu->sp : !strcasecmp(name, "pc") ? &cpu->pc : NULL;
	if (word) {
		if (to) {
			*word = (uint16_t) *v;
			// (Halted, it goes on from there too)
			cpu->halt = word == &cpu->pc ? 0 : cpu->halt;
		}
		*v = *word;
		return true;
	}
	uint8_t* const byte = !strcasecmp(name, "iff") ? &cpu->iff1 : !strcasecmp(name, "im") ? &cpu->im : NULL;
	if (byte) {
		if (to) {
			*byte = (uint8_t) *v;
			cpu->iff2 = cpu->iff1;
		}
		*v = *byte;
		return true;
	}
	return false;
}

static unsigned subslotOf(uint16_t address) {
	unsigned const slot = slotOf(address), all = slot == 3 && o->msx2 ? o->m2.subslots : slot == 0 && o->turbo ? o->t.subslots : 0;
	return all >> (address >> 14) * 2 & 3;
}

static bool number(const char* s, int64_t* v) {
	// Hexadecimal, however it's marked; decimal after a full stop
	int const base = *s == '.' ? 10 : 16;
	s += *s == '.' || *s == '$' || *s == '#' ? 1 : s[0] == '0' && (s[1] == 'x' || s[1] == 'X') ? 2 : 0;
	char* end;
	if (!isxdigit((unsigned char) *s)) {
		return false;
	}
	*v = strtoll(s, &end, base);
	return !*end || (base == 16 && (*end == 'h' || *end == 'H') && !end[1]);
}

// The last instructions
enum { HISTORY = 4096 };
static struct Past { uint16_t pc; uint8_t bytes[4]; } history[HISTORY];
static unsigned past;

static bool named(const char* name, int64_t* v) {
	if (reg(name, v, false)) {
		return true;
	}
	int64_t const own[] = { frame, accessAt, accessValue, slotOf(cpu->pc), subslotOf(cpu->pc), o->m.clock,
		past ? history[(past - 1) % HISTORY].pc : cpu->pc };
	static const char* const names[] = { "frame", "addr", "value", "slot", "sub", "clock", "from" };
	for (unsigned i = 0; i < sizeof(own) / sizeof(*own); i++) {
		if (!strcmp(name, names[i])) {
			*v = own[i];
			return true;
		}
	}
	for (int i = 0; i < symbolCount; i++) {
		if (!strcmp(name, symbols[i].name)) {
			*v = symbols[i].value;
			return true;
		}
	}
	return number(name, v);
}

static void spaces(const char** s) {
	*s += strspn(*s, " \t");
}

static int64_t expression(const char** s, int level);

static int64_t term(const char** s) {
	spaces(s);
	char const c = *(*s)++;
	if (c == '(' || c == '[' || c == '{') {
		int64_t const v = expression(s, 0);
		spaces(s);
		if (*(*s) != (c == '(' ? ')' : c == '[' ? ']' : '}')) {
			wrong = "a bracket isn't closed";
			return 0;
		}
		(*s)++;
		uint16_t const at = (uint16_t) v;
		return c == '(' ? v : c == '[' ? peek(at) : peek(at) | peek((uint16_t) (at + 1)) << 8;
	}
	if (c == '!' || c == '-' || c == '~') {
		int64_t const v = term(s);
		return c == '!' ? !v : c == '-' ? -v : ~v;
	}
	(*s)--;
	char name[64];
	size_t length = 0;
	while (length < sizeof(name) - 1 && (isalnum((unsigned char) **s) || (**s && strchr("_.$#'@?", **s)))) {
		name[length++] = *(*s)++;
	}
	name[length] = 0;
	int64_t v = 0;
	if (!length || !named(name, &v)) {
		static char message[96];
		snprintf(message, sizeof(message), length ? "what is %s?" : "something is missing", name);
		wrong = message;
	}
	return v;
}

static int64_t expression(const char** s, int level) {
	// From the loosest to the tightest, the longer of two that start alike first
	static const struct { const char* sign; int level; } signs[] = {
		{ "||", 0 }, { "&&", 1 }, { "==", 5 }, { "!=", 5 }, { "<=", 6 }, { ">=", 6 }, { "<<", 7 }, { ">>", 7 }, { "|", 2 }, { "^", 3 }, { "&", 4 },
		{ "=", 5 }, { "<", 6 }, { ">", 6 }, { "+", 8 }, { "-", 8 }, { "*", 9 }, { "/", 9 }, { "%", 9 },
	};
	int64_t a = term(s);
	for (;;) {
		spaces(s);
		unsigned const count = sizeof(signs) / sizeof(*signs);
		unsigned i = 0;
		while (i < count && strncmp(*s, signs[i].sign, strlen(signs[i].sign))) {
			i++;
		}
		if (wrong || i == count || signs[i].level < level) {
			return a;
		}
		*s += strlen(signs[i].sign);
		int64_t const b = expression(s, signs[i].level + 1);
		switch (i) {
		case 0: a = a || b; break;
		case 1: a = a && b; break;
		case 2: case 11: a = a == b; break;
		case 3: a = a != b; break;
		case 4: a = a <= b; break;
		case 5: a = a >= b; break;
		case 6: a = (int64_t) ((uint64_t) a << (b & 63)); break;
		case 7: a = a >> (b & 63); break;
		case 8: a |= b; break;
		case 9: a ^= b; break;
		case 10: a &= b; break;
		case 12: a = a < b; break;
		case 13: a = a > b; break;
		case 14: a += b; break;
		case 15: a -= b; break;
		case 16: a = (int64_t) ((uint64_t) a * (uint64_t) b); break;
		default:
			if (!b) {
				wrong = "it divides by nothing";
				return 0;
			}
			a = b == -1 ? (i == 17 ? -a : 0) : i == 17 ? a / b : a % b;
			break;
		}
	}
}

static int64_t value(const char** s) {
	wrong = NULL;
	return expression(s, 0);
}

static const char* symbolAt(uint16_t address) {
	for (int i = 0; i < symbolCount; i++) {
		if (symbols[i].value == address) {
			return symbols[i].name;
		}
	}
	return NULL;
}

// The assemblers' lists of symbols: a line with a name and a number in it, "name: equ 1234h", "1234 name" or
// "DEF name 0x1234"
static void loadSymbols(const char* path) {
	FILE* const f = fopen(path, "r");
	if (!f) {
		mistake("%s can't be opened", path);
		return;
	}
	char line[512];
	int const before = symbolCount;
	while (fgets(line, sizeof(line), f) && symbolCount < SYMBOLS) {
		line[strcspn(line, ";\r\n")] = 0;
		const char* name = NULL;
		int64_t v = -1;
		for (char* word = strtok(line, " \t=:,"); word; word = strtok(NULL, " \t=:,")) {
			int64_t n;
			char* const bank = strchr(word, ':');
			if (v < 0 && number(bank ? bank + 1 : word, &n) && (isdigit((unsigned char) *word) || *word == '$' || *word == '#' || name || strlen(word) == 4)) {
				v = n;
			} else if (!name && strcasecmp(word, "equ") && strcasecmp(word, "def") && (isalpha((unsigned char) *word) || strchr("_.@?", *word))) {
				name = word;
			}
		}
		if (name && v >= 0) {
			snprintf(symbols[symbolCount].name, sizeof(symbols->name), "%s", name);
			symbols[symbolCount++].value = (uint16_t) v;
		}
	}
	fclose(f);
	printf("%d symbols\n", symbolCount - before);
}

// --- What stops it

enum { STOPS = 64, ON_RUN = 4 };  // (after machine.h's four kinds of access)
static struct Stop {
	int number, what;  // number 0: none
	uint16_t from, to;
	bool once;
	char condition[128], then[256];
} stops[STOPS];
static int stopNumber;
static uint8_t stopKinds[0x10000];  // which kinds there are at an address, in bits
static bool stopped;                // before the next instruction
static char reason[128];
static const char* then;            // and the commands of what stopped it
static volatile sig_atomic_t interrupted;

enum Run { RUN_ON, RUN_STEPS, RUN_OVER, RUN_OUT };
static enum Run run = RUN_STEPS;
static unsigned runSteps = 1, runFrame = ~0u;
static uint16_t runTo, runStack;
static bool wasReturn;  // the last instruction was a RET

// The run that a stop with commands of its own broke into: a "c" among them goes on with it
static struct Broken {
	bool is;
	enum Run run;
	unsigned steps, frame;
	uint16_t to, stack;
} broken;

static FILE* trace;
static uint64_t instructions;

static void stopsChanged(void) {
	memset(stopKinds, 0, sizeof(stopKinds));
	for (int i = 0; i < STOPS; i++) {
		for (unsigned at = stops[i].from; stops[i].number && at <= stops[i].to; at++) {
			stopKinds[at] |= (uint8_t) (1 << stops[i].what);
		}
	}
}

static void checkStops(int what, uint16_t address) {
	static const char* const names[] = { "read", "write", "in", "out", "breakpoint" };
	for (int i = 0; i < STOPS && !stopped; i++) {
		struct Stop* const s = &stops[i];
		if (!s->number || s->what != what || address < s->from || address > s->to) {
			continue;
		}
		if (*s->condition) {
			const char* c = s->condition;
			if (!value(&c) && !wrong) {
				continue;
			}
		}
		stopped = true;
		if (what == ON_RUN) {
			snprintf(reason, sizeof(reason), "%s %d", names[what], s->number);
		} else {
			snprintf(reason, sizeof(reason), "%d: %s %0*Xh, %02Xh, by the instruction at %04Xh", s->number, names[what], what < DEBUG_IN ? 4 : 2, address,
				accessValue, history[(past - 1) % HISTORY].pc);
		}
		static char commands[sizeof(s->then)];
		memcpy(commands, s->then, sizeof(commands));
		then = *commands ? commands : NULL;
		if (s->once) {
			s->number = 0;
			stopsChanged();
		}
	}
}

void debugAccess(struct Msx* machine, int what, uint16_t address, uint8_t v) {
	(void) machine;
	if (__builtin_expect(stopKinds[address] >> what & 1, 0) && cpu) {
		// (An instruction reading its own bytes isn't told of)
		if (what == DEBUG_READ && past && (uint16_t) (address - history[(past - 1) % HISTORY].pc) < 4) {
			return;
		}
		accessAt = address, accessValue = v;
		checkStops(what, address);
	}
}

static void showRegisters(void) {
	uint8_t const f = flags(cpu);
	char letters[9] = "SZ5H3PNC";
	for (int i = 0; i < 8; i++) {
		letters[i] = f >> (7 - i) & 1 ? letters[i] : '-';
	}
	printf("af %02X%02X bc %04X de %04X hl %04X ix %04X iy %04X sp %04X  %s\n", cpu->af.byte.hi, f, cpu->bc.word, cpu->de.word, cpu->hl.word, cpu->ix.word,
		cpu->iy.word, cpu->sp, letters);
	printf("af'%04X bc'%04X de'%04X hl'%04X i %02X r %02X im %u %s  frame %u, clock %d%s\n", cpu->af_.word, cpu->bc_.word, cpu->de_.word, cpu->hl_.word,
		cpu->ir.byte.hi, cpu->ir.byte.lo, cpu->im, cpu->iff1 ? "ei" : "di", frame, o->m.clock, o->turbo && o->t.fast ? ", R800" : "");
}

static int showBytes(FILE* f, uint16_t at, const uint8_t bytes[4]) {
	char text[64];
	int const size = z80Disassemble(bytes, at, text, sizeof(text));
	fprintf(f, "%04X  ", at);
	for (int i = 0; i < 4; i++) {
		i < size ? fprintf(f, "%02X ", bytes[i]) : fprintf(f, "   ");
	}
	fprintf(f, " %s", text);
	// The symbol for its address
	const char* const h = strstr(text, "h");
	for (const char* p = text; h && *p; p++) {
		unsigned address;
		int length = 0;
		if ((p == text || !isxdigit((unsigned char) p[-1])) && sscanf(p, "%4x%n", &address, &length) == 1 && length == 4 && p[4] == 'h') {
			const char* const name = symbolAt((uint16_t) address);
			name ? fprintf(f, "  ; %s", name) : 0;
			break;
		}
	}
	fputc('\n', f);
	return size;
}

static uint16_t showInstruction(uint16_t at) {
	uint8_t bytes[4];
	for (unsigned i = 0; i < 4; i++) {
		bytes[i] = peek((uint16_t) (at + i));
	}
	const char* const name = symbolAt(at);
	if (name) {
		printf("%s:\n", name);
	}
	return (uint16_t) (at + showBytes(stdout, at, bytes));
}

static void prompt(void);

void debugInstruction(struct Msx* machine) {
	o = machine;
	cpu = o->turbo && o->t.fast ? &o->t.cpu : &o->m.cpu;
	uint16_t const pc = cpu->pc;
	struct Past* const now = &history[past % HISTORY];
	if (interrupted) {
		interrupted = 0;
		stopped = true;
		snprintf(reason, sizeof(reason), "stopped");
	}
	if (!stopped && stopKinds[pc] >> ON_RUN & 1) {
		checkStops(ON_RUN, pc);
	}
	if (!stopped) {
		stopped = (run == RUN_STEPS && !--runSteps) || (run == RUN_OVER && pc == runTo && cpu->sp >= runStack) ||
			(run == RUN_OUT && wasReturn && cpu->sp > runStack) || frame >= runFrame;
		*reason = 0;
		then = NULL;
	}
	if (stopped) {
		prompt();
		stopped = false;
	}
	// (Once it has gone past the prompt, where it or what's there may have been changed)
	now->pc = cpu->pc;
	for (unsigned i = 0; i < 4; i++) {
		now->bytes[i] = peek((uint16_t) (now->pc + i));
	}
	uint8_t const op = now->bytes[0];
	wasReturn = op == 0xC9 || (op & 0xC7) == 0xC0 || (op == 0xED && (now->bytes[1] & 0xC7) == 0x45);
	past++;
	instructions++;
	if (trace) {
		fprintf(trace, "%u %d af %02X%02X bc %04X de %04X hl %04X ix %04X iy %04X sp %04X  ", frame, o->m.clock, cpu->af.byte.hi, flags(cpu), cpu->bc.word,
			cpu->de.word, cpu->hl.word, cpu->ix.word, cpu->iy.word, cpu->sp);
		showBytes(trace, now->pc, now->bytes);
	}
}

// --- The commands

// Where they come from: files and lines, the last first
enum { SOURCES = 32 };
static struct Source {
	FILE* file;
	char* text;      // or this, times over
	const char* at;
	int64_t times;
} sources[SOURCES];
static int sourceCount;

static bool addSource(FILE* file, const char* text, int64_t times) {
	// (Those with nothing left first, or a stop's commands that go on would pile up)
	while (sourceCount && !sources[sourceCount - 1].file && !*sources[sourceCount - 1].at && sources[sourceCount - 1].times <= 1) {
		free(sources[--sourceCount].text);
	}
	if (sourceCount == SOURCES) {
		printf("too many commands inside others\n");
		file && file != stdin ? (void) fclose(file) : (void) 0;
		return false;
	}
	char* const copy = text ? strdup(text) : NULL;
	sources[sourceCount++] = (struct Source) { file, copy, copy, times };
	return true;
}

static bool byHand(void) {
	return isatty(STDIN_FILENO) && sourceCount && sources[sourceCount - 1].file == stdin;
}

// A command that can't be done. A script with a mistake in it doesn't go on
static void mistake(const char* format, ...) {
	va_list args;
	va_start(args, format);
	vprintf(format, args);
	va_end(args);
	printf("\n");
	bool script = !isatty(STDIN_FILENO);
	for (int i = 0; i < sourceCount; i++) {
		script |= sources[i].file && sources[i].file != stdin;
	}
	if (script) {
		status = 2;
		longjmp(toFrames, QUIT);
	}
}

// The next line, or false at the end of them all
static bool nextLine(char* line, size_t room) {
	while (sourceCount) {
		struct Source* const s = &sources[sourceCount - 1];
		if (s->file) {
			if (byHand()) {
				printf("> ");
			}
			fflush(stdout);
			if (fgets(line, (int) room, s->file)) {
				line[strcspn(line, "\r\n")] = 0;
				return true;
			}
			if (interrupted && s->file == stdin) {
				interrupted = 0;
				clearerr(stdin);
				continue;
			}
			if (s->file != stdin) {
				fclose(s->file);
			}
		} else {
			if (!*s->at && --s->times > 0) {
				s->at = s->text;
			}
			if (*s->at) {
				size_t const length = strcspn(s->at, "\n");
				snprintf(line, room, "%.*s", (int) length, s->at);
				s->at += length + (s->at[length] == '\n');
				return true;
			}
			free(s->text);
		}
		sourceCount--;
	}
	return false;
}

static const char help[] =
	"Addresses and values are hexadecimal (4010, 4010h, $4010; $a where a is the register), .100 is decimal, and so is a\n"
	"count. An expression has registers (a, hl, af', ixh, iff), symbols, [address] for a byte there and {address} for a\n"
	"word, frame, slot and sub (the slot of pc), from (the instruction before this one), and C's operators. After a watch,\n"
	"addr and value are what it saw.\n"
	"\n"
	"  s [count]              step instructions            n          over a call or a repeat\n"
	"  c [frames]             go on, at most so long       out        until this routine returns\n"
	"  go ADDRESS             go on until there\n"
	"  b ADDRESS [if EXPR]    breakpoint                   bl         list all of them\n"
	"  w, r, rw A[:B] [if]    watch writes, reads, both    bd N|all   delete\n"
	"  out, in PORT[:B] [if]  watch a port                 do N COMMANDS    run them each time N stops it\n"
	"  regs                   registers                    set REG EXPR\n"
	"  d [address] [count]    disassemble                  back [count]     the instructions before\n"
	"  m [address] [bytes]    memory                       e ADDRESS BYTES  change it\n"
	"  v [address] [bytes]    video memory                 find BYTES       look for them in memory\n"
	"  vdp                    the video chip               slots            what's where in memory\n"
	"  p EXPR                 print                        sym FILE         an assembler's symbols\n"
	"  key NAME [frames]      press a key                  pad BUTTON [frames]\n"
	"  type \"TEXT\\n\"          type                         shot FILE.ppm    the last picture\n"
	"  save, load FILE        a state                      reset\n"
	"  trace FILE|off         write every instruction down\n"
	"  if EXPR COMMANDS       repeat COUNT COMMANDS        run FILE         a script\n"
	"  echo TEXT              expect EXPR (or it ends, failed)               q [status]\n"
	"Commands go on a line with ; between them. An empty line does the last step again.\n";

static bool word(const char** s, char* to, size_t room) {
	spaces(s);
	size_t const length = strcspn(*s, " \t");
	snprintf(to, room, "%.*s", (int) length, *s);
	*s += length;
	spaces(s);
	return length > 0;
}

static bool count(const char** s, int64_t* v) {
	spaces(s);
	if (!isdigit((unsigned char) **s)) {
		return false;
	}
	*v = strtoll(*s, (char**) s, 10);
	spaces(s);
	return true;
}

static void dump(const uint8_t* from, size_t size, uint32_t at, int64_t bytes) {
	for (int64_t i = 0; i < bytes; i += 16) {
		char text[17] = "";
		printf("%04X ", at);
		for (int n = 0; n < 16; n++) {
			if (i + n >= bytes) {
				printf("   ");
				continue;
			}
			uint8_t const v = from ? from[(at + (unsigned) n) % size] : peek((uint16_t) (at + (unsigned) n));
			printf(" %02X", v);
			text[n] = v >= 32 && v < 127 ? (char) v : '.';
			text[n + 1] = 0;
		}
		printf("  %s\n", text);
		at = (uint32_t) ((at + 16) % (from ? size : 0x10000));
	}
}

static void showVdp(void) {
	if (!o->msx2) {
		const struct Tms9918* const v = &o->m.vdp;
		printf("mode %u, display %s, interrupt %s; line %u\n", v->io.videoMode, v->dac.io.displayEnable ? "on" : "off", v->irqFrame.enable ? "on" : "off",
			v->io.vcounter);
		printf("names %04X colours %04X patterns %04X; sprites %04X, their patterns %04X, %s%s\n", v->background.io.nameTableAddress << 10,
			v->background.io.colorTableAddress << 6, v->background.io.patternTableAddress << 11, v->sprite.io.attributeTableAddress << 7,
			v->sprite.io.patternTableAddress << 11, v->sprite.io.size ? "16x16" : "8x8", v->sprite.io.zoom ? ", doubled" : "");
		printf("text %u on %u; the address is %04X\n", v->dac.io.colorForeground, v->dac.io.colorBackground, v->io.controlValue & 0x3FFF);
		return;
	}
	const struct V9938* const v = &o->m2.vdp;
	for (int i = 0; i < 32; i++) {
		printf("%sr%-2d %02X%s", i % 8 ? "  " : "", i, v->reg[i], i % 8 == 7 ? "\n" : "");
	}
	printf("palette (red, green, blue):");
	for (int i = 0; i < 16; i++) {
		printf(" %u%u%u", v->palette[i] >> 4 & 7, v->palette[i] >> 8 & 7, v->palette[i] & 7);
	}
	printf("\nline %u; the address is %05X\n", v->line, (unsigned) (v->reg[14] & 7) << 14 | v->pointer);
	printf("%s\n", o->m.irq ? "an interrupt is waiting" : "no interrupt");
}

static void showSlots(void) {
	for (unsigned page = 0; page < 4; page++) {
		uint16_t const at = (uint16_t) (page << 14);
		unsigned const slot = slotOf(at);
		printf("%04X-%04X  slot %u", at, at + 0x3FFF, slot);
		if ((slot == 3 && o->msx2) || (slot == 0 && o->turbo)) {
			printf("-%u", subslotOf(at));
		}
		for (unsigned block = page * 2; block < page * 2 + 2; block++) {
			if (o->msx2 && o->writeTo[block] && slot == 3) {
				printf("  RAM %u", o->m2.segment[page]);
				break;
			}
			printf("  %s", o->writeTo[block] ? "RAM" : o->readFrom[block] ? "ROM" : "none, or registers");
		}
		printf("\n");
	}
	for (int i = 0; i < 2; i++) {
		if (o->cart[i].type != CART_NONE) {
			const struct CartState* const s = &o->m.cart[i];
			printf("cartridge %d: %s, banks %02X %02X %02X %02X\n", i + 1, cartTypeName(o->cart[i].type), s->bank[0], s->bank[1], s->bank[2], s->bank[3]);
		}
	}
}

static unsigned keyNamed(const char* name) {
	static const struct { const char* name; unsigned key; } keys[] = {
		{ "return", RETROK_RETURN }, { "space", RETROK_SPACE }, { "esc", RETROK_ESCAPE }, { "tab", RETROK_TAB }, { "bs", RETROK_BACKSPACE },
		{ "shift", RETROK_LSHIFT }, { "ctrl", RETROK_LCTRL }, { "graph", RETROK_LALT }, { "code", RETROK_RALT }, { "caps", RETROK_CAPSLOCK },
		{ "stop", RETROK_END }, { "select", RETROK_F7 }, { "home", RETROK_HOME }, { "ins", RETROK_INSERT }, { "del", RETROK_DELETE },
		{ "up", RETROK_UP }, { "down", RETROK_DOWN }, { "left", RETROK_LEFT }, { "right", RETROK_RIGHT },
		{ "f1", RETROK_F1 }, { "f2", RETROK_F2 }, { "f3", RETROK_F3 }, { "f4", RETROK_F4 }, { "f5", RETROK_F5 },
	};
	for (unsigned i = 0; i < sizeof(keys) / sizeof(*keys); i++) {
		if (!strcasecmp(name, keys[i].name)) {
			return keys[i].key;
		}
	}
	return name[0] > ' ' && !name[1] ? (unsigned) tolower((unsigned char) *name) : 0;
}

static int padNamed(const char* name) {
	static const char* const buttons[16] = { "b", "y", "select", "start", "up", "down", "left", "right", "a", "x", "l", "r", "l2", "r2", "l3", "r3" };
	for (int i = 0; i < 16; i++) {
		if (!strcasecmp(name, buttons[i])) {
			return i;
		}
	}
	return -1;
}

static void shot(const char* path) {
	FILE* const f = *path ? fopen(path, "wb") : NULL;
	if (!f || !pictureWidth) {
		f ? (void) fclose(f) : (void) 0;
		mistake(f ? "there's no picture yet" : "that can't be written");
		return;
	}
	fprintf(f, "P6\n%u %u\n255\n", pictureWidth, pictureHeight);
	for (unsigned i = 0; i < pictureWidth * pictureHeight; i++) {
		unsigned const p = picture[i];
		uint8_t const rgb[3] = { (uint8_t) ((p >> 11) * 255 / 31), (uint8_t) ((p >> 5 & 63) * 255 / 63), (uint8_t) ((p & 31) * 255 / 31) };
		fwrite(rgb, 1, 3, f);
	}
	fclose(f);
	printf("%s, %u by %u\n", path, pictureWidth, pictureHeight);
}

static void addStop(const char* s, int what, int also, bool once) {
	struct Stop* stop = NULL;
	for (int i = STOPS; i--;) {
		stop = stops[i].number ? stop : &stops[i];
	}
	int64_t from = value(&s), to = from;
	spaces(&s);
	if (!wrong && *s == ':') {
		s++;
		to = value(&s);
		spaces(&s);
	}
	bool const conditional = !strncmp(s, "if ", 3);
	const char* const condition = conditional ? s + 3 : "";
	if (!wrong && conditional) {
		const char* c = condition;
		(void) value(&c);
		spaces(&c);
		wrong = wrong ? wrong : *c ? "the condition goes on past its end" : NULL;
	} else if (!wrong && *s) {
		wrong = "after the address only \"if\" can come";
	}
	int64_t const most = what == DEBUG_IN || what == DEBUG_OUT ? 0xFF : 0xFFFF;
	if (!wrong && (from < 0 || to < from || to > most)) {
		wrong = "there's no such address";
	}
	if (!stop || wrong) {
		mistake("%s", wrong ? wrong : "there are too many");
		return;
	}
	*stop = (struct Stop) { .number = ++stopNumber, .what = what, .from = (uint16_t) from, .to = (uint16_t) to, .once = once };
	snprintf(stop->condition, sizeof(stop->condition), "%s", condition);
	if (!once) {
		printf("%d\n", stop->number);
	}
	if (also >= 0) {
		char again[256];
		snprintf(again, sizeof(again), "%llx:%llx%s%s", (unsigned long long) from, (unsigned long long) to, conditional ? " if " : "", condition);
		addStop(again, also, -1, once);
	}
	stopsChanged();
}

static struct Stop* stopNumbered(int64_t n) {
	for (int i = 0; i < STOPS; i++) {
		if (stops[i].number && stops[i].number == n) {
			return &stops[i];
		}
	}
	mistake("there's none with that number");
	return NULL;
}

// A command that lets the machine go on returns true
static bool command(const char* s) {
	static uint16_t codeAt, memoryAt;
	static uint32_t videoAt;
	static bool codeSet;
	static uint64_t codeFor;
	char name[32], argument[1024];
	int64_t n = 0;
	const char* const whole = s;
	if (!word(&s, name, sizeof(name))) {
		return false;
	}
	bool const more = *s != 0;
#define IS(x) (!strcmp(name, x))
	if (IS("s") || IS("n") || IS("c") || IS("go") || (IS("out") && !more)) {
		struct Broken const old = broken;
		broken.is = false;
		run = RUN_ON;
		runFrame = ~0u;
		runStack = cpu->sp;
		if (IS("s")) {
			n = 1;
			(void) count(&s, &n);
			run = RUN_STEPS;
			runSteps = (unsigned) (n > 0 ? n : 1);
		} else if (IS("n")) {
			uint8_t const b[4] = { peek(cpu->pc), peek((uint16_t) (cpu->pc + 1)), peek((uint16_t) (cpu->pc + 2)), peek((uint16_t) (cpu->pc + 3)) };
			char text[64];
			int const size = z80Disassemble(b, cpu->pc, text, sizeof(text));
			bool const over = !strncmp(text, "call", 4) || !strncmp(text, "rst", 3) || !strncmp(text, "djnz", 4) || b[0] == 0x76 ||
				(b[0] == 0xED && b[1] >= 0xB0 && b[1] < 0xC0);
			run = over ? RUN_OVER : RUN_STEPS;
			runSteps = 1;
			runTo = (uint16_t) (cpu->pc + size);
		} else if (IS("out")) {
			run = RUN_OUT;
		} else if (IS("go")) {
			int const before = stopNumber;
			addStop(s, ON_RUN, -1, true);
			return stopNumber != before;
		} else if (more) {
			count(&s, &n) ? (void) (runFrame = frame + (unsigned) n) : (void) 0;
		} else if (old.is) {
			run = old.run, runSteps = old.steps, runFrame = old.frame, runTo = old.to, runStack = old.stack;
		}
		return true;
	}
	if (IS("help") || IS("h") || IS("?")) {
		printf("%s", help);
	} else if (IS("b")) {
		addStop(s, ON_RUN, -1, false);
	} else if (IS("w") || IS("r") || IS("rw")) {
		addStop(s, IS("r") ? DEBUG_READ : DEBUG_WRITE, IS("rw") ? DEBUG_READ : -1, false);
	} else if (IS("in") || IS("out")) {
		addStop(s, IS("in") ? DEBUG_IN : DEBUG_OUT, -1, false);
	} else if (IS("bl")) {
		static const char* const kinds[] = { "r", "w", "in", "out", "b" };
		for (int i = 0; i < STOPS; i++) {
			if (stops[i].number) {
				printf("%d  %s %X", stops[i].number, kinds[stops[i].what], stops[i].from);
				stops[i].to != stops[i].from ? printf(":%X", stops[i].to) : 0;
				printf("%s%s%s%s\n", *stops[i].condition ? " if " : "", stops[i].condition, *stops[i].then ? "  do " : "", stops[i].then);
			}
		}
	} else if (IS("bd")) {
		if (!strcmp(s, "all")) {
			memset(stops, 0, sizeof(stops));
		} else {
			struct Stop* const stop = count(&s, &n) ? stopNumbered(n) : NULL;
			stop ? (void) (stop->number = 0) : (void) 0;
		}
		stopsChanged();
	} else if (IS("do")) {
		struct Stop* const stop = count(&s, &n) ? stopNumbered(n) : NULL;
		stop ? (void) snprintf(stop->then, sizeof(stop->then), "%s", s) : (void) 0;
	} else if (IS("regs")) {
		showRegisters();
	} else if (IS("set")) {
		int64_t old;
		if (!word(&s, argument, sizeof(argument)) || !reg(argument, &old, false)) {
			mistake("which register?");
			return false;
		}
		s += *s == '=';
		n = value(&s);
		wrong ? mistake("%s", wrong) : (void) reg(argument, &n, true);
	} else if (IS("d")) {
		if (!codeSet || codeFor != instructions) {
			codeAt = cpu->pc, codeFor = instructions, codeSet = true;
		}
		if (more) {
			char at[128];
			word(&s, at, sizeof(at));
			const char* a = at;
			n = value(&a);
			if (wrong) {
				mistake("%s", wrong);
				return false;
			}
			codeAt = (uint16_t) n;
		}
		n = 12;
		(void) count(&s, &n);
		for (; n > 0; n--) {
			codeAt = showInstruction(codeAt);
		}
	} else if (IS("back")) {
		n = 12;
		(void) count(&s, &n);
		n = n > HISTORY - 1 ? HISTORY - 1 : n;
		for (n = (uint64_t) n > instructions ? (int64_t) instructions : n; n > 0; n--) {
			const struct Past* const p = &history[(past - (unsigned) n) % HISTORY];
			(void) showBytes(stdout, p->pc, p->bytes);
		}
	} else if (IS("m") || IS("v")) {
		bool const video = IS("v");
		size_t const size = o->msx2 ? sizeof(o->m2.vdp.vram) : sizeof(o->m.vdp.vram);
		if (more) {
			char at[128];
			word(&s, at, sizeof(at));
			const char* a = at;
			n = value(&a);
			if (wrong) {
				mistake("%s", wrong);
				return false;
			}
			video ? (void) (videoAt = (uint32_t) ((uint64_t) n % size)) : (void) (memoryAt = (uint16_t) n);
		}
		n = 128;
		(void) count(&s, &n);
		n = n > 0x20000 ? 0x20000 : n;
		if (video) {
			dump(o->msx2 ? o->m2.vdp.vram : o->m.vdp.vram, size, videoAt, n);
			videoAt = (uint32_t) ((videoAt + (uint64_t) n) % size);
		} else {
			dump(NULL, 0, memoryAt, n);
			memoryAt = (uint16_t) (memoryAt + n);
		}
	} else if (IS("e") || IS("find")) {
		uint8_t bytes[256];
		unsigned size = 0;
		int64_t at = 0;
		wrong = NULL;
		if (IS("e")) {
			word(&s, argument, sizeof(argument));
			const char* a = argument;
			at = value(&a);
		}
		while (!wrong && size < sizeof(bytes) && word(&s, argument, sizeof(argument))) {
			const char* a = argument;
			bytes[size++] = (uint8_t) value(&a);
		}
		if (wrong || !size) {
			mistake("%s", wrong ? wrong : "which bytes?");
			return false;
		}
		int found = 0;
		for (unsigned i = 0; IS("find") && i < 0x10000; i++) {
			unsigned same = 0;
			while (same < size && peek((uint16_t) (i + same)) == bytes[same]) {
				same++;
			}
			if (same == size && ++found <= 32) {
				printf("%04X\n", i);
			}
		}
		found > 32 ? printf("and %d more\n", found - 32) : 0;
		for (unsigned i = 0; IS("e") && i < size; i++) {
			// (The ROM can be changed too: what's loaded is a copy)
			uint16_t const a = (uint16_t) (at + i);
			uint8_t* const to = (uint8_t*) (uintptr_t) o->readFrom[a >> 13];
			to ? (void) (to[a & 0x1FFF] = bytes[i]) : mistake("%04X isn't memory", a);
		}
	} else if (IS("vdp")) {
		showVdp();
	} else if (IS("slots")) {
		showSlots();
	} else if (IS("p") || IS("expect")) {
		const char* e = s;
		n = value(&e);
		spaces(&e);
		if (wrong || *e) {
			mistake("%s", wrong ? wrong : "it goes on past its end");
			n = 0;
		} else if (IS("p")) {
			printf("%llXh  .%lld\n", (unsigned long long) n, (long long) n);
		}
		if (IS("expect") && !n) {
			printf("frame %u: it isn't so that %s\n", frame, s);
			status = 1;
			longjmp(toFrames, QUIT);
		}
	} else if (IS("sym")) {
		loadSymbols(s);
	} else if (IS("key") || IS("pad")) {
		word(&s, argument, sizeof(argument));
		n = 5;
		(void) count(&s, &n);
		unsigned const key = IS("key") ? keyNamed(argument) : 0;
		int const button = IS("pad") ? padNamed(argument) : -1;
		// (This frame's have been read already)
		key && key < RETROK_LAST ? (void) (keyUntil[key] = frame + 1 + (unsigned) n) : button >= 0 ? (void) (padUntil[button] = frame + 1 + (unsigned) n) :
			mistake("there's no such %s", IS("key") ? "key" : "button");
	} else if (IS("type")) {
		typed = 0;
		for (s += *s == '"'; *s && (*s != '"' || s[1]) && typed < sizeof(typing); s++) {
			bool const line = s[0] == '\\' && s[1] == 'n';
			typing[typed++] = line ? '\n' : *s;
			s += line;
		}
		typedFrom = frame + 1;
	} else if (IS("shot")) {
		shot(s);
	} else if (IS("save") && more) {
		snprintf(savePath, sizeof(savePath), "%s", s);
		printf("it's saved as this frame ends\n");
	} else if (IS("load") && more) {
		snprintf(loadPath, sizeof(loadPath), "%s", s);
		longjmp(toFrames, LOAD);
	} else if (IS("reset")) {
		longjmp(toFrames, RESET);
	} else if (IS("trace") && more) {
		trace ? (void) fclose(trace) : (void) 0;
		trace = strcmp(s, "off") ? fopen(s, "w") : NULL;
		if (!trace && strcmp(s, "off")) {
			mistake("that can't be written");
		}
	} else if (IS("if")) {
		n = value(&s);
		spaces(&s);
		wrong ? mistake("%s", wrong) : n ? (void) addSource(NULL, s, 1) : (void) 0;
	} else if (IS("repeat")) {
		if (count(&s, &n) && n > 0) {
			(void) addSource(NULL, s, n);
		}
	} else if (IS("run") && more) {
		FILE* const f = fopen(s, "r");
		f ? (void) addSource(f, NULL, 1) : mistake("%s can't be opened", s);
	} else if (IS("echo")) {
		printf("%s\n", s);
	} else if (IS("q")) {
		(void) count(&s, &n);
		status = (int) n;
		longjmp(toFrames, QUIT);
	} else {
		mistake("what is \"%s\"? (help tells what there is)", whole);
	}
	return false;
#undef IS
}

// The first command of a line, and the rest of it left for later. The ones that take commands take the whole line
static bool line(char* s) {
	const char* rest = s;
	char first[16];
	word(&rest, first, sizeof(first));
	if (*first == '/' || (*first == '-' && first[1] == '-')) {
		return false;  // (a comment)
	}
	if (strcmp(first, "do") && strcmp(first, "if") && strcmp(first, "repeat")) {
		bool quoted = false;
		for (char* p = s; *p; p++) {
			quoted ^= *p == '"';
			if (*p == ';' && !quoted) {
				*p = 0;
				if (p[1 + strspn(p + 1, " \t")] && !addSource(NULL, p + 1, 1)) {
					return false;
				}
				break;
			}
		}
	}
	for (size_t end = strlen(s); end && isspace((unsigned char) s[end - 1]);) {
		s[--end] = 0;
	}
	return command(s);
}

static void prompt(void) {
	static char last[1024];
	char text[1024];
	bool const quiet = then != NULL;
	if (*reason && !quiet) {
		printf("%s\n", reason);
	}
	broken = (struct Broken) { quiet, run, runSteps, runFrame, runTo, runStack };
	if (then) {
		(void) addSource(NULL, then, 1);
		then = NULL;
	} else if (*reason || (byHand())) {
		showRegisters();
		(void) showInstruction(cpu->pc);
	}
	for (;;) {
		bool const hand = byHand();
		if (!nextLine(text, sizeof(text))) {
			longjmp(toFrames, QUIT);
		}
		if (hand && !*text) {
			snprintf(text, sizeof(text), "%s", last);
		} else if (hand) {
			// (Only a step is worth doing again)
			bool const step = (*text == 's' || *text == 'n') && (!text[1] || text[1] == ' ');
			snprintf(last, sizeof(last), "%s", step ? text : "");
		}
		if (line(text)) {
			return;
		}
	}
}

// --- The frames

static void onInterrupt(int number) {
	(void) number;
	interrupted = 1;
}

static void* readAll(const char* path, size_t* size) {
	FILE* const f = fopen(path, "rb");
	if (!f) {
		return NULL;
	}
	fseek(f, 0, SEEK_END);
	long const length = ftell(f);
	rewind(f);
	void* data = length > 0 ? malloc((size_t) length) : NULL;
	if (data && fread(data, 1, (size_t) length, f) != (size_t) length) {
		free(data);
		data = NULL;
	}
	fclose(f);
	*size = data ? (size_t) length : 0;
	return data;
}

static void loadState(void) {
	size_t size;
	void* const data = readAll(loadPath, &size);
	printf(data && retro_unserialize(data, size) ? "loaded\n" : "that isn't a state of this\n");
	free(data);
}

static void saveState(void) {
	size_t const size = retro_serialize_size();
	void* const data = malloc(size);
	FILE* const f = data && retro_serialize(data, size) ? fopen(savePath, "wb") : NULL;
	bool good = f && fwrite(data, 1, size, f) == size;
	good = f && !fclose(f) && good;
	if (!good) {
		printf("%s couldn't be saved\n", savePath);
	}
	free(data);
	*savePath = 0;
}

static int usage(void) {
	fprintf(stderr, "msxdebug [-x script] [-s BIOS folder] [-w saves folder] [-o option=value]... [-t] [game]\n");
	return 2;
}

int main(int argc, char** argv) {
	const char* script = NULL;
	for (int c; (c = getopt(argc, argv, "x:s:w:o:th")) != -1;) {
		switch (c) {
		case 'x': script = optarg; break;
		case 's': systemFolder = optarg; break;
		case 'w': saveFolder = optarg; break;
		case 't': realTime = true; break;
		case 'o': {
			size_t const length = strcspn(optarg, "=");
			if (!optarg[length]) {
				return usage();
			}
			setVariable(optarg, length, optarg + length + 1, strlen(optarg + length + 1), true);
			break;
		}
		default: return usage();
		}
	}
	// (What it has said is there even if it's killed)
	setvbuf(stdout, NULL, _IOLBF, 0);
	(void) addSource(stdin, NULL, 1);
	if (script) {
		FILE* const f = fopen(script, "r");
		if (!f) {
			fprintf(stderr, "%s can't be opened\n", script);
			return 2;
		}
		(void) addSource(f, NULL, 1);
	}
	retro_set_environment(environment);
	retro_set_video_refresh(videoFrame);
	retro_set_audio_sample_batch(audioFrames);
	retro_set_input_poll(inputPoll);
	retro_set_input_state(inputState);
	retro_init();
	// With no game, a cartridge that only waits: a program can be written into memory
	static uint8_t waits[0x4000] = { 'A', 'B', 0x10, 0x40, [0x10] = 0x18, 0xFE };
	struct retro_game_info const game = { .path = optind < argc ? argv[optind] : "", .data = optind < argc ? NULL : waits,
		.size = optind < argc ? 0 : sizeof(waits) };
	if (!retro_load_game(&game)) {
		fprintf(stderr, "that couldn't be loaded\n");
		return 2;
	}
	// (No SA_RESTART: it ends the wait for a command too)
	struct sigaction action = { .sa_handler = onInterrupt };
	sigaction(SIGINT, &action, NULL);
	int const what = setjmp(toFrames);
	if (what == QUIT) {
		if (trace) {
			fclose(trace);
		}
		if (*savePath) {
			printf("%s wasn't saved: its frame never ended\n", savePath);
		}
		retro_unload_game();
		retro_deinit();
		return status;
	}
	if (what == RESET || what == LOAD) {
		what == RESET ? retro_reset() : loadState();
		stopped = false;
		run = RUN_STEPS, runSteps = 1, runFrame = ~0u;
	}
	for (;; frame++) {
		uint64_t const before = instructions;
		retro_run();
		if (*savePath) {
			saveState();
		}
		// Halted all through the frame there was no instruction to stop before
		if (o && instructions == before && (interrupted || run != RUN_ON || frame + 1 >= runFrame)) {
			interrupted = 0;
			snprintf(reason, sizeof(reason), "the processor is halted");
			then = NULL;
			prompt();
		}
	}
}
