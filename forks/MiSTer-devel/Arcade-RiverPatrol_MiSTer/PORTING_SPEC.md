# RiverPatrol Basys 3 port: porting specification

Status: ported, hardware pass (user, 2026-12-17).
Selected outside the shortlist of `../SURVEY.md` (user, 2026-12-17: "give riverpatrol
a shot", agent alternative to Phoenix; Crazy Climber core, SilverLand port reusable).

## 1. Upstream

- `MiSTer-devel/Arcade-RiverPatrol_MiSTer`, HEAD `08febac52fde1eebd0d51e284c9ac82631471075`
  (2025-12-09), user clone `MiSTer-devel/Arcade-RiverPatrol_MiSTer` (branch `master`).
- Core: DarFPGA Crazy Climber (June 2018), River Patrol variant. `files.qip` as
  SilverLand: `rtl/cpu` (T80 0247: `T80s`, `T80`, `T80_*`; `T80se` present, not in
  `files.qip`), `cclimber_palette`, `cclimber_big_sprite_palette`, `dpram`,
  `gen_ram`, `ym_2149_linmix`, `video_gen`, `crazy_climber_sound`, `crazy_climber`.
  The 8 `rtl` VHDL files that differ from LF are CRLF; `README.txt`, `.gitignore`,
  `files.qip` LF.
- Differences from SilverLand upstream (45e673e1), agent diff:
  - `crazy_climber.vhd` (76 lines): download decode of the graphics ROMs at
    0x5000/0x6000 (tiles), 0x7000/0x7800 (big sprite) in place of 0x8000-0xA800; an
    opcode decryption table and mux (`prog_do_decrypted`), not used (the CPU read mux
    takes `prog_do`; the decrypted lines are commented out: the MRA set is the
    unprotected one); `wram2` signals (instance commented out); new input `cabinet`
    (coins bit 4); video output registered on `ena_pixel`, black in `hblank`.
  - `video_gen.vhd` (14 lines): `hblank` starts one pixel later (128+8+1); `vblank`
    updated at the `hblank` end only.
  - Palettes: other upstream values.
  - Sound, RAM, CPU, `dpram`, `gen_ram`, YM2149 files identical.
- MiSTer top `Arcade-RiverPatrol.sv`: `clock_12 = clk_sys & ce_12` (gated), `m_dip =
  {3'b000, status[12], status[9:8], 2'b00}` (lives bits 3-2; cabinet menu line
  commented out: 0); `cabinet => status[12]`; right, left, fire per player (joystick
  0 and 1), start and coin from either; audio 16 bit unsigned, mono.
- License: no LICENSE file; DarFPGA, T80 (Wallner), YM2149 (MikeJ), gen_ram
  (syntiac) headers (as SilverLand).

## 2. Survey (agent reading, 2026-12-17)

### Clocks

As SilverLand section 2 (same `video_gen` counters, `cpu_clock = not hcnt(0)`, sound
board `hdiv`, 750 kHz, `frequency_tick`). The SilverLand clock enable refactor applies
to the same lines (sound file identical; `crazy_climber.vhd` and `video_gen.vhd`
offsets differ).

### Memory and download image

- Download decode (`dn_addr` 16 bit): program `dpram` (15 bit) on `not dn_addr(15)`,
  so 0x0000-0x7FFF, including the graphics bytes at 0x5000-0x7FFF; tile ROMs
  `tile_bit0`/`tile_bit1` (12 bit) at 0x5000, 0x6000; big sprite ROMs (11 bit) at
  0x7000, 0x7800; sample ROM (13 bit) decodes 0x8000-0x9FFF: no MRA bytes there.
- The CPU reads the program ROM at 0x0000-0x5FFF: on MiSTer 0x5000-0x5FFF returns the
  tile ROM 0 bytes (program `dpram` written with the whole image). The Basys 3 program
  contents are the first 32 KB of the image, the same.
- MRA `River Patrol (JP, Unprotected)` (`rpatroln`, parent `rpatrol`, zips
  `rpatrol.zip|rpatroln.zip`), 9 parts, image 0x8000 bytes:

| Offset | Size  | Part (CRC)                                  | Local (agent check)   |
|--------|-------|---------------------------------------------|-----------------------|
| 0x0000 | 20 KB | program 1_2.3k - 5_2.3r (33b01c90 ...       | `rpatrol.zip`         |
|        |       | d7ef6c87)                                   | sci1.bin - sci5.bin   |
| 0x5000 | 4 KB  | tiles 6.6l.2732 (b38d8aca)                  | **not found**         |
| 0x6000 | 4 KB  | tiles 7.6p.2732 (bc2bddf9)                  | **not found**         |
| 0x7000 | 4 KB  | big sprite 9.2t, 8.2s (065651a5, 59747c31)  | `rpatrol.zip` rp11.6c, |
|        |       |                                             | rp10.6a               |

- Finding (to confirm with the user): the two 4 KB tile ROMs are in `rpatroln.zip`
  only (MAME clone), not in the local `~/roms` (`rpatrol.zip`, `rpatrolb.zip`,
  `silvland.zip`). The `rpatrol.zip` tile ROMs (rp6.6n, rp7.6l, rp8.6k, rp9.6h, 2 KB
  each) do not give the two CRCs in any pairing, with repeats, zero or FF fill (agent
  check): other contents or another layout. `make roms` needs `rpatroln.zip` (or a
  merged `rpatrol.zip` holding the clone files) in `ROMDIR`.
- Palettes: PROM data in the upstream VHDL. Agent check against `rpatrol.zip`: the big
  sprite palette equals `bprom3.9c`; the main palette equals `bprom1.9n` then
  `bprom2.9p` except 5 bytes (offsets 8, 24, 32, 36, 56), as SilverLand (4 bytes
  there).
- RAMs as SilverLand. Block RAM estimate: SilverLand build 14.5 tiles; same
  instances: about 15 of 50.

### Video

As SilverLand: 384 x 264 at 6 MHz, 15.625 kHz, 59.2 Hz, 256 x 224 active, syncs
active low, RGB 3-3-2. Horizontal game ("2-way horizontal" joystick, 1 button).

## 3. Plan

Decisions (user, 2026-12-17: "approved": A-I as proposed).

SilverLand base port (3a) as the template; each item names the difference.

- A. Set: `rpatroln` only (one MRA). `make roms`: parts by CRC from all zips in
  `ROMZIP` (default `rpatrol.zip,rpatroln.zip`), `.mem` per instance (program 32 KB =
  image 0x0000-0x7FFF, tile 0/1 4 KB, big sprite 0/1 2 KB), package
  `rpatrol_roms_pkg` (`DIP_DEFAULT`, `GAME`). `ROMSET=rpatroln.zip`. Missing parts
  stop `make roms` with the part name and CRC (finding above).
- B. Clocks: one MMCM, VCO 600 MHz (D 1, M 6): 24 MHz (scan doubler, O 25), 12 MHz
  (`clock_12`, O 50), as SilverLand. `dn_clk` tied to `clock_12`.
- C. Clock enables: SilverLand `silvland_clock_enables` refactor re-applied to this
  core (`cpu_ena`, `cpu_ena_f`, `T80se` with `CLKEN`, sound board enables,
  `files.qip` `T80se.vhd`). The unused decryption mux reads `cpu_m1_n`; no change.
- D. Sample ROM: no contents (output unused upstream, no MRA bytes; on MiSTer it stays
  empty too).
- E. Palettes: upstream VHDL kept (as MiSTer), not the PROMs.
- F. Inputs: left/right (arrows, JA stick), fire (Left Ctrl, Space, JA fire), coin,
  start 1/2 as the shell standard; player 2 on the player 1 controls; up/down unused.
  `cabinet => '0'` (upright, MiSTer default).
- G. DIP switches: `dip_sw = DIP_DEFAULT xor sw(7:0)`, default `x"00"` (MiSTer status
  0, the MRA has no switches): sw2-3 lives (3, 4, 5, 6); other bits 0 on MiSTer.
- H. Shell: `AUDIO_BITS => 16`, `AUDIO_SIGNED => false`, `SYS_MHZ => 12`, `clk_vid`
  24 MHz, syncs active low, RGB 3-3-2 through `expand6`; picture not rotated.
- I. Unused upstream logic left as is (decryption table, `wram2` signals): no core
  patch beyond C and the ROM names (smallest diff from upstream).

## 3a. Base port

- `machine.conf`: SilverLand values (`CLK_MHZ=24`, `CLK2_MHZ=12`, `MMCM_D=1`,
  `MMCM_M=6`, `MMCM_O0=25`, `MMCM_O1=50`, `DERIVED=dpram.vhd:dpram_vivado.vhd`,
  `B3_COMMON="rom_mem.v"`, `B3_SHELL=1`); `MACHINE=rpatrol` (file prefix),
  `ROMSET=rpatroln.zip`, archive SHA-256 `fe95c66c...`.
- Core patches: `rpatrol_clock_enables` = `silvland_clock_enables` applied to this
  tree (`crazy_climber.vhd` hunks offset 39-60 lines, `files.qip` fuzz 2 on the
  first line), then `rpatrol_rom_init` = `silvland_rom_init` with the names
  `rpatrol_prog`, `_tile0/1`, `_bspr0/1` (glob order: clock enables first, rom_init
  based on it). Files normalized to LF: `video_gen.vhd`, `crazy_climber.vhd`,
  `crazy_climber_sound.vhd`, `dpram.vhd`.
- Fork files from SilverLand with the names replaced: wrapper, `dpram_vivado.vhd`,
  XDC, `.xpr`, `Makefile` (`SET ?= rpatroln`), `LICENSE`, `.gitignore`, `README.txt`
  section, `basys3/README.md` (Orca 1981, romsets `rpatroln.zip` + `rpatrol.zip`,
  decryption not used), `build.tcl`, ROM scripts (regions 0x5000/0x6000/0x7000/0x7800,
  program = image 0x0000-0x7FFF, `IMAGE_LEN` 0x8000).
- ROM finding, user download (2026-12-17): `rpatroln.zip` (15.9 KB) holds the five
  program ROMs only (split set); the tile ROMs `6.6l.2732`, `7.6p.2732` belong to the
  parent of the set's MAME version, and the local `rpatrol.zip` has other tile ROMs
  (rp6-rp9). `make roms`: "6.6l.2732 (CRC b38d8aca) not found". Agent reading, to
  confirm: the local `rpatrol.zip` is of another MAME version than the MRA's (0.220).
- Checks: `make diffs`, `make check` passed; `make elab` passed with a temporary
  package (no ROM data, removed after); `make audit` no finding. `make roms` failed
  (tile ROMs).

## 3b. Build 1 and hardware test

- ROMs (user, 2026-12-17): "I updated the ROMs" (romset with the two tile ROMs);
  `make roms` then passed.
- Build 1 (user, 08:43): WNS 32.960 ns, WHS 0.122 ns; 2065 LUT, 1165 FF, 14.5 block
  RAM tiles (estimate about 15), `metrics.csv`.
- Hardware (user, 2026-12-17): "hardware result passes". Branch renamed to
  `Port-to-Basys-3` (user).

## 4. Status

| Date       | Item                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-12-17 | survey, spec                 | decisions A-I to confirm;    |
|            |                              | `rpatroln.zip` tiles missing |
| 2026-12-17 | decisions (user)             | A-I                          |
| 2026-12-17 | base port (3a)               | elab, audit, check passed;   |
|            |                              | roms blocked (tile ROMs)     |
| 2026-12-17 | ROMs updated, build 1, hard- | timing met; pass             |
|            | ware (user)                  |                              |
