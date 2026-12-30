# Galaga Basys 3 port: porting specification

Status: base port passes on hardware (user, 2026-12-01, sections 3a, 3b). Selected from
`forks/MiSTer-devel/SURVEY.md` section 7.3, rank 3 (user, 2026-12-01).

## 1. Upstream

| Item       | Value                                                                    |
|------------|--------------------------------------------------------------------------|
| Repository | <https://github.com/MiSTer-devel/Arcade-Galaga_MiSTer>                   |
| Commit     | `7f89f576c68a7a09dbd2d3377e3350341c890915` (2025-12-09)                  |
| ZIP_SHA256 | from `make fetch`                                                        |
| SRC_DIR    | `rtl`                                                                    |
| Board      | MiSTer (DE10-Nano, Cyclone V), Quartus project                           |
| Board top  | none for the Basys 3: `Arcade-Galaga.sv` is the MiSTer `emu` top         |
| Romsets    | `galagamw.zip` with `galaga.zip`, `namco51.zip`, `namco54.zip` (MRA      |
|            | `Galaga (Midway, Set 1).mra`, MAME 0.229, merged), one MRA               |
| License    | no `LICENSE` file. `galaga.vhd` header (Dar): educational use only, no   |
|            | redistribution of synthesized files with roms                            |

## 2. Survey (2026-12-01, agent, local clone `MiSTer-devel/Arcade-Galaga_MiSTer`,
master at `7f89f57`, clean)

- Core by Dar (darfpga, 2016-2018), VHDL, top entity `galaga` (`rtl/galaga.vhd`).
  MiSTer port by Sorgelig, DIP switches by Alan Steremberg, hiscore and pause by
  JimmyStones, flip, sync adjust and 51xx support by blackwine (README).
- Not the Dig Dug core (MiSTer-X, Verilog, TV80): the survey grouping "Namco Z80 x3"
  is the board family only.
- CPUs: three Z80 as T80se (`rtl/cpu/`, T80 version 0247, as the Pac-Man port, file
  contents differ). The `t80_vector_widths` line of Pooyan and Time Pilot (T80 303)
  is not in this version.
- Namco customs: 51xx (I/O) and 54xx (explosion sound) as MB88 CPUs
  (`rtl/mb88.vhd`) running the `51xx.bin` and `54xx.bin` programs from the romset.
  54xx output through three low-pass filters (`sound_lpf.vhd`).
- Sound: WSG (`sound_machine.vhd`) with the wave PROM `sound_samples.vhd` and the
  sequencer PROM `sound_seq.vhd`. No sampled sounds (the survey "samples" flag is the
  wave PROM file name). `audio` 16 bits, unsigned on MiSTer (`AUDIO_S` 0).
- Clocking: one clock `clock_18` (MiSTer PLL 18.000 MHz, the board 18.432 MHz),
  clock enables from a slot counter (`cpu*_ena`, `ena_vidgen` 6 MHz,
  `ena_snd_machine`, 54xx divider). `clock_18n = not clock_18` for the RAMs, ROM
  read ports, stars and the I/O process (both edges of one clock), `mb88` uses its
  inverted clock. No logic-made clocks. `galaga_video.vhd` (with a `clk11` toggle
  clock) is not in `files.qip` (unused).
- Video: `gen_video.vhd`, 288 x 224 visible, 15 kHz. RGB 3/3/2 (`video_r`, `_g`,
  `_b`), `video_hs`, `video_vs`, `blank_h`, `blank_v`, `video_ce`. Polarity: the MiSTer
  top inverts `hs`, `vs` (active high from the core, to check). Vertical game (MRA
  `vertical (cw)`), `flip_screen`, `h_offset`, `v_offset` (signed 4 bits).
- ROMs: `dpram` instances (`rtl/dpram.vhd`, Quartus `altsyncram`, the same file as the
  Pac-Man upstream `dpram.vhd`), loaded through `dn_addr[15:0]`, `dn_data`, `dn_wr`:

  | Offset    | MRA parts                          | Size  | Instance        |
  |-----------|------------------------------------|-------|-----------------|
  | 0000-3FFF | `3200a`, `3300b`, `3400c`, `3500d` | 16 KB | `rom_cpu1`      |
  | 4000-4FFF | `3600e`                            | 4 KB  | `rom_cpu2`      |
  | 5000-5FFF | `3700g`                            | 4 KB  | `rom_cpu3`      |
  | 6000-7FFF | `2800l`, `2700k`                   | 8 KB  | `sp_graphics`   |
  | 8000-9FFF | `2600j` twice                      | 8 KB  | `bg_graphics`   |
  | A000-A3FF | `51xx.bin`                         | 1 KB  | `cs51xx_prog`   |
  | A400-A7FF | `54xx.bin`                         | 1 KB  | `cs54xx_prog`   |

  Total 42 KB. The PROMs (palettes, RGB, sound) are VHDL constant tables in upstream
  `rtl/` (`rgb.vhd`, `bg_palette.vhd`, `sp_palette.vhd`, `sound_seq.vhd`,
  `sound_samples.vhd`), not loaded.
