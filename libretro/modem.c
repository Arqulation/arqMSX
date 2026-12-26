/* Copyright (c) 2026 Magnominus
 *
 * SPDX-License-Identifier: GPL-2.0-or-later */
#define _GNU_SOURCE  // (dladdr)
#include "modem.h"

#include <ctype.h>
#include <dlfcn.h>
#include <errno.h>
#include <fcntl.h>
#include <netdb.h>
#include <poll.h>
#include <pthread.h>
#include <stdatomic.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <sys/socket.h>
#include <unistd.h>

#ifndef MSG_NOSIGNAL
#define MSG_NOSIGNAL 0
#endif

// A call being made, on a thread of its own as finding a host can take seconds. Whichever of the two is done with it
// last frees it
struct Call {
	char host[256], port[8];
	int fd;
	atomic_int state;  // CALLING, then CONNECTED or FAILED by the thread, or GIVEN_UP by the modem
};
enum { CALLING, CONNECTED, FAILED, GIVEN_UP };

enum { LINE = 300, ROOM = 8192 };
static struct {
	bool quiet, numbers, silent;    // echo off, results as numbers, and none at all
	char line[LINE];
	size_t length;
	uint8_t give[ROOM];             // for the computer
	size_t gives;
	struct Call* call;
	int fd;                         // the connection + 1, 0 without one
	bool talking;                   // what comes goes to the other end, and not to the modem
	unsigned pluses;                // +++, with a second of nothing on both sides, has it listen to commands again
	double since;                   // the seconds since the last byte
	bool wasReady;
	bool telnet, first, returned;   // the other end speaks Telnet; nothing has come yet; the last byte was a return
	uint8_t command;                // how far into a Telnet command it is
	uint8_t answered[256];          // which of its choices have been answered: an answer to an answer could go round for ever
	bool plain[2];                  // binary agreed on: received and sent
} modem;

static void give(uint8_t byte) {
	if (modem.gives < ROOM) {
		modem.give[modem.gives++] = byte;
	}
}

static void say(const char* s) {
	while (*s) {
		give((uint8_t) *s++);
	}
}

enum { OK, CONNECT, NO_CARRIER = 3, ERROR };

static void result(int n) {
	static const char* const words[] = { "OK", "CONNECT", "RING", "NO CARRIER", "ERROR" };
	char text[32];
	if (!modem.silent) {
		modem.numbers ? snprintf(text, sizeof(text), "%d\r", n) : snprintf(text, sizeof(text), "\r\n%s\r\n", words[n]);
		say(text);
	}
}

static void hangUp(void) {
	if (modem.fd) {
		close(modem.fd - 1);
		modem.fd = 0;
	}
	if (modem.call) {
		int calling = CALLING;
		if (!atomic_compare_exchange_strong(&modem.call->state, &calling, GIVEN_UP)) {
			if (calling == CONNECTED) {
				close(modem.call->fd);
			}
			free(modem.call);
		}
		modem.call = NULL;
	}
	modem.talking = false;
}

static void* calling(void* data) {
	struct Call* const c = data;
	struct addrinfo const hints = { .ai_socktype = SOCK_STREAM };
	struct addrinfo* found = NULL;
	c->fd = -1;
	if (!getaddrinfo(c->host, c->port, &hints, &found)) {
		for (struct addrinfo* a = found; a && c->fd < 0 && atomic_load(&c->state) == CALLING; a = a->ai_next) {
			int const fd = socket(a->ai_family, a->ai_socktype, a->ai_protocol);
			if (fd < 0) {
				continue;
			}
			fcntl(fd, F_SETFL, O_NONBLOCK);
			int error = 0;
			socklen_t length = sizeof(error);
			struct pollfd wait = { .fd = fd, .events = POLLOUT };
			if ((connect(fd, a->ai_addr, a->ai_addrlen) && errno != EINPROGRESS) || poll(&wait, 1, 15000) != 1 ||
				getsockopt(fd, SOL_SOCKET, SO_ERROR, &error, &length) || error) {
				close(fd);
				continue;
			}
			c->fd = fd;
		}
		freeaddrinfo(found);
	}
	int state = CALLING;
	if (!atomic_compare_exchange_strong(&c->state, &state, c->fd < 0 ? FAILED : CONNECTED)) {
		if (c->fd >= 0) {
			close(c->fd);
		}
		free(c);
	}
	return NULL;
}

