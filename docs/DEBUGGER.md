# The debugger, and scripts

`msxdebug` is the whole core with a prompt between any two instructions. It's built with the rest, and it runs without
a screen:

```sh
build/msxdebug -s ~/bios -o arq_msx_model=msx2 program.rom
```

`-s` is the folder with the BIOS files (our own without it), `-w` one for saves (nothing is saved without it), `-o` sets a
core option, `-t` has an MSX2's clock start at the real time (else it's always 1 January 1990), and `-x` runs a script first. It starts stopped before the first instruction; Ctrl-C stops it again.
With no program it has a cartridge that only waits, to write one into memory with `e`.
`help` lists the commands.

```
> b 4010 if a == 5        stop at 4010 when A is 5
> w C000:C0FF             stop when something is written there
> do 2 regs; c            and only show the registers each time
> c                       go on (in what `do` has: with what was going on, such as the rest of a `c 300`)
> n                       a step, over a call
> back 20                 the last 20 instructions
> sym program.sym         an assembler's symbols, for addresses and in what's shown
```

Addresses and values are hexadecimal, counts are decimal. In an expression `[C000]` is a byte in memory and `{C000}` a
word.

## Scripts

A script is a file with the same commands, one or more on a line. It can press keys, wait, look at the machine, keep a
picture and say whether all is well, so it does for testing a program as it's written:

```
-- start it, and give it five seconds
c 300
key space
c 60
expect [C100] == 3
shot title.ppm
q
```

`expect` ends with status 1 when it isn't so, and a mistake in a script with 2. `if`, `repeat` and `do` take the rest of
their line as commands. The same commands can be piped in by a program in any language, which reads what's answered.
Everything goes the same way each time it's run.

`tests/debugger.txt` is one that tests the debugger.

## What it doesn't do

- `m`, `[ ]` and the disassembler don't read a chip's registers in memory, which could change them: those show as FF.
- A state is saved as its frame ends, not at the instruction it's stopped before.
- It says nothing of the picture being drawn: `shot` has the last whole one.