- The `dpram` instances are written `work.dpram generic map` without the `entity`
  keyword (7 places): Vivado VRFC 10-2945 in the Pac-Man and Moon Patrol ports
  (`pacman_entity_keyword` patch).
- RAM: `dpram` (bgram, wram1) and `gen_ram` (wram2, wram3, spram1, spram2,
  inferable). Block RAM estimate (RAMB36): ROMs about 12, RAMs about 4, stars and
  shell 1-2: about 18 of 50.
- Inputs (MiSTer top, active high): coin, start, up, down, left, right, fire per
  player, both players from the same joystick (`joy = joystick_0 | joystick_1`),
  `self_test` and `service` from the OSD DIP block (MRA bits 16, 17). 2-way
  horizontal joystick.
- DIP switches: MRA `switches default="08,68"`, `dip_switch_a = ~dsw[0]` (6K: 2
  credits, difficulty, demo sounds, freeze, rack test, cabinet), `dip_switch_b =
  ~dsw[1]` (6J: coinage bits 8-10, bonus 11-13, lives 14-15).
- High scores: `hiscore.v` (MRA config index 3, 51 bytes). `pause.v`: MiSTer pause.
  Flash high score work on hold (`docs/hiscore-flash.md`).
- Local romsets (`~/roms`): all 11 MRA CRCs found: program and graphics in
  `galagamw.zip`, `51xx.bin` in `galaga.zip` and `namco51.zip`, `54xx.bin` in
  `galaga.zip` (no `namco54.zip`). The ROM script searches all MRA zips present.

## 3. Plan (proposal, for user decision)

1. Tooling: `machine.conf` as Pac-Man (`DERIVED=dpram.vhd:dpram_vivado.vhd`,
   `B3_SHELL=1`). Clocks per decision A: MMCM VCO 885 MHz (M 44.25, D 5, PFD 20 MHz):
   `CLK_MHZ` 18.4375 (`MMCM_O0=48`, core, board 18.432 MHz + 0.03 %) and `CLK2_MHZ`
   24.583 (`MMCM_O1=36`, scan doubler, exactly 4 x the pixel rate `clock_18` / 3).
   18.432 MHz itself is not reachable from 100 MHz (multiply in steps of 0.125). The
   scan doubler needs exactly 4 x the pixel rate from the same VCO (O1 / O0 = 3 / 4).
2. ROMs at build time, as Pac-Man: generic `ROM_INIT` on `galaga`, `init_file` names
   on the seven ROM `dpram` instances, `dpram.vhd` declares `init_file`, the Basys 3
   copy `dpram_vivado.vhd` (inferable RAM, `$readmemh`-style `.mem` read) used in its
   place. Entity keyword patch on the `dpram` instances. `make roms` from the MRA
   (CRC search over the MRA zips, `2600j` twice as the MRA).
3. Wrapper `galaga_basys3.vhd` on the shell: `galaga` entity, `AUDIO_BITS` 16,
   RGB 3/3/2 to 6 bits (`expand6`), sync polarity per section 2 (to check in
   elaboration), `h_offset`, `v_offset` 0, `pause` 0, `hs_*` tied off (decision D).
   Picture sideways, as the other vertical ports (decision E).
4. Inputs: JXADC CX40 joystick and keyboard arrows, fire on stick fire and Left Ctrl.
   btnL start 1, btnR start 2, btnU coin 1. Both players on the same controls, as
   MiSTer. Self test (latched): sw12. Service credit (momentary): btnD held, coin then
   only on btnU and key 5 (shell SPEC section 13, as Time Pilot). Decision F.
5. DIP switches (decision B): sw0-sw7 invert the default bits of `dip_switch_b` (6J:
   coinage, bonus, lives). sw8-sw9 difficulty, sw10 demo sounds (bits of
   `dip_switch_a`). sw11 flip screen. 2 credits, freeze, rack test, cabinet fixed at
   the MRA defaults.