static bool dial(const char* to) {
	// (By tones or by pulses, as every modem has it, so a name that starts with either needs one before it)
	to += *to && strchr("TtPp", *to);
	to += strspn(to, " \"");
	size_t const length = strcspn(to, " :\"");
	const char* const port = to[length] == ':' ? to + length + 1 : "23";
	struct Call* const c = length && length < sizeof(c->host) ? calloc(1, sizeof(*c)) : NULL;
	int const number = atoi(port);
	if (!c || number < 1 || number > 65535) {
		free(c);
		return false;
	}
	memcpy(c->host, to, length);
	snprintf(c->port, sizeof(c->port), "%d", number);
	hangUp();
	// A frontend may be done with the core before the thread is, which then must still be there. (In a program it is)
	static bool stays;
	Dl_info self;
	if (!stays && dladdr((void*) (uintptr_t) calling, &self) && self.dli_fname) {
		stays = dlopen(self.dli_fname, RTLD_NOW | RTLD_NODELETE) != NULL;
	}
	pthread_t thread;
	if (pthread_create(&thread, NULL, calling, c)) {
		free(c);
		return false;
	}
	pthread_detach(thread);
	modem.call = c;
	modem.telnet = number == 23;
	return true;
}

static void obey(void) {
	char* s = modem.line;
	s[modem.length] = 0;
	modem.length = 0;
	s += strspn(s, " ");
	if (!*s) {
		return;
	}
	if (strncasecmp(s, "AT", 2)) {
		result(ERROR);
		return;
	}
	s += 2;
	while (*(s += strspn(s, " "))) {
		char const c = (char) toupper((unsigned char) *s++);
		if (c == 'D') {
			if (!dial(s)) {
				result(ERROR);
			}
			return;  // (the call's result comes later)
		}
		bool const wide = c == '&' || c == '\\' || c == '%' || c == '+';
		s += wide && *s;
		bool const setting = c == 'S';
		long const n = strtol(s, &s, 10);
		if (setting && (*s == '=' || *s == '?')) {
			s++;
			(void) strtol(s, &s, 10);
		}
		switch (c) {
		case 'E': modem.quiet = !n; break;
		case 'V': modem.numbers = !n; break;
		case 'Q': modem.silent = n; break;
		case 'Z': hangUp(); modem.quiet = modem.numbers = modem.silent = false; break;
		case 'H': hangUp(); break;
		case 'I': say("\r\narqMSX\r\n"); break;
		case 'A': result(NO_CARRIER); return;  // (nothing calls)
		case 'O':
			if (!modem.fd) {
				result(NO_CARRIER);
				return;
			}
			modem.talking = true;
			result(CONNECT);
			return;
		default:
			if (!strchr("BFLMNPSTWXY&\\%+", c)) {
				result(ERROR);
				return;
			}
			break;  // (what this one has nothing to set for)
		}
	}
	result(OK);
}

// To the other end. What it won't take is lost, as on a bad line: a person doesn't type faster than the network
static void transmit(const uint8_t* bytes, size_t size) {
	(void) !send(modem.fd - 1, bytes, size, MSG_NOSIGNAL);
}

void modemSend(uint8_t byte) {
	if (!modem.talking) {
		if (byte == '\r') {
			modem.quiet ? (void) 0 : give(byte);
			obey();
		} else if (byte == 8 || byte == 127) {
			if (modem.length) {
				modem.length--;
				modem.quiet ? (void) 0 : say("\b \b");
			}
		} else if (byte >= 32 && modem.length < LINE - 1) {
			modem.line[modem.length++] = (char) byte;
			modem.quiet ? (void) 0 : give(byte);
		}
		return;
	}
	modem.pluses = byte == '+' && (modem.pluses ? modem.pluses < 3 : modem.since >= 1) ? modem.pluses + 1 : 0;
	modem.since = 0;
	uint8_t out[2] = { byte, byte };
	size_t size = 1;
	if (modem.telnet && byte == 0xFF) {
		size = 2;
	} else if (modem.telnet && byte == '\r' && !modem.plain[1]) {
		out[1] = 0;
		size = 2;
	}
	transmit(out, size);
}

