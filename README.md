# arqMSX

An emulator of the MSX home computers, for ARM and x86 handhelds and desktops: a libretro core and a
standalone app. It runs MSX cartridges today; MSX2, MSX2+, turbo R and disks are on the way
(`docs/ROADMAP.md`).

## BIOS

In the system folder, any of:

| File | What it is |
|---|---|
| `msx.rom` | An international MSX's BIOS and BASIC, 32 KB |
| `msxj.rom` | A Japanese MSX's |
| `msx.zip` | Both, under those names |
| `cbios_main_msx1.rom`, `cbios_logo_msx1.rom` | C-BIOS, the free BIOS, which runs cartridges only |

## Building

```sh
git submodule update --init
cmake -B build && make -C build
```

This makes `arq_msx_libretro.so`. `-DARQ_MSX_APP=ON` builds the app too.

## Testing

- `msxrun` runs a cartridge without a screen and prints checksums of its pictures and sound
  (`tests/msxrun.c` lists what it can do).
- `cartguess` checks the guess for unknown cartridges against the known ones.
- `coretest` drives the libretro core and checks that save states replay exactly.

## Licence

GPL-2.0-or-later. The table of known cartridges is made from MAME's software lists (CC0-1.0). Arqulators
lists its own parts' licences.