6. Vivado fixes as found in elaboration and synthesis. Generated clocks not expected
   (one clock with enables).
7. Checks: `make elab`, `make audit`, `make diffs`, `make check`. Bitstream by the
   user.

Decisions for the user:

- A. Clocks: 18 MHz core as MiSTer (proposal), or 18.432 MHz as the board (MMCM
  fractional, scan doubler 24.576 MHz).
- B. DIP mapping as item 5.
- C. Branch `Port-to-Basys-3` at `7f89f57`: created by the agent or by the user.
- D. High scores not saved (proposal).
- E. Picture sideways (proposal).
- F. Self test sw12, service btnD (proposal, shell SPEC section 13).

Answered (user, 2026-12-01): A board clock (18.432 MHz) unless it causes an issue:
18.4375 MHz as item 1, no issue found. B, F as proposed. C branch created by the
agent, base port go ahead (no bitstream). D, E as proposed (not objected).

## 3a. Base port (2026-12-01)

- Fork tree: `MiSTer-devel/Arcade-Galaga_MiSTer`, branch `Port-to-Basys-3` at
  `7f89f57` (created by the agent, user approval). `machine.conf`, `make fetch`
  (SHA-256 `0412d5b6...`), first `make project`. MMCM checked in `clk_wiz_0`:
  `DIVCLK_DIVIDE` 5, `CLKFBOUT_MULT_F` 44.25, `CLKOUT0_DIVIDE_F` 48, `CLKOUT1_DIVIDE`
  36.
- Core patch `galaga_rom_init` (as Pac-Man `pacman_rom_init`): generic `ROM_INIT`
  (boolean, default false) on `galaga`, function `rom_file`, `init_file` names
  `galaga_cpu1`, `_cpu2`, `_cpu3`, `_sp`, `_bg`, `_51xx`, `_54xx` on the seven ROM
  `dpram` instances, with the `entity` keyword (the other two `dpram` instances have
  it upstream). `dpram.vhd` declares `init_file`. Both files normalized to LF (CRLF
  upstream, `normalize_file.sh`).
- `dpram_vivado.vhd` (`DERIVED`, from the Pac-Man copy): inferable dual-port RAM, or
  with `init_file` a ROM over the whole address range (`rom_mem.v`). No ROM length
  package: the Galaga ROMs fill their ranges. `rom_mem.v` (`NEW_SRCS`): copy of the
  Pac-Man file.
- ROM script `basys3/tools/make_galaga_roms.sh` / `.py` (from Dig Dug): MRA parts by
  CRC over the MRA zips present (`galaga.zip`, `galagamw.zip`, `namco51.zip`,
  `namco54.zip`), image 0xA800 bytes cut by the `dn_addr` decode into seven files.
  Checked with the local romsets.
- Wrapper `galaga_basys3.vhd` on the shell: `entity work.galaga` (VHDL), `SYS_MHZ`
  18, `AUDIO_BITS` 16 unsigned, syncs active low (MiSTer top inverts them), RGB
  3/3/2 to 6 bits. DIP switches: MRA defaults 0x08 (6K), 0x68 (6J), XOR with the
  switches, inverted into the core (as the MiSTer top). Service on btnD (synchronized,
  shell `btnD` tied to 0), self test on sw12. Offsets 0, pause and hiscore tied off.
- XDC: Pooyan pins, no generated clocks (one clock with enables).
- `.xpr`: 37 sources (imports, seven `.mem` files, `rtl/cpu/*.vhd`, `rtl/*.vhd`
  except `dpram.vhd` and `galaga_video.vhd` (not in `files.qip`), `rom_mem.v`,
  `dpram_vivado.vhd`, the wrapper). VHDL 93 as Pac-Man.
- Fork files: `Makefile` (SET `galagamw`), `basys3/build.tcl`, `basys3/LICENSE` (MIT
  for the port, upstream without a license file: terms in the headers),
  `basys3/README.md`, `.gitignore` (normalized, entries), `README.md` section.
- Checks: `make roms`, `make elab` (passed, timescale warnings of `rom_mem.v` and
  `scandoubler_new.v` only), `make audit` (no findings), `make diffs`, `make check`
  passed. Synthesis not run (user build).
- Open for the first build and hardware test: synthesis time of the inferred ROMs
  (`rom_mem.v` `XPM` 0, 42 KB), timing, sound (WSG, 54xx filters), the sound CPU
  start-up bug noted in the upstream README (NMI before RAM clear), DIP defaults.