// A byte that came. Telnet's commands (RFC 854) are answered: the echo, no go-aheads and plain bytes are taken, and every
// other choice turned down
static void came(uint8_t byte) {
	enum { SE = 240, SB = 250, WILL = 251, WONT, DO, DONT, IAC = 255 };
	enum { BINARY = 0, ECHOES = 1, NO_GO_AHEAD = 3 };
	if (modem.first && byte == IAC) {
		modem.telnet = true;
	}
	modem.first = false;
	if (!modem.telnet) {
		give(byte);
		return;
	}
	switch (modem.command) {
	case 0:
		if (byte == IAC) {
			modem.command = IAC;
			return;
		}
		if (byte || !modem.returned || modem.plain[0]) {
			give(byte);
		}
		modem.returned = byte == '\r';
		return;
	case IAC:
		modem.command = byte >= SB && byte < IAC ? byte : 0;
		if (byte == IAC) {
			give(byte);
		}
		return;
	case SB:
		modem.command = byte == IAC ? SE : SB;  // (what's in it is passed over, to IAC SE)
		return;
	case SE:
		modem.command = byte == SE ? 0 : SB;
		return;
	default: {
		uint8_t const asked = modem.command;
		modem.command = 0;
		if (byte == BINARY) {
			modem.plain[asked == DO || asked == DONT] = asked == WILL || asked == DO;
		}
		uint8_t const bit = (uint8_t) (1u << (asked - WILL));
		if (!(modem.answered[byte] & bit) && (asked == WILL || asked == DO)) {
			modem.answered[byte] |= bit;
			bool const yes = byte == BINARY || byte == NO_GO_AHEAD || (byte == ECHOES && asked == WILL);
			uint8_t const answer[3] = { IAC, asked == WILL ? (yes ? DO : DONT) : (yes ? WILL : WONT), byte };
			transmit(answer, sizeof(answer));
		}
		return;
	}
	}
}

size_t modemReceive(uint8_t* to, size_t room) {
	size_t const n = modem.gives < room ? modem.gives : room;
	memcpy(to, modem.give, n);
	modem.gives -= n;
	memmove(modem.give, modem.give + n, modem.gives);
	return n;
}

void modemFrame(double fps, bool ready) {
	modem.since += fps > 0 ? 1 / fps : 0;
	if (modem.wasReady && !ready && (modem.fd || modem.call)) {
		hangUp();
		result(NO_CARRIER);
	}
	modem.wasReady = ready;
	if (modem.pluses == 3 && modem.since >= 1) {
		modem.pluses = 0;
		modem.talking = false;
		result(OK);
	}
	int const state = modem.call ? atomic_load(&modem.call->state) : CALLING;
	if (state != CALLING) {
		int const fd = modem.call->fd;
		free(modem.call);
		modem.call = NULL;
		if (state == CONNECTED) {
			modem.fd = fd + 1;
			modem.talking = modem.first = true;
			modem.pluses = modem.command = 0;
			memset(modem.answered, 0, sizeof(modem.answered));
			modem.returned = modem.plain[0] = modem.plain[1] = false;
			modem.since = 0;
		}
		result(state == CONNECTED ? CONNECT : NO_CARRIER);
	}
	// (While it's asked for commands what comes waits, and the other end with it)
	while (modem.fd && modem.talking && modem.gives < ROOM / 2) {
		uint8_t bytes[1024];
		ssize_t const n = recv(modem.fd - 1, bytes, sizeof(bytes), 0);
		if (n < 0 && (errno == EAGAIN || errno == EWOULDBLOCK || errno == EINTR)) {
			break;
		}
		if (n <= 0) {
			hangUp();
			result(NO_CARRIER);
			break;
		}
		for (ssize_t i = 0; i < n; i++) {
			came(bytes[i]);
		}
	}
}

bool modemCarrier(void) {
	return modem.fd;
}

void modemReset(void) {
	hangUp();
	memset(&modem, 0, sizeof(modem));
}
