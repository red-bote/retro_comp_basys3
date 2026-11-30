# High score saving in the configuration flash (spec)

Status: on hold (user, 2026-11-23). Pac-Man works on hardware (user, 2026-11-20).
Donkey Kong: save not reliable on hardware, sometimes saved, sometimes not (user,
2026-11-23). Pac-Man and Donkey Kong code kept as committed (user, 2026-11-23).
DK Jr: reverted (section 5). No further ports, no move
of `hiscore_flash` to `forks/shell/` while on hold. Pac-Man first, 20 s timer, slot
table confirmed (user, 2026-11-20).

## 1. Scope

- High scores of the MiSTer-devel ports saved to the Basys 3 QSPI configuration flash
  and restored at start-up, with automatic saving on a timer.
- First port: Pac-Man (user, 2026-11-20). Small save (11 bytes), short build, score
  visible on the title screen. The bridge is debugged on it, then reused.
- Later ports: Donkey Kong, DK Jr, Zaxxon, Kangaroo, Naughty Boy (core with
  `hiscore.v`), Congo Bongo (`hs_*` ports, no `hiscore.v`: copy needed).
- Not supported: the Zaxxon flash sample build (`SAMPLES=flash`). Sound samples and
  high scores would share the flash, and a sector erase (up to 200 ms) during play
  would cut the sound. High scores are part of the block RAM build only.
- No manual save (user, 2026-11-16): the timer only.

## 2. MiSTer mechanism (reused)

`hiscore.v` (in the core, version 14) pauses the CPU and accesses game RAM through
the core's `hs_address`, `hs_data_in`, `hs_data_out`, `hs_write_enable` ports. On
MiSTer the ARM side (HPS) talks to it over `ioctl`:

| ioctl index | Direction | Contents                                           |
|-------------|-----------|----------------------------------------------------|
| 3           | to core   | config from the MRA (`rom index="3"`)              |
| 4           | both      | save data, size from the MRA (`nvram index="4"`)   |

The config holds the score RAM ranges, the start/end check bytes and wait times.

- Restore: after the config and the save data are loaded, `hiscore.v` waits until the
  game has initialized its score RAM (start/end check bytes), then writes the saved
  data into it.
- Change detection: `hiscore.v` keeps a copy of the last saved data. On a rising
  `OSD_STATUS` (menu opened), with `autosave` high, it compares game RAM with the
  copy and raises `ioctl_upload_req` only on a change.
- Download end: `hiscore.v` marks config or dump as loaded on the falling edge of
  `ioctl_download`, with `ioctl_index` of the previous cycle.

Save sizes (MRA `nvram`):

| Port        | Bytes | Config entries                     |
|-------------|-------|------------------------------------|
| Pac-Man     | 11    | 3 (0x4E88 4, 0x43ED 6, 0x43D1 1)   |
| Donkey Kong | 179   | 8 (Radar Scope 171 bytes)          |
| DK Jr       | 168   |                                    |
| Zaxxon      | 129   |                                    |
| Future Spy  | 60    |                                    |

## 3. Basys 3 design

### 3a. Bridge module (`hiscore_flash`)

Replaces the HPS side of `ioctl`, shared by all ports. Drives `ioctl_download`,
`ioctl_upload`, `ioctl_wr`, `ioctl_addr`, `ioctl_index`, `ioctl_dout`, `OSD_STATUS`,
reads `ioctl_din` and `ioctl_upload_req`. `autosave` tied high.

1. Start-up: download index 3, the config bytes from a generated ROM. Then reads the
   game's flash slot (section 3b) and, when valid, downloads index 4 with the save
   data. No valid slot: no index 4 download, the game keeps its default scores.
2. Timer: one `OSD_STATUS` pulse every 20 s (user, 2026-11-20, generic
   `CHECK_SECONDS`). CPU pause per check: well under 1 ms (Pac-Man 11 bytes).
3. Save: on `ioctl_upload_req`, upload index 4: `ioctl_upload` high, `ioctl_addr`
   stepped over the save length, `ioctl_din` captured into a buffer. Then the flash
   write runs in the background (erase about 40 to 200 ms, program). The CPU is not
   paused during the flash write. A request during a flash write waits for its end.
4. Location: a new source of the Pac-Man port
   (`basys3/pacman_basys3.srcs/sources_1/new/hiscore_flash.vhd`), the simulation in
   `forks/MiSTer-devel/Arcade-Pacman_MiSTer/sim/` (user, 2026-11-20). Later
   `forks/shell/hiscore_flash.vhd`, next to the shell, imported per port as
   `basys3_shell.vhd`, coordinated with the shell owner.
5. Start-up also polls the flash status before the first read: an FPGA reload
   during an erase finds the flash busy.
6. Generics: `CLK_HZ`, `CHECK_SECONDS`, `PWR_CYCLES`, `SLOT_BASE`, `GAME_ID`,
   `CFG_LEN`, `SAVE_LEN`, `SIM` (no `STARTUPE2`). Config bytes through
   `cfg_addr` / `cfg_data` from the wrapper. Outputs `core_reset`, `restored`,
   `saving` (LEDs).

### 3b. Flash layout

- Region at the top of the flash, clear of the bitstream (below 0x1A0000) and of the
  Zaxxon samples (0x300000-0x3C369A): 0x3E0000-0x3FFFFF, 32 sectors of 4 KB.
- Two sectors per slot, used alternately: a power loss between erase and program
  leaves the other sector valid. 16 slots.

| Field     | Size     | Contents                                         |
|-----------|----------|--------------------------------------------------|
| magic     | 4 bytes  | fixed value, an erased sector (0xFF) is invalid  |
| game ID   | 4 bytes  | port and set, data of another game is ignored    |
| sequence  | 4 bytes  | incremented per save, the higher valid one wins  |
| length    | 2 bytes  | save data length                                 |
| data      | length   | `hiscore.v` save data                            |
| CRC-32    | 4 bytes  | over the fields above                            |

