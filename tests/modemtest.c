/* Copyright (c) 2026 Magnominus
 *
 * SPDX-License-Identifier: GPL-2.0-or-later */

// modemtest: the RS-232C modem (libretro/modem.c) with a server in this program at the other end: its commands and
// results, a call, Telnet's choices and doubled bytes, +++, hanging up on either side, and calls that nobody answers.
#include "../libretro/modem.h"

#include <arpa/inet.h>
#include <fcntl.h>
#include <netinet/in.h>
#include <stdio.h>
#include <string.h>
#include <sys/socket.h>
#include <unistd.h>

static int failures;
#define CHECK(x) do { if (!(x)) { printf("line %d: %s (\"%s\")\n", __LINE__, #x, heard); failures++; } } while (0)

static char heard[8192];
static size_t heardSize;

static void frames(int n, bool ready) {
	for (int i = 0; i < n; i++) {
		modemFrame(60, ready);
		heardSize += modemReceive((uint8_t*) heard + heardSize, sizeof(heard) - 1 - heardSize);
		heard[heardSize] = 0;
	}
}

static void send_(const char* s) {
	while (*s) {
		modemSend((uint8_t) *s++);
	}
}

// A line to the modem, and what it says to it
static bool says(const char* line, const char* answer) {
	heardSize = 0;
	send_(line);
	frames(2, true);
	return !strcmp(heard, answer);
}

// Until it has said something, for up to ten seconds
static bool comes(const char* what) {
	for (int i = 0; i < 1000 && !strstr(heard, what); i++) {
		usleep(10000);
		frames(1, true);
	}
	return strstr(heard, what) != NULL;
}

static size_t arrives(int fd, uint8_t* to, size_t size) {
	size_t got = 0;
	for (int i = 0; i < 500 && got < size; i++) {
		ssize_t const n = recv(fd, to + got, size - got, MSG_DONTWAIT);
		got += n > 0 ? (size_t) n : 0;
		n > 0 ? 0 : usleep(10000);
	}
	return got;
}

int main(void) {
	modemReset();
	int const server = socket(AF_INET, SOCK_STREAM, 0);
	struct sockaddr_in at = { .sin_family = AF_INET, .sin_addr.s_addr = htonl(INADDR_LOOPBACK) };
	socklen_t length = sizeof(at);
	if (server < 0 || bind(server, (struct sockaddr*) &at, sizeof(at)) || listen(server, 4) || getsockname(server, (struct sockaddr*) &at, &length)) {
		printf("no server can be had here\n");
		return 1;
	}
	char call[64];
	snprintf(call, sizeof(call), "atdt 127.0.0.1:%d\r", ntohs(at.sin_port));

	CHECK(says("at\r", "at\r\r\nOK\r\n"));
	CHECK(says("AXX\b\bT\r", "AXX\b \b\b \bT\r\r\nOK\r\n"));
	CHECK(says("ate0\r", "ate0\r\r\nOK\r\n") && says("at&c1&d2s0=0x4\r", "\r\nOK\r\n"));
	CHECK(says("hello\r", "\r\nERROR\r\n") && says("atk\r", "\r\nERROR\r\n") && says("atd\r", "\r\nERROR\r\n") && says("atdhost:0\r", "\r\nERROR\r\n"));
	CHECK(says("atv0\r", "0\r") && says("ato\r", "3\r") && says("atq1\r", "") && says("atz\r", "\r\nOK\r\n") && says("ate0\r", "ate0\r\r\nOK\r\n"));
	CHECK(says("\r", "") && !modemCarrier());

	// A Telnet board: it offers the echo and asks for a terminal's name, once each however often it's said
	uint8_t got[64];
	heardSize = 0, heard[0] = 0;
	send_(call);
	CHECK(comes("CONNECT") && modemCarrier());
	int fd = accept(server, NULL, NULL);
	static const uint8_t opening[] = "\xFF\xFB\x01\xFF\xFB\x01\xFF\xFD\x18\xFF\xFA\x18\x01\xFF\xF0Hi\r\0there\xFF\xFF!";
	CHECK(write(fd, opening, sizeof(opening) - 1) > 0 && comes("Hi\rthere\xFF!"));
	CHECK(arrives(fd, got, 6) == 6 && !memcmp(got, "\xFF\xFD\x01\xFF\xFC\x18", 6));
	frames(60, true);
	send_("a\r\xFF");
	CHECK(arrives(fd, got, 5) == 5 && !memcmp(got, "a\r\0\xFF\xFF", 5));
	// +++ in the middle of other text is text; by itself it's for the modem
	send_("+++x");
	frames(70, true);
	CHECK(arrives(fd, got, 4) == 4 && !memcmp(got, "+++x", 4));
	heardSize = 0;
	send_("+++");
	frames(70, true);
	CHECK(!strcmp(heard, "\r\nOK\r\n") && modemCarrier());
	CHECK(says("ato\r", "\r\nCONNECT\r\n"));
	CHECK(arrives(fd, got, 3) == 3);
	frames(70, true);
	send_("+++");
	frames(70, true);
	CHECK(arrives(fd, got, 3) == 3);
	CHECK(says("ath\r", "\r\nOK\r\n") && !modemCarrier() && read(fd, got, 1) == 0);
	close(fd);

	// One that isn't: bytes as they are. The other end hangs up, then the computer does
	for (int i = 0; i < 2; i++) {
		heardSize = 0, heard[0] = 0;
		send_(call);
		CHECK(comes("CONNECT"));
		fd = accept(server, NULL, NULL);
		CHECK(write(fd, "ab\xFF\xFB\x01", 5) == 5 && comes("ab\xFF\xFB\x01"));
		send_("\r");
		CHECK(arrives(fd, got, 2) == 1);
		if (!i) {
			close(fd);
			CHECK(comes("NO CARRIER") && !modemCarrier());
		} else {
			frames(1, false);
			CHECK(!modemCarrier() && strstr(heard, "NO CARRIER"));
			close(fd);
		}
	}

	// Nobody there, a name nobody has, and one given up on while it's looked for
	close(server);
	heardSize = 0, heard[0] = 0;
	send_(call);
	CHECK(comes("NO CARRIER") && !modemCarrier());
	send_("atdt nobody.invalid\r");
	frames(1, true);
	modemReset();
	send_("atdt nobody.invalid\r");
	modemReset();
	usleep(200000);
	heardSize = 0, heard[0] = 0;
	frames(10, true);
	CHECK(!heardSize);
	printf(failures ? "%d failures\n" : "modemtest: all passed\n", failures);
	return failures != 0;
}