- Refactor proposal (agent, for user decision): `rom_mem.v` is now in 14 ports as a
  per-port new source (13 identical copies, one differs). A shared import next to
  `basys3_shell` (`forks/shell/`, imported by `make project` as the shell) would keep
  one file. Not done: it touches every port and the shell owner (shell SPEC).

## 3b. First build (user, 2026-12-01)

- Synthesis failed: Synth 8-509 at `galaga.vhd:608-609` (background pixel select).
  `'1' & (hcnt(1 downto 0)) xor (flip_hs & flip_hs)`: `&` binds before `xor`, a 3-bit
  and a 2-bit operand. Quartus accepted it, `make elab` (xsim) did not report it.
- Core patch `vivado_xor_widths`: `'1' & (hcnt(1 downto 0) xor (flip_hs & flip_hs))`,
  as the sprite pixel select at lines 567-568. Same value as Quartus padding the
  2-bit side on the left with 0. `make check` passed. Rebuild by the user.
- Synthesis check (agent, user request, `synth.tcl` on a copy in `/tmp`, 2 threads):
  passed, 0 errors, 0 critical warnings, 159 s. 17 block RAM tiles, 42 DSPs (the
  54xx low-pass filters, integer arithmetic), 2139 registers. Warnings: port actuals
  that are expressions (VHDL 93, Synth 8-1565), `reset` not in the sensitivity list of
  `sound_lpf.vhd:71` (asynchronous reset, Synth 8-614), `scandoubler_new.v` use
  before declaration. No change made for them.

## 3c. Sync polarity (agent finding, 2026-12-01, to confirm with the user)

- `gen_video.vhd`: `hsync` active low (`hsync0` low in the pulse), `vsync` active high
  (high in the pulse). The wrapper passes both with `SYNC_HIGH` false (active low), so
  the scan doubler and the 15 kHz output get `vsync` inverted. The hardware test
  passed (31 kHz). Found while porting Xevious (both syncs active high there).
- Option: invert `vsync` in the wrapper (or a per-sync polarity in the shell). Not
  changed: user decision.

## 3d. Safe clock startup trial (user, 2026-12-02)

- Reason: the Xevious double POST (Xevious `PORTING_SPEC.md` section 3d). The logic
  was clocked by the MMCM output before lock. Registers the reset does not clear
  started in a random state, and the Namco 50xx check failed. Galaga has the same 06xx
  logic and the same MMCM settings. Trial port before `CLK_SAFE` becomes the default
  (`forks/SPEC.md` section 7).
- Changes: `machine.conf` `CLK_SAFE=1`. `clk_wiz_0` with BUFGCE outputs (identical
  to the Xevious files, same settings). Wrapper: core reset asserted with the shell
  reset, released synchronously 1 ms (18438 clocks) after it. Without the hold, the
  shell reset ends before the first clock edge.
- `make elab`, `make diffs`, `make check` passed (the check regenerates the same
  `clk_wiz_0`). Build and hardware test by the user, also in the second
  environment (`shell/SPEC.md` section 12, btnC after JTAG load).
- Superseded (user, 2026-12-04): reset hold in the shell only, `CLK_SAFE` removed,
  `clk_wiz_0` plain BUFG again (shell `SPEC.md` section 20).

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-12-01 | survey, spec, plan           | decisions answered (user)    |
| 2026-12-01 | base port (3a)               | elab, audit, check passed,   |
|            |                              | build by user                |
| 2026-12-01 | first build: Synth 8-509     | patch, check passed, rebuild |
| 2026-12-01 | synthesis check (agent)      | passed, rebuild by user      |
| 2026-12-01 | build, hardware test (user)  | pass                         |
| 2026-12-02 | safe clock startup (3d)      | elab, check passed, build by |
|            |                              | user                         |
| 2026-12-02 | safe clock startup, hardware | pass (user). macOS box test  |
|            | test (3d)                    | without btnC open            |
| 2026-12-04 | macOS box, VirtualBox xHCI   | starts without btnC (user),  |
|            | (safe startup in the build)  | pass                         |
| 2026-12-04 | reset hold moved to the      | diffs, check passed, build   |
|            | shell, `CLK_SAFE` removed    | by user                      |
|            | (shell SPEC 20)              |                              |
| 2026-12-29 | tree regenerated             | elab, audit, check passed    |
| 2026-12-29 | build `galagamw` (agent)     | WNS 8.343, WHS 0.044, no     |
|            |                              | critical warnings, hardware  |
|            |                              | test pending                 |