- Slot assignment (user, 2026-11-20): one slot per port, not per set (16 slots, more
  than 16 sets across the ports). The game ID holds the set: a bitstream of another
  set of the same port ignores the slot and overwrites it on its first save.
- Magic "HSC1" (0x48534331). Multi-byte fields big-endian, CRC-32 as zlib.

| Slot | Sectors           | Port        |
|------|-------------------|-------------|
| 0    | 0x3E0000-0x3E1FFF | Pac-Man     |
| 1    | 0x3E2000-0x3E3FFF | Donkey Kong |
| 2    | 0x3E4000-0x3E5FFF | DK Jr       |
| 3    | 0x3E6000-0x3E7FFF | Zaxxon      |
| 4-15 | 0x3E8000-0x3FFFFF | free        |

### 3c. Flash access

- Commands: READ (0x03), WRITE ENABLE (0x06), SECTOR ERASE 4 KB (0x20, about 40 to
  200 ms), PAGE PROGRAM (0x02, 256 bytes), READ STATUS (0x05, busy poll).
- Clock to CCLK through `STARTUPE2` (one per design), data and chip select on the
  QSPI pins (`QspiDB`, `QspiCSn`), single SPI. Reuses the READ logic of
  `zaxxon_wave_flash.vhd`.
- Wear: 100,000 erase cycles per sector. Saves only on a change. Two sectors used
  alternately: 200,000 saves per slot.
- Write protection: to verify that the status register block-protect bits are clear
  (openFPGALoader writes worked, user logic writes not yet tested).

### 3d. Per port

- Wrapper: `hiscore.v` and `hiscore_flash` instantiated, `hs_*` ports connected,
  `pause_cpu` to the core's pause input (Pac-Man: `pause`, tied to '0' in the current
  wrapper, `hs_*` inputs tied off).
- `make roms`: config bytes from the MRA (`rom index="3"`), save length (`nvram`) and
  the game ID into the generated package.
- `make erase-hiscores`: erases the slot of the port only (as `erase-samples`,
  0xFF file over the two sectors), other ports keep their scores.
- `make load` (JTAG) keeps the flash: scores survive reloads.

## 4. Verification

- Simulation: bridge with a flash model (erase, program, status busy), restore and
  save sequences, power loss between erase and program. Pac-Man `hiscore.v` with the
  bridge, config download, restore into a RAM model.
- Hardware (user): enter a high score, wait over 20 s, power cycle, score restored.
  Erase, power cycle, default scores.

Simulation (2026-11-20, xsim): pass. Run:
`forks/MiSTer-devel/Arcade-Pacman_MiSTer/sim/run_sim.sh <fork>` (work files in
`/tmp/hiscore_flash_sim`).
Three power-ups share the flash model:

| Power-up | Flash at start                 | Checked                                  |
|----------|--------------------------------|------------------------------------------|
| 1        | erased                         | nothing restored, saves of defaults, S1, |
|          |                                | S2 (sectors 0, 1, 0), power cut after    |
|          |                                | the erase of sector 1 for S3             |
| 2        | sector 0 seq 3, sector 1 blank | S2 restored, no save without a change,   |
|          |                                | S4 saved to sector 1 (seq 4)             |
| 3        | sector 0 seq 3, sector 1 seq 4 | S4 restored                              |

- The flash model fails the run on an erase or program outside the high score
  region, without WRITE ENABLE, or on a command while busy.
- `hiscore.v` in xsim: `xvlog --relax` (`ram_addr` used before its declaration), and
  a simulation copy with `dpram_hs` memory and `pause_cpu` initialized to 0, as the
  FPGA initializes them (X in xsim: no change detected, restore timer stopped). Vivado
  synthesis of the use before declaration: to check at the Pac-Man integration.

## 5. Open items

- Pac-Man: done (user approved the change of the shared port files, 2026-11-20),
  `forks/MiSTer-devel/Arcade-Pacman_MiSTer/PORTING_SPEC.md` section 3d. Vivado
  synthesis accepts `hiscore.v`. Hardware: pass (user, 2026-11-20).
- Donkey Kong: done, `forks/MiSTer-devel/Arcade-DonkeyKong_MiSTer/PORTING_SPEC.md`
  section 3b. Build and hardware test open (user). Two copies of
  `hiscore_flash.vhd` now (Pac-Man, Donkey Kong), to be one in `forks/shell/`.
- DK Jr: reverted (user, 2026-11-20). After a longer run: saving not consistent,
  stray characters, occasional reset. Cause open (unconstrained logic-made clocks or
  the CPU pause every 20 s),
  `forks/MiSTer-devel/Arcade-DonkeyKongJunior_MiSTer/PORTING_SPEC.md` section 3l.
  Backlog (user, 2026-11-30).
  The same risk applies to Donkey Kong (logic-made clocks, check every 20 s): its
  hardware test should include a long run.
- `hiscore_flash` in `forks/shell/`: with the shell owner.
- Erase range, to confirm (2026-11-30): `openFPGALoader -f -o 0x3E4000` with an 8 KB
  file reported `start addr: 003e4000, end_addr: 003f0000` (48 KB erased, to the next
  64 KB boundary). If so, `make erase-hiscores` in Pac-Man (0x3E0000) also erases the
  Donkey Kong slot and slots 2-7 (section 3d: "other ports keep their scores" not
  met). Test: save a Donkey Kong score, Pac-Man `make erase-hiscores`, reload Donkey
  Kong. Fix if confirmed: erase file covering the 64 KB block with the other slots
  read back first, or a sector erase via the bridge.
