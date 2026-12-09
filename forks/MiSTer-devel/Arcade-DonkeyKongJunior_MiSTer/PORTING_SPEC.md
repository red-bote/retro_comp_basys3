# Donkey Kong Junior (MiSTer) Basys 3 port: porting specification

Status: base port (section 3a), 8-bit samples (section 3b), ROMs from $readmemh files
(section 3c), ROM enables (section 3d). Works on hardware (user, 2026-11-11). Open:
generated-clock constraints, READMEs.

## 1. Upstream

| Item       | Value                                                                    |
|------------|--------------------------------------------------------------------------|
| Repository | <https://github.com/MiSTer-devel/Arcade-DonkeyKongJunior_MiSTer>         |
| Commit     | `162b08701603f0019b20e453c0381092d2c2ab61` (2026-05-09)                  |
| ZIP_SHA256 | `ee7f04b928a54f20b133bccb6e45258e5325b8f6d4a0cb57408799f68ac92e0f`       |
| SRC_DIR    | `rtl`                                                                    |
| Board      | MiSTer (DE10-Nano, Cyclone V), Quartus project                           |
| Board top  | none for the Basys 3: `Arcade-DonkeyKongJunior.sv` is the MiSTer `emu`   |
| Romsets    | `dkongjr.zip` (MAME, local in `~/roms`), other DK Jr sets local          |

## 2. Survey (2026-11-10, user clone)

- Core: the gaz68 MiSTer core (2019), from the Katsumi Degawa Donkey Kong core,
  Verilog, T80 (`t80asd_ip`), T48 / i8035 sound CPU (`t48_ip`), `dpram.vhd` with
  Quartus `altsyncram`. Top `rtl/dkongjr_top.v`.
- Existing related port: `pinballwiz/TangNano20K-DonkeyKongJr` is a Basys 3 port of the
  same core lineage (Tang Nano 20K port by pinballwiz), with clock-enable conversion
  (its spec section 2.8) and 8-bit samples (`ROMWAV.vhd`, 49,152 bytes).
- Clocking: one 24.576 MHz input `I_CLK_24576M` (MiSTer PLL). Inside the core,
  logic-made clocks: `W_CLK_12288M` (12.288 MHz) and its inverse on RAM ports, `CLK_12M`,
  `CLK_6M`, `CLK_4PN`, `V_CLK`, `O_CLK`, bits of `I_H_CNT`, `W_VBLK`, `I8035_ALE` and
  counter bits used as clocks (about 20 clock nets).
- ROM loading: at run time (`dn_addr` 19-bit, `ioctl` index 0) into `dkongjr_rom`:
  - `roms`: `dpram #(16)`, 64 KB, CPU, sound CPU, graphics and PROMs. MRA image
    0x00000-0x0FFFF (18 parts and 3,328 bytes of 00), CPU address map remapped in
    `dkongjr_rom.v`.
  - `wav_rom`: `dpram #(16, 16)`, 64K x 16. The samples are inline hex in the MRA
    (index 0 after 0x10000): 98,304 bytes, 49,152 16-bit samples. No romset data.
- Block RAM estimate: `roms` 16 RAMB36, `wav_rom` 22 (16-bit, held at 49,152 words) or
  11 (8-bit), video and object RAMs, T48 RAM, scan doubler: about 45 of 50 with 16-bit
  samples, about 34 with 8-bit samples (the pinballwiz port: 33).
- MRA DIP switches: default `80` (lives, bonus, coinage, cabinet: bit 7 = upright).
- Inputs: active low into the core (`I_U1` ... `I_J1`, `I_S1`, `I_S2`, `I_C1`), player
  2, sound filter `I_SF` (OSD `status[6]`), analog volume `I_ANLG_VOL` (OSD
  `status[16:13]`), flip, H/V offsets.
- Audio: signed 16-bit (`AUDIO_S = 1`).
- Video: 3/3/2 colour, syncs active low, 15 kHz, picture sideways.

## 3. Plan

1. Tooling: `machine.conf` with `BOARD_TOP` empty, `SRC_DIR=rtl`, project in
   `rtl/basys3/`, MMCM 24.576 MHz (as the pinballwiz port, `CLK_MHZ=24.576`).
2. ROMs at build time: core patch, parameter `ROM_INIT` (default 0, MiSTer unchanged)
   with init files on `roms` and `wav_rom`. `make roms` builds the MRA image from
   `dkongjr.zip` (parts by CRC-32, as Congo Bongo) plus the inline samples and writes
   the init data. Derived `dpram_vivado.vhd` (inferable, from the `altsyncram` copy).
3. Clocks, true to source: generated-clock constraints in the XDC for the logic-made
   clocks, as Naughty Boy. Clock-enable conversion to the backlog.
4. Wrapper `dkongjr_basys3.vhd`: keyboard, buttons, JA joystick, DIPs on sw0-7
   (default `80` xor switches), flip sw11, PmodAMP2 (signed 16-bit), MiST scan doubler
   with the scanline fix (Congo Bongo section 3b), filter and volume at the MiSTer
   defaults.
5. Vivado fixes as found in elaboration and synthesis.

Open questions (user):

- A. Port this MiSTer core next to the existing pinballwiz DK Jr port?
- B. Samples: 16-bit as MiSTer (about 45 of 50 block RAM) or 8-bit (about 34)?
- C. Clocks: generated-clock constraints (true to source) or the clock-enable
  conversion of the pinballwiz port?

Answers (user, 2026-11-10):

- A. Start fresh from this repository and assess its condition. No code or data from
  the pinballwiz DK Jr port is reused. User question: delete the pinballwiz fork to
  rule out reuse? Agent: not needed (pending user).
- C. Generated-clock constraints.
- B. Build time: fewer block RAM tiles shorten the build only slightly (estimate, not
  measured). 16-bit samples (user, 2026-11-10: go for it).

## 3a. Base port (user, 2026-11-10: go for it)

- `machine.conf`: `BOARD_TOP` empty, `CLK_MHZ=24.576`,
  `DERIVED=dpram.vhd:dpram_vivado.vhd`.
  Third-party imports as Congo Bongo, with the scan doubler scanline fix
  (`forks/third_party/mist/scandoubler_new.patch`, shared since 2026-11-19).
- ROMs: `make roms` (`rtl/tools/make_dkongjr_roms.sh`, `make_dkongjr_roms.py`) builds
  the MRA image (163,840 bytes: ROM parts by CRC-32, samples inline) and writes
  `rtl/roms/dkongjr_roms_pkg.vhd` (`dkongjr_rom` 64 KB, `dkongjr_wav` 49,152 16-bit
  words). Generated, not committed.
- Core patch `dkongjr_rom_init`: parameter `ROM_INIT` (default 0) on `dkongjr_top` and
  `dkongjr_rom`, `init_file` on the `roms` and `wav_rom` dprams (`"none"` without),
  `dpram.vhd` declares `init_file` (unused).
- Core patch `vivado_port_widths`: 17-bit `W_ADDRB` to the 16-bit dpram port b, cut
  to 16 bits (XSIM 43-4430, Quartus truncates).
- Derived `dpram_vivado.vhd`: inferable RAM in place of `altsyncram` (registered
  address, clock enables, new data on write). Instances with contents are read-only
  ROMs: the 64 KB ROM as a true dual-port RAM was rejected (Synth 8-2914), and the
  Basys 3 never writes them. Samples held at 49,152 words.
- `.xpr`: `dkongjr_dma.v`, `dkongjr_vram.v` as SystemVerilog (declarations in unnamed
  blocks, Synth 8-1873). No core change.
- Wrapper `dkongjr_basys3.vhd` (from the Congo Bongo wrapper): component declaration
  for the Verilog core (VHDL entity instantiation of a Verilog module failed,
  Synth 8-2784), inputs active low, player 2 = player 1, DIPs `x"80" xor sw(7:0)`,
  flip sw11, filter on and volume 70 % (OSD defaults), hblank delayed 8 pixels as
  the MiSTer top, audio signed 16-bit to offset binary.
- XDC: Congo Bongo XDC patch so far. Generated-clock constraints after the first
  routed build.
- Build 4 (2026-11-10): stopped without result, the VM paused overnight (`.xpr` Path
  restored with `normalize_xpr.sh`). Build 5 (2026-11-11) also did not finish:
  synthesis reached the XDC constraints (about 1.5 min), then the run ended without a
  result. User (2026-11-11): stop running the build.
- State saved: `make diffs` (wrapper, XDC, `.xpr`, `dpram_vivado` and scan doubler
  patches), `make check` passed. Open: cause of the stalled builds (VM CPU starvation
  in the kernel log, 64 KB and 96 KB ROM constants in synthesis), generated-clock
  constraints, hardware test, READMEs.

## 3b. 8-bit samples (user, 2026-11-11)

- User: try again with 8-bit samples, the user runs `make bitstream`.
- `make roms SAMPLE_BITS=8` (default, `16` keeps all bits): the generator keeps the top
  8 bits of each 16-bit sample. The package element width follows (`rom_t` 8 bits,
  package 0.86 MB, was 1.09 MB).
- `dpram_vivado.vhd`: a ROM narrower than its port is stored at its width (49,152 x 8)
  and read as the top bits of the 16-bit word, low byte 0. The sign is kept, the core
  multiplies the sample by the volume (`dkongjr_wav_sound.v`). No core change.
- Block RAM estimate: samples 11 RAMB36 (was 22).
- `make elab`, `make diffs`, `make check` passed. Stale run directory removed.

## 3c. Synthesis stall: ROMs from $readmemh files (2026-11-11)

- User build with 8-bit samples locked the VM, killed by the user.
- Capped test (user: run in `~/tmp`): synthesis only on a copy in `~/tmp/dkjr_synth`,
  `systemd-run --user --scope -p MemoryMax=12G -p MemorySwapMax=0`, 2 threads in one
  process (`tools/dev/synth.tcl` optional `<threads>` argument, added), 75 min limit.
  Result: peak memory 4.3 GB, "RTL Optimization Phase 2" 67 min on one core, limit
  reached in "Cross Boundary and Area Optimization". The two ROMs appear as
  "ROMs := 2" without block RAM mapping: the VHDL constant tables (64K and 48K
  entries) are the likely cause. The VM lock-up: CPU starvation (4 jobs and helpers).
- Change (user, 2026-11-11): the ROMs from `$readmemh` files, as Kangaroo.
  - `make_dkongjr_roms.py` writes `dkongjr_rom.mem`, `dkongjr_wav.mem` (one hex word
    per line) and `dkongjr_roms_pkg.vhd` with only `rom_depth` and `rom_width` (no rom
    data).
  - New `rtl/basys3/rom_mem.v`: dual-port ROM, registered address, clock enables,
    `$readmemh(MEM_FILE)` (`FILE` is a VHDL reserved word).
  - `dpram_vivado.vhd`: instances with contents instantiate `rom_mem` (component),
    narrow ROMs padded to the port width. RAMs keep the full address range.
  - `.xpr`: `rom_mem.v` and the two `.mem` files (data files, as Kangaroo).
- `make elab` passed. Capped synthesis test repeated: synthesis complete in about
  18 min (2 threads), peak memory 4.3 GB, LUTs 2645, block RAM 39 of 50 (RAMB36 34,
  RAMB18 10). The ROMs map to block RAM.
- The killed user build had left the `.xpr` Path absolute and a run directory:
  `normalize_xpr.sh`, run directory removed. `make diffs`, `make check` passed.
- Next: `make bitstream` by the user. If the full build overloads the VM again, a
  thread limit in `build.tcl` (refactoring candidate for all forks).

## 3d. White screen (2026-11-11)

- First bitstream (user build): timing summary WNS +15.735 ns, LUTs 2582, block RAM
  39 of 50, 917 `no_clock` endpoints (logic-made clocks, not constrained yet).
- Hardware (user): white screen with scanlines, nothing else.
- Cause (synthesis log, Synth 8-7071): the ROM instances `roms` and `wav_rom`
  (`dkongjr_rom.v`) leave `enable_a` / `enable_b` of `dpram` unconnected. Quartus
  applies the VHDL default '1', Vivado ties an unconnected VHDL input of a Verilog
  instance to 0 (as Kangaroo `WAIT_n`, section 3b there). The ROMs never output data.
  The `$readmemh` files were read (Synth 8-3876). Other open `enable_b` ports belong
  to RAMs whose port B is unused. `sprite_dma` `I_RSTn` open but unused.
- Fix: core patch `vivado_rom_enables`, `enable_a` and `enable_b` connected to 1 on
  both ROMs (MiSTer unchanged). `make check` passed. Rebuild by the user.
- Build (user, 2026-11-11): 25 min (synthesis 23 min 24 s, implementation about
  1 min), timing summary WNS +15.770 ns, WHS +0.122 ns, LUTs 2593, block RAM 39 of 50.
- Hardware (user): everything works as advertised.

## 3e. Basys 3 files at the repository root (user, 2026-11-13)

As Zaxxon (its `PORTING_SPEC.md` sections 3i, 3j): `rtl/basys3/` moved to `basys3/`,
`rtl/tools/` and `rtl/roms/` below it, so `rtl/` holds only upstream files and core
patches.

- `machine.conf`: `B3_DIR=basys3`, `UNZIP_DIR=basys3/tools/unzip`.
- `.xpr`: core sources `$PPRDIR/../rtl/...`, ROM files `$PPRDIR/roms/...`. Stale Vivado
  outputs (`.cache`, `.gen`, `.hw`, `.ip_user_files`, `.sim`) removed, `.runs` kept.
- Makefile, `.gitignore`, READMEs, ROM scripts (make_dkongjr_roms.sh,
  make_dkongjr_roms.py): new paths.
- `rom_mem.v` (written for this port) moved to `sources_1/new/`: `machine.conf`
  `NEW_SRCS`, patch `basys3/rom_mem_new.patch` replaces `patches/dkongjr_rom_mem.patch`
  (`forks/SPEC.md` section 5). Comment header as Zaxxon's `rom_mem.v`.
- Comments: wrapper header `Source:` line dropped (no source top). Port comments
  start with a capital letter and end with a period. `ROM_INIT` and `init_file`
  comments of the core patches reworded.
- Patches: creation patches with the new paths, core patches with changed files
  rewritten, `make diffs`.
- Checks: `make check`, `make elab`, `make roms`. Build by the user.

## 3f. Pmod swap: joystick on JXADC, PmodAMP2 on JA (user, 2026-11-15)

User: reverse the Pmod headers of the MiSTer-devel ports (`forks/SPEC.md` section 2).

| Device    | Before                    | After                                         |
|-----------|---------------------------|-----------------------------------------------|
| Joystick  | JA 1/2/3/4/7, `JA` in     | JXADC 1/2/3/4/7 (J3/L3/M2/N2/K3), `JXADC` in  |
| PmodAMP2  | JXADC 1/2/4, `JXADC` out  | JA 1/2/4 (J1/L2/G2), `JA` out                 |

- Wrapper: port directions and widths swapped, joystick synchronizer reads `JXADC`,
  audio drives `JA(3 downto 0)`, header and comments updated.
- XDC: JA and JXADC sections rebuilt from the Digilent master, pull-ups on the
  joystick pins (JXADC).
- README: hardware line and IO table.
- Checks: `make check`, `make elab`. Build and hardware test by the user.

## 3g. Alternative set: Donkey Kong Jr. (Japan) (user, 2026-11-16: go for it)

`dkongjrj`, MRA `_alternatives/_Donkey Kong Junior/Donkey Kong Jr. (Japan).mra` from
`MiSTer-devel/MRA-Alternatives_MiSTer`, copied to the fork's `releases/` (no ROM data).

- Differs from `dkongjr`: 5 program ROMs (`c_5ba`, `c_5ca`, `c_5ea`, `v_3pa`, `v_3na`)
  and the hiscore table. Zips `dkongjrj.zip`, `dkongjr.zip`, parts by CRC
  (`make_dkongjr_roms.py` already reads the MRA by CRC).
- `make_dkongjr_roms.sh`: SET table (MRA, zips). `dkongjr` output unchanged.
- Bitstream per set, as Kangaroo (its `PORTING_SPEC.md` section 3l): `make bitstream`
  writes `basys3/<PRJ>_<SET>.bit`, `basys3/roms/.done` holds the set name, the
  Makefile regenerates the ROM files when `SET` differs, `make load SET=...` loads
  that set's bitstream (builds it when missing). `.gitignore`: `/basys3/*.bit`.
- Makefile `help` in the Zaxxon layout, README build section.
- Checks: `make roms` for both sets (every part found by CRC), `make check`. Build
  and hardware test by the user.

## 3h. Synthesis time: rom_mem.v on xpm_memory_dprom (user, 2026-11-16)

As Zaxxon (its `PORTING_SPEC.md` section 3l): `rom_mem.v` (identical copy) gets the
parameters `XPM` (default 0, inferred ROM as before) and `PORT_B`. DK Jr keeps the
inferred ROMs: no change in its build. Whether its 160 KB of ROMs (synthesis 11:28)
gain from `XPM = 1` is open: XPM rounds a depth up to a power of two (block RAM).

- Checks: `make check`, `make elab`.

## 3i. Finish: READMEs, clock constraints, XPM test (user, 2026-11-16: do DK Jr next)

- READMEs: `basys3/README.md` (template `.agent/templates/basys3_readme.md`, as the
  other MiSTer ports) and a Basys 3 section in the root `README.txt` (as Naughty Boy),
  creation patch `dkongjr_basys3_readme`, core patch `readme_basys3_section`.
- Clock constraints: the user build (2026-11-15) reports 917 `no_clock` endpoints,
  roots: H/V counter bits (`hv/H_CNT_r[0..3,10]`, `V_CLK`, `V_BLANK`), object
  circuit clocks (`obj/CLK_3E`, `CLK_4L`, `W_4L_Q`, `W_5F2_Q[2:0]`), the T48 ALE, and
  Z80 outputs that gate latches (`A[15:7]`, `MREQ`, `WR_n`, `RFSH_n`, request
  inhibits). Plan below, after analysis of the core.
- XPM test (2026-11-16, synthesis only, copies): `XPM = 1, PORT_B = 1` on both ROMs
  crashes Vivado (segfault in `HARTGRamGen::genDPBRam`, as Zaxxon's dual-port ROM).
  Inferred ROMs: synthesis 15:31, 39 block RAM tiles (the run shared the host with a
  checkpoint check, user builds took 11:28). DK Jr keeps the inferred ROMs.
- READMEs done: `basys3/README.md`, root `README.txt` section, `make check` passed.
- Clock constraints, first try: 28 generated clocks in the XDC, `-edges` waveforms for
  the counter-derived clocks (all aligned to `H_CNT_r = 0`), `-divide_by` for the
  data-dependent ones, Z80 strobes at the Z80 clock period. Checked against the routed
  checkpoint of the user build 2026-11-15 (`forks/tools/dev/xdc_check.tcl`): 0
  `no_clock`, setup WNS -225.8 ns (40 endpoints), hold WHS -3.0 ns (194). Causes:
  time borrowing through the `obj` latch `W_6H_Q` (gate `W_5F2_Q[1]`), rounding of
  the chained line and frame clocks (1-ns requirements for `vblank`), same-edge pairs
  (`hcnt10` to `hcnt0`), and clock skew of a route made without these constraints
  (hold). MiSTer ships no constraints for these clocks either.
- Options to the user: A. exceptions (`set_max_time_borrow 0` on the `obj` latches,
  `vblank`/`vclk` asynchronous to the fast clocks, multicycle for same-edge pairs)
  and a build. B. no generated clocks, as MiSTer. C. clock-enable conversion.
- On hold (user, 2026-11-16: get everything tracked first). The draft constraints are
  not in the XDC patch: copy in `~/tmp/dkjr_generated_clocks_draft.xdc` (28 clocks,
  untracked), reproducible from the list above.

## 3j. Clock enables: comparison with the pinballwizz port (2026-11-19)

Build time is not a reason for C: synthesis (ROMs) takes about 11.5 of the minutes,
implementation about 1. Clock enables keep implementation short, constraints (A)
lengthen it (pinballwizz port: 40 s, 447 s with generated clocks, 42 s after C).

The pinballwizz port (`forks/pinballwizz/TangNano20K-DonkeyKongJr/PORTING_SPEC.md`
section 2.8) made C with `dkongjr_colour_clock_enables`, `dkongjr_obj_clock_enables`,
`dkongjr_sync_clocks` and `t48_xtal_enable`. Both cores derive from the same gaz68
code. Comparison in a scratch copy (pinballwizz fork regenerated from its metadata,
its core patches applied in name order to the MiSTer files, `patch -l`):

| MiSTer file           | Upstream diff to pinballwizz | Clock patch hunks      |
|-----------------------|------------------------------|------------------------|
| T80as, t48 files      | none                         | all apply              |
| `dkongjr_adec.v`      | none                         | all apply              |
| `dkongjr_dma.v`       | 2 lines                      | all apply              |
| `i8035ip.v`           | 41 lines                     | 1 of 5 fail            |
| `dkongjr_col_pal.v`   | 39 lines                     | 1 of 3 fail            |
| `dkongjr_obj.v`       | 23 lines                     | 2 of 7 fail            |
| `dkongjr_sound.v`     | 18 lines                     | 1 of 4 fail            |
| `dkongjr_hv_count.v`  | 70 lines                     | 2 of 3 fail            |
| `dkongjr_bram.v`      | 185 lines                    | 2 of 4 fail            |
| `dkongjr_vram.v`      | 144 lines                    | 9 of 12 fail           |
| `dkongjr_top.v`       | 479 lines (pbw `_main.v`)    | most fail              |

- CPU cores and address decode: the pinballwizz changes apply as they are.
- Video and sound modules: the same changes, ported by hand (the MiSTer files differ
  in RAM instances and sound).
- `dkongjr_top.v`: rewrite of the clock nets after the pinballwizz `dkongjr_main.v`.
- The MiSTer build must stay unchanged: the conversion behind a parameter
  (pinballwizz `CLK_CE`, `T48_CE`, default off).

## 3k. Shared Basys 3 shell (2026-11-19, `forks/shell/SPEC.md` step 3)

- `machine.conf` `B3_SHELL=1`, the `.xpr` lists
  `imports/basys3_shell/basys3_shell_pkg.vhd` and `basys3_shell.vhd`.
- `dkongjr_basys3.vhd` (385 to 265 lines): clock, inputs, DIP switches, the core and
  the 8-pixel horizontal blanking delay (MiSTer top) as before, the shell instance
  (`AUDIO_BITS => 16`, `AUDIO_SIGNED => true`, syncs active low as from the core,
  colours by `expand6`, same bit replication as before). Removed: video path,
  keyboard, synchronizers, button and stick mapping, signed to offset conversion, DAC,
  JA, LEDs (now in the shell, same logic).
- `basys3/README.md`: section "Board side".
- Checks: `make elab`, `make check` passed. Build and hardware test by the user.

## 3l. High scores in the flash (2026-11-20, `docs/hiscore-flash.md`): reverted

Reverted (user, 2026-11-20), not committed. After a longer run of the build: saving
not consistent, stray characters on screen, occasional reset. Fork files, patches and
`machine.conf` restored to the shell commit (fork `0c6f8cd`). The attempt is kept
untracked in `~/tmp/dkjr_hiscore_attempt/` (fork files, metadata patches).

Cause not found. Candidates, to separate before a new attempt:

- Logic-made clocks unconstrained (3i): 918 `no_clock` endpoints in the build
  (WNS 15.8 ns, WHS 0.063 ns on the constrained paths). The added logic changes the
  placement of these unchecked paths. Test: a long run of the build without high
  scores (e.g. `dkongjr_basys3_dkongjrj.bit`, 2026-11-18).
- CPU pause every 20 s (`WAIT_N`), on MiSTer only when the OSD opens. Test: a build
  with the check timer off.

Attempt (as Donkey Kong):

- Wrapper: `hiscore.v` (rtl, MiSTer parameters of the DK Jr top: 16-bit address, 4
  config address bits, 2 length bits) and `hiscore_flash` (new source, `NEW_SRCS`,
  same file as Pac-Man and Donkey Kong). Core `pause` and `hs_*` connected
  (`hs_access` = read or write), core reset held during the start-up read. QSPI
  ports, shell `LED_EXT`: led15 flash write, led14 restored. Slot 2 (0x3E4000).
- `make_dkongjr_roms.py`: MRA index 3 config bytes, `nvram` size and a game ID
  (CRC-32 of the MRA setname) into `dkongjr_roms_pkg`.

  | Sets               | Config | Save |
  |--------------------|--------|------|
  | dkongjr, dkongjrj  | 88     | 168  |

  Both sets have a config: no `gen_no_hs` path (the generator stops on a set
  without one).
- XDC: QSPI pins enabled. Makefile: `erase-hiscores` (slot 2 only).
- README: high scores section, LEDs, `erase-hiscores`.
- Checks: `make roms` (both sets: config 88 bytes, save 168 bytes), `make elab`,
  `make check` passed. Hardware: first test pass, then the faults above on a longer
  run (user, 2026-11-20).

## 3m. Synthesis time: program ROM on xpm_memory_sprom (user, 2026-12-02)

- Problem: synthesis 12:55 (user build 2026-12-02), Cross Boundary and Area
  Optimization to 12:27. Two inferred ROMs in block RAM: `dkongjr_rom` 65536 x 8 (16
  RAMB36) and `dkongjr_wav` 49152 x 8 (12 RAMB36). In use: 34 RAMB36, 10 RAMB18, 39
  of 50 tiles.
- Cause of the 3h crash: `xpm_memory_dprom` with port A unused. Both ROMs are read on
  dpram port B only (port A is the MiSTer download, `q_a` open). Missile Command
  (its section 3f) reads the same kind of ROM through `xpm_memory_sprom`: synthesis
  24:00 to 1:04, hardware pass.
- Change in `dpram_vivado.vhd`: a ROM whose depth fills the address range
  (`depth_rom = 2**addr_width_g`) is an `xpm_memory_sprom` (`rom_mem.v` `XPM = 1`,
  `PORT_B = 0`) on the dpram port B address and enable. `q_a` is 0. Only
  `dkongjr_rom` qualifies: same 16 RAMB36, no rounding. `dkongjr_wav` (49152 words
  would round to 65536: 4 more RAMB36) stays inferred.
- Same timing: read latency 1 clock on `enable_b`, as the inferred ROM.
- Checks: `make check`, `make elab` passed (2026-12-02). Synthesis-only run (2
  threads, nice 19, copy in `~/tmp/dkjr_xpm`): 17:32, Cross Boundary and Area
  Optimization 16:31. The program ROM is an `xpm_memory_sprom` (log), block RAM 34
  RAMB36 and 10 RAMB18 as before, LUTs 3135 (3203). No gain: the inferred wave ROM
  (`wav_rom/gen_inferred`, 65536 x 8 address range) holds the time. The run is not
  comparable in absolute terms with the user build (12:55, more threads, no nice).
- Options to the user: the wave ROM on XPM whole (65536 words, 4 more RAMB36, 43 of
  50 tiles), or split as Xevious into a 32 K and a 16 K XPM part (8 + 4 RAMB36, as
  now).
- Change (user, 2026-12-02: whole). Principle (user): on the xc7a35t the build only
  has to fit. Build time wins over block RAM or LUT savings. Resource minimization
  is for a design that does not fit, or a smaller part. All `dpram` ROMs are an
  `xpm_memory_sprom` on port B (`full_rom` condition and the inferred ROM branch
  removed from the copy). Reads beyond 49152 give 0 (`rom_mem.v`), as before.
- Synthesis-only run (same conditions): 1:18 (first run 17:32, user build 12:55),
  Cross Boundary and Area Optimization 32 s. Both ROMs `xpm_memory_sprom` (log).
  Block RAM 34 RAMB36 and 10 RAMB18, 39 of 50 tiles as before: no rounding of the
  49152-word ROM in this case (`MEMORY_SIZE` 49152 x 8). LUTs 3143 (3203).
- Checks: `make check`, `make elab` passed. Build and hardware test by the user.

## 3n. Sprite faults, build dependent (user, 2026-12-07)

- Symptom (user, hardware): sprites wrong ("screwy again") with
  `dkongjr_basys3_dkongjr.bit` (2026-12-07 14:52: shell reset hold, F5-F8, gain
  stage, `AUDIO_GAIN`).
- `dkongjr_basys3_dkongjr_frame.bit` (2026-12-02, XPM ROMs, `FRAME=1`): sprites
  correct (user, 2026-12-07). No core change between the two builds, the shell and
  the wrapper only.
- Assessment (not confirmed): placement-dependent failure in the unconstrained
  logic-made clocks of the object circuit (3i: `obj/CLK_3E`, `CLK_4L`, `W_4L_Q`,
  `W_5F2_Q[2:0]`, the `W_6H_Q` latch, about 918 `no_clock` endpoints). Same
  candidate as the 3l faults (stray characters, timing met).
- Candidate fix: clock-enable conversion (3i option C, 3j), after the pinballwizz
  port of the same core. Removes the unchecked paths for good. Chosen (user,
  2026-12-07): plan in section 3o.
- Supporting evidence: the header of the pinballwizz `dkongjr_obj_clock_enables`
  patch describes the same fault there: "garbled or blinking sprites, segments at a
  wrong X, returning after unrelated changes", fixed by the conversion.

## 3o. Clock-enable conversion, plan (user, 2026-12-07)

Goal: one clock domain in the core on the Basys 3. Every register on
`I_CLK_24576M` (MMCM, `clk_sys`) with clock enables, no logic-made clock, no local
clock, `no_clock` 0 in the timing report. Refactoring for long-term maintainability
(org rule): chosen over XDC exceptions (3i option A) or another placement.

Reference: pinballwizz `TangNano20K-DonkeyKongJr` `PORTING_SPEC.md` section 2.8
(same gaz68 core, done 2026-11-02: no_clock 0, WNS 14.012, impl 42 s, hardware
pass). Its patches: `dkongjr_obj_clock_enables`, `dkongjr_colour_clock_enables`,
`dkongjr_sync_clocks`, `t48_xtal_enable`.

Method (as pinballwizz 2.8):

- Each derived-clock process moves to `posedge I_CLK_24576M` with an enable true in
  the cycle before the original edge. Enables decode `H_CNT_r[3:0]` (rising edge of
  bit n: bits n-1..0 all 1, bit n 0. Falling edge: bits n..0 all 1). The captured
  value is the value before the edge, as in hardware.
- Data-derived clocks (`V_CLK`, T48 `ALE`, `W_VBLK`, `W_1C_Q[0]`, `I_H_CNT[9]` in
  `obj`) become edge detects, one 40.7 ns cycle later, or a decode in the setting
  cycle where pinballwizz has one (V counter).
- Parameter `CLK_CE` in `dkongjr_top` and the converted modules, default 0: every
  enable 1 and the original clocks, MiSTer build unchanged. The Basys 3 wrapper sets
  `CLK_CE = 1`.
- RAM wrappers (`dkongjr_bram.v`): enable port ANDed into the RAM `ce`, not into the
  output gate.

Differences to pinballwizz (survey 3j and 2026-12-07):

- Same: `T80as` via `z80ip_t.v` (`Z80IP`, `CLK2X` = `W_H_CNT[0]`, `CLK` =
  `W_H_CNT[1]`), T48 files, `dkongjr_adec.v`, `dkongjr_dma.v` (2 lines): pinballwizz
  hunks apply.
- Ported by hand: `dkongjr_obj.v` (23 lines upstream diff, 2 of 7 hunks fail),
  `dkongjr_col_pal.v`, `dkongjr_hv_count.v`, `dkongjr_vram.v`, `dkongjr_bram.v`,
  `dkongjr_sound.v`, `i8035ip.v`, `dkongjr_top.v` (pinballwizz `dkongjr_main.v`,
  479 lines diff: clock nets rewritten after it).
- MiSTer only, to survey in stage 3: `dkongjr_wav_sound.v`, `dkongjr_dac.sv`,
  `dkongjr_iir_filter.v`, `dkongjr_logic.v`, `dkongjr_rom.v` (`I_CLKA` =
  `~W_CLK_12288M`), the 12.288 MHz processes in `dkongjr_top.v` (lines 234, 804, 856).
- XDC: no generated clocks in the Basys 3 XDC (the 3i draft was never added), no
  XDC change.

Stages (each: `make elab`, `make diffs`, `make check`, build, timing report, hardware
by the user):

| Stage | Scope                                          | Core patch (meta)            |
|-------|------------------------------------------------|------------------------------|
| 1     | sprite engine: 8H, 6J, 8N, 6H latch, 3E, 4L,   | `dkongjr_obj_clock_enables`  |
|       | 5L, 6N, 6M, 7H, 6K, 8CD/8EF, VFC (`obj.v`)     |                              |
| 2     | tile colour and palette: 2N, 1EF, 2E/2F, 4P/4N | `dkongjr_colour_clock_       |
|       | (`col_pal.v`, `vram.v`, `top.v`)               | enables`                     |
| 3     | 12, 6, 3, 1.5 MHz and data clocks: top, bram,  | `dkongjr_sync_clocks`,       |
|       | adec, sound, hv, vram, dma, `T80as`, T48 XTAL  | `t48_xtal_enable`            |
|       | enable, MiSTer-only sound modules              |                              |

- Stage 1 first: it addresses the observed fault and can be tested alone.
- Done when: clock utilization report shows the MMCM clocks only (no BUFG from
  fabric, no local clocks), `no_clock` 0, unconstrained endpoints 0, WNS and WHS
  positive, hardware pass for dkongjr and dkongjrj, including a long run (3l).
- Optional xsim check per stage: not done (user, 2026-12-07).
- Patch headers: problem and fix, as the pinballwizz headers, no author or date.
- Open: the stage 3 MiSTer-only modules, analysed in their stage. Build time:
  expected unchanged (synthesis about 1:18 since 3m).

Stage 1 (2026-12-07):

- `dkongjr_obj.v`: pinballwizz hunks 1, 3, 5-7 applied (fuzz, offset 1). Hunks 2
  (7H, 4L, 5L, 6M) and 4 (8N, 6H) failed on cosmetic upstream differences
  (`&W_78P_Q[7:4]` style reductions) and were applied by hand with the same logic.
  Result compared with the pinballwizz patched file: only the upstream differences
  remain (`flip_screen`, reduction operators, whitespace).
- No `CLK_CE` parameter in this stage (deviation from the method above): the
  pinballwizz `obj` change is unconditional as well (its Tang build included). Every
  converted register was already in the 24.576 MHz domain on MiSTer (`CLK_12M` =
  `H_CNT_r[0]`, a `CLK_24M` register in `dkongjr_hv_count.v`), so one code path
  serves both. `CLK_CE` stays planned for stage 3 (Z80, T48, derived 12, 6, 3 MHz
  clocks in `dkongjr_top.v`).
- `logic_74xx109` (`dkongjr_logic.v`) no longer instantiated in `obj`, file kept.
- Asynchronous clears from `I_H_CNT[9]` kept (4L, 5L, 8N), as pinballwizz.
- Core patch `dkongjr_obj_clock_enables` (78 changed lines, as pinballwizz).
  `make elab`, `make check` passed. Build (user, 15:16): WNS 15.164, WHS 0.062,
  `no_clock` 798 (was about 918), unconstrained internal endpoints 2603. Hardware:
  sprites correct (user, 2026-12-07).

Stage 2 (2026-12-07):

- `dkongjr_col_pal.v`: 1EF on `CLK_24M`, enable at the `CLK_6M` rising edge
  (`H_CNT_r[1:0]` = 01), self-reset as synchronous clear while `CMPBLKn` is low
  (as pinballwizz). Palette `ram_2EF`, both ports, on `CLK_24M` (was `~CLK_12M`).
- `dkongjr_vram.v`: `ram_2N` on `CLK_24M`, 2M (`CLK_2M`) and the colour output
  register (`O_COL`, `I_H_CNT[0]` falling) with `CLK_24M` enables, 4P/4N shift
  registers with `CLK_4PN_EN` (`H_CNT_r[1:0]` = 01).
- `dkongjr_top.v`: `CLK_24M` (`W_CLK_24576M`) to `vram` and `cpal`.
- MiSTer difference: pinballwizz has palette and 2N PROMs, MiSTer has RAMs filled at
  start-up from the ROM image (`W_CNF_EN`, `R_AD`, `W_W2_WE`, `W_W3_WE`,
  `W_W4_WE`). `R_AD` steps once per 16-phase fetch cycle and the data (`VID_ROM2_DO`)
  follows at phase 5, so each address is written repeatedly, the last time with its
  own data. With `CLK_24M` the RAM writes more often within the same window, the
  final value is the same.
- Not in this stage (stage 3, as pinballwizz `dkongjr_sync_clocks`): `vram` 2PR RAM
  (`~CLK_12M`), 2K1 and 2K2 (`I_H_CNT[2]`, `I_H_CNT[6]`).
- Core patch `dkongjr_colour_clock_enables` (32 changed lines). `make elab`,
  `make check` passed. Build (user, 15:59): WNS 14.663, WHS 0.118, `no_clock` 764
  (798), unconstrained internal endpoints 2517 (2603). Hardware: colours and sprites
  correct (user, 2026-12-07).

Stage 3 survey (2026-12-08, read only, upstream `162b087` plus the stage 1 and 2
patches; pinballwizz comparison of the shared files in 3j):

Clock sinks left after stages 1 and 2 (`dkongjr_top.v` nets, upstream line numbers):

| Net                                 | Sinks                                                      |
|-------------------------------------|------------------------------------------------------------|
| `W_CLK_12288M` (`hv` `O_CLK` = `H_CNT_r[0]`, a register) | top processes 229 (ROM fetch sequencer: `phase`, `ROM_A`, ROM data registers), 799 (`multsample`, `WAVROM_ADDR`), 851 (`dac_di` limiter); `adec` `I_CLK12M` (243, 267, 290); `sound` `I_CLK1` (101, 129); `hv` 67 (`H_BLANK`, `V_CLK`); port B of `U_3A4A` (DMA read) and `U_6PR` (object read) |
| `~W_CLK_12288M`                     | `romdata` port B (`roms`: CPU, video, sound ROM; `wav_rom`: samples); port A of `U_3C4C`, `U_3B4B`, `U_3A4A` (CPU RAM), `U_6PR` (DMA write); `vram` 2PR RAM |
| `W_H_CNT[0]` (6.144 MHz)            | `Z80IP` `CLK2X`; `sprite_dma` `I_CLK` (comment says 3.072 MHz); `SOUND_CPU` `I_CLK` (`I8035_CLK`) |
| `W_CPU_CLK` = `W_H_CNT[1]` (3.072 MHz) | `Z80IP` `CLK`; `adec` `I_CLK` (109, 117 falling)       |
| data clocks                         | `hv` `V_CLK` (82, 91); `adec` `W_VBLK` (125), `W_1C_Q[0]` (308), `I_VBLK_n` asynchronous clear (109); `sound` `I8035_ALE` falling (96); `vram` `I_H_CNT[2]`, `I_H_CNT[6]` with `I_H_CNT[9]` asynchronous clear (189, 200) |

MiSTer-only modules (no pinballwizz counterpart in 3j):

- `dkongjr_wav_sound.v` (4 instances), `dkongjr_dac.sv`, `dkongjr_iir_filter.v`: every
  register already on `W_CLK_24576M`; sample rates come from counters (`I_DIV` 2229,
  `div` 512). No conversion. Their inputs come from domains stage 3 converts
  (`W_6H_Q` from `obj`, `W_5H_Q` from `adec`, `W_D_S_DAT` and `I8035_PBI` from the
  sound CPU, `WAVROM_D` from `wav_rom` port B); these crossings stay untimed until
  stage 3 is complete. Out of scope: their multiplies (`I_DMA_DATA * W_VOL` in each
  `wav_sound`, `I_SND_DAT * expval`, the IIR products) map to DSP48; the pinballwizz
  copies set `use_dsp = "no"`.
- `dkongjr_logic.v`: the only clocked cell, `logic_74xx109`, was used only by `obj`
  U_8N, removed in stage 1. `adec` uses the combinational 138 and 139. No change.
- `dkongjr_rom.v`: port B of `roms` and `wav_rom` on `~W_CLK_12288M`; to `CLK_24M`
  with an enable at the falling edge of `W_CLK_12288M` (`dpram_vivado` `enable_b`, tied
  to 1 by `vivado_rom_enables`). Port A (download, `W_CLK_24576M`) is unused with
  `ROM_INIT = 1`.
- 12.288 MHz processes in `dkongjr_top.v` (229, 799, 851): to `CLK_24M` with an
  enable at the rising edge of `W_CLK_12288M` (`W_CLK_12288M` low in the cycle before).
  The ROM fetch sequencer (229) drives the ROM address that the falling-edge port B
  read samples; that phase relation (one `CLK_24M` cycle) stays the same with enables.
- Not in the Basys 3 build: `hiscore.v`, `pause.v` (instantiated in the MiSTer top
  `Arcade-DonkeyKongJunior.sv` only), `z80ip_f.v`. The `U_3C4C` port B (high-score
  access) is already on `I_CLK_24576M`.

Stage 3 scope, as a result: the 3j files (pinballwizz `dkongjr_sync_clocks`,
`t48_xtal_enable`), plus `dkongjr_rom.v` port B and the three 12.288 MHz processes in
`dkongjr_top.v`. No change to `dkongjr_wav_sound.v`, `dkongjr_dac.sv`,
`dkongjr_iir_filter.v` or `dkongjr_logic.v`.

Open before stage 3 edits:

- Tree: `~/Documents/retro_comp_fpga/MiSTer-devel/Arcade-DonkeyKongJunior_MiSTer`,
  upstream `master` at `162b087`. Branch `Port-to-Basys-3` created and ported
  (2026-12-08, user pass for the download, Vivado and `/tmp`): `make port` 38 s,
  all patches applied (stages 1 and 2 included), `make check` passed. Not committed.
- `CLK_CE` (default 0, MiSTer unchanged): stage 3 needs it for the Z80, T48 and
  derived-clock changes (method above); stages 1 and 2 stay unconditional.

Stage 3 (2026-12-08):

- pinballwizz hunks applied as they are (`patch -l`): `T80as.vhd`, the four T48
  files, `dkongjr_adec.v`, `dkongjr_dma.v` (fuzz 2); `i8035ip.v`, `dkongjr_sound.v`,
  `dkongjr_hv_count.v` partly, rest by hand.
- By hand:
  - `dkongjr_bram.v`: `ram_1024_8_8` (`I_CLKA_EN`, `I_CLKB_EN`) and `ram_1024_8`
    (`I_CLK_EN`) ANDed into the `dpram` `enable_a/b`; output gates on `I_CE*` as
    before.
  - `i8035ip.v`: `ram_64_8` `I_CE` = `I_CLK_EN`.
  - `dkongjr_sound.v`: `sound_prog` (`ram_4096_8`, start-up copy through `I_WE0`)
    `I_CE` = `I_CLK1_EN`, `DO` register enabled (pinballwizz reads a PROM every
    cycle; the MiSTer RAM also writes, so one access per edge as before).
  - `dkongjr_hv_count.v`: `CLK_CE` parameter, H process on `W_CLK12P`/`W_CE12P`.
    V counter enable: exact copy of the H process case item `V_CL_P + H_OFFSET*2`
    with the precedence of `H_BL_P`, `H_BL_W`, `V_CL_W + H_OFFSET*2` (pinballwizz
    decodes `H_CNT == V_CL_P`, no `H_OFFSET` there).
  - `dkongjr_vram.v`: `I_CLK12P`/`I_CE12P` (2PR port A, was `~CLK_12M` =
    `W_CLK_12288M` rising), `I_CLK15P`/`I_CE15P` (2K1). 2K2 unchanged: `O_ESBLKn`
    is unconnected in `dkongjr_top`, removed in synthesis.
  - `z80ip_t.v`: `CLK_F`, `CEN_p`, `CEN_n` passed to T80as.
  - `dkongjr_top.v`: `CLK_CE` parameter, clock/enable pairs as pinballwizz
    (`W_CLK12P/N`, `W_CLK6P`, `W_CLK3P/N`, `W_CLK15P`, `W_CE*`); Z80, RAMs
    (`U_3C4C` port B `hs_*` enable 1), DMA, adec, hv, vram, T48, sound; processes
    229, 799, 851 on `W_CLK12P`/`W_CE12P`. `romdata` port B on `W_CLK12N` without
    enable: read every cycle with `CLK_CE = 1`, `ROM_A` and `WAVROM_ADDR` change only
    at the 12.288 MHz rising enable, so the data is the same (no overlap with the
    `vivado_rom_enables` hunk on `enable_b`, `dkongjr_rom.v` unchanged).
  - Wrapper: generic `CLK_CE => 1` (`basys3/dkongjr_basys3_new.patch`).
- Core patches `dkongjr_sync_clocks` (242 changed lines) and `t48_xtal_enable`
  (16), as pinballwizz. `make diffs`, `make check` passed. Parse compile of the
  changed sources (`xvlog --relax`, `xvhdl`): passed, upstream warnings only.
- `make roms ROMDIR=~/Documents/roms` (user pass; this host has no `~/roms`),
  `make elab` passed (`hv_count` and `sound` with `CLK_CE=1`). Elab warnings besides
  timescale: upstream only (`dkongjr_dma` `I_RSTn` open, adec `I_DB` 8 to 4, wave DMA
  address and IIR `div` widths, unused `dpram` outputs). `make audit`: every CHECK is
  `enable_b` on a single-port wrapper with port B unused; no `enable_a` open.
- Build (agent, user request, 2026-12-08 12:00, 4 min 15 s, `metrics.csv`): synthesis
  98 s, implementation 65 s. `check_timing`: `no_clock` 0 (764 after stage 2),
  unconstrained internal endpoints 0 (2517), only `no_input_delay` 23 and
  `no_output_delay` 31 (board ports). WNS 14.876 ns, WHS 0.050 ns (5350 endpoints),
  all constraints met. Clock utilization: BUFGCTRL 2 (MMCM `clkout1`, 1701 clock
  loads, and the feedback), MMCM 1, no BUFH/BUFR, no fabric clocks. LUT 3000, FF
  1629, LUT as memory 33, BRAM tile 39/50, DSP 12. Bitstream
  `basys3/dkongjr_basys3_dkongjr.bit`.
- Build dkongjrj (agent, user request, 2026-12-08 12:16, 3 min 49 s, `metrics.csv`):
  same figures as dkongjr (`no_clock` 0, unconstrained 0, WNS 14.876 ns, WHS
  0.050 ns, LUT 3000, BRAM 39). Bitstream `basys3/dkongjr_basys3_dkongjrj.bit`.
- Hardware dkongjr (user, 2026-12-08): graphics correct, no glitches.
- Hardware dkongjrj (user, 2026-12-08): "looks good".
- Hardware pass (user, 2026-12-09): "dkjr has the hardware pass". Stage 3 done.
- Quartus (agent, user request, 2026-12-09, `make quartus`, working tree, `CLK_CE = 0`,
  Quartus 17.0.0 build 595 Lite, project last built with 17.0.2): full compilation
  successful, 0 errors, 0 critical warnings, 81 warnings. Timing: setup slack 0.322 ns,
  hold 0.243, recovery 3.573, removal 0.941, minimum pulse width 0.344. "Not fully
  constrained" infos (core derived clocks unconstrained on MiSTer, expected). Fitter:
  ALM 14,118/41,910, registers 19,444, block memory bits 2,106,401, RAM blocks 286/553,
  DSP 41/112, PLL 3/6. Elapsed 15:51:43, CPU 00:43:31 (fitter 15:48:36 elapsed, 40 min
  CPU, machine asleep (user)). No upstream reference run (`REF=162b087`),
  so resource figures are not compared.
- `tools/dev/quartus.sh` fix (2026-12-09): the working tree copy split file names on
  spaces (MRA files in `releases/`), first run failed before compiling. Now
  NUL-separated (`ls-files -z`, `xargs -0`).
- READMEs (2026-12-08, draft for user review): `basys3/README.md` Clock section and
  core changes (stages 1 to 3, pinballwizz credit), `README.txt` Basys 3 section.
  `dkongjr_basys3_readme.patch` rebuilt with `git diff --no-index` (corepatch refuses
  creation patches), `readme_basys3_section.patch` by corepatch. `make check` passed.
  corepatch.sh line count skipped added lines starting with `--` (reported 0 for
  `README.txt`), patch content correct. Fixed (user request, 2026-12-08): shared
  `patch_changed_lines` in `tools/dev/env.sh`, counts by the `@@` hunk lengths, used
  by `corepatch.sh` and `diffs.sh` (same fault). Refactored into one function instead
  of two regex fixes. Matches `diffstat` on all 508 patches in `forks/`, now 10 for
  `README.txt`.

## 3p. Stages 1 and 2 behind CLK_CE (user, 2026-12-09)

Decision (user, 2026-12-09, DK 3c answer F): the MiSTer build must stay unchanged
("we can't test on MiSTer, all I can do is try not to break their build"). Stages 1
and 2 (3o) were unconditional (agent decision, pinballwizz precedent). Now behind
`CLK_CE` as stage 3.

- Method as stage 3: per register `W_x_CLK = CLK_CE ? CLK_24M : <original clock>`,
  `W_x_CE = CLK_CE ? <enable> : 1`. Negedge processes on the Basys 3 side take the
  inverted original clock on the MiSTer side (same edge). `CLK_CE = 1`: the 3o logic
  unchanged (edge detect registers `W_H9_D`, `W_5L_EN` feed the enables only).
- `generate` where a clock/enable pair cannot express the original: 6H latch
  (`obj`), 1EF asynchronous self-reset (`col_pal`).
- 8N: first an equivalent register on both sides (agent). Rule (user, 2026-12-09):
  "so long as we're not changing mister files just because we think we know better
  than them". Now `generate`: `CLK_CE = 0` the upstream `logic_74xx109 U_8N`
  instance, `CLK_CE = 1` the register. Same review: upstream comment of the
  `sprite_dma` clock line restored ("3.072 Mhz", stage 3 had corrected it), 6H latch
  branch with the upstream commented-out `else` lines. `CLK_CE = 1` logic unchanged
  (no Basys 3 rebuild needed). Elab both, `make check` passed.
- `dkongjr_obj`, `dkongjr_vram`, `dkongjr_col_pal`: parameter `CLK_CE` (default 0),
  passed by `dkongjr_top`. The three instance lines are in
  `dkongjr_colour_clock_enables` (adjacent to its `CLK_24M` instance hunks, a stage 3
  hunk there overlaps). Order for regeneration: stage 2 patch before stage 3.
- `dkongjr_sync_clocks`: context only (`vram` module line, one offset).
- Checks: `make elab` (`CLK_CE = 1`) passed, `dkongjr_top` alone (`xpr_elab.py`,
  defaults `CLK_CE = 0`, `ROM_INIT = 0`) passed, `make check` passed, `make audit`
  unchanged. `make elab GENERICS=CLK_CE=0` not possible (generic of the core top, not
  of the wrapper).
- READMEs: "on MiSTer too" removed, `CLK_CE` covers all three stages
  (`basys3/README.md`, `README.txt`), patches regenerated.
- Basys 3 rebuild (agent, 2026-12-09 07:46, dkongjr, `metrics.csv`): `no_clock` 0,
  unconstrained 0, WNS 13.737 ns, WHS 0.076 ns (was 14.876 / 0.050, placement), all
  met, BUFG 2 (MMCM only), LUT 3002 (was 3000), FF 1629, BRAM 39. `$readmem` of both
  ROM files read. Bitstream 983,600 bytes (was 1,229,584): compression saved 9,668,256
  bits (was 7,700,384), more than all ROM data (about 0.9 Mbit), so placement, not
  ROM content. `make check` passed after the README patches.
- `make quartus` (agent, 2026-12-09, working tree, `CLK_CE = 0`): successful, 0
  errors, 0 critical warnings, 95 warnings (81 before 3p). Setup slack 0.483 ns, hold
  0.255. ALM 14,062 (was 14,118), registers 19,487 (19,444), RAM blocks 286, DSP 41.
  Elapsed 21:34, CPU 31:33. The added warnings: 28 x 332060 ("determined to be a
  clock", `H_CNT_r` bits, the original derived clocks back on MiSTer), 10240 latch
  `W_6H_Q` (upstream latch kept). Not compared with upstream (`REF=162b087`).
- Upstream reference (agent, user request, 2026-12-09): `make quartus REF=162b087`
  (09:36) and the working tree after the 8N, comment and 6H fixes (10:11), Quartus
  17.0.0, `CLK_CE = 0`, `ROM_INIT = 0`. Fitter summaries identical apart from the
  timestamp: ALM 14,092, registers 19,494, RAM blocks 286, DSP 41, setup slack 0.567
  ns, hold 0.246 ns. Working-tree map report holds the `CLK_CE = 0` generate branches
  (`g_8n_109`, `g_6h_latch`, `g_1ef_clk`), upstream none (distinct runs).
- Warnings 95 vs 85 upstream. Same set apart from line numbers, plus: 2 x 10036
  `W_CPU_CLK`, `WB_CLK_06144M` assigned but never read (`dkongjr_top.v`, upstream
  nets kept, their uses replaced by the clock/enable pairs), 8 x 10222 parameter
  declarations behaving as local parameters (`dkongjr_hv_count.v` 7 from the
  `CLK_CE` port list, `dkongjr_top.v` 1 from the `ROM_INIT` port list), no change
  of value. No 332060 difference.
- Hardware (user, 2026-12-09): built, loaded, verified. 3p done.

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-11-10 | survey, spec, plan           | approved (user)              |
| 2026-11-11 | base port (3a), build        | not finished, on hold (user) |
| 2026-11-11 | 8-bit samples (3b)           | elab passed, build by user   |
| 2026-11-11 | ROMs from .mem files (3c)    | synthesis 18 min, BRAM 39/50 |
| 2026-11-11 | hardware test                | white screen (user)          |
| 2026-11-11 | ROM enables (3d), build      | bitstream, 25 min            |
| 2026-11-11 | hardware test                | works (user)                 |
| 2026-11-13 | basys3/ at repo root (3e)    | check, elab, build by user   |
| 2026-11-15 | Pmod swap (3f)               | check, elab, build by user   |
| 2026-11-16 | alternative set (3g)         | roms, check, build by user   |
| 2026-11-16 | rom_mem.v XPM option (3h)    | check, elab                  |
| 2026-11-16 | READMEs, clocks on hold (3i) | check                        |
| 2026-11-18 | dkongjrj hardware            | pass (user)                  |
| 2026-11-19 | clock enable comparison (3j) | CPU, adec apply, rest manual |
| 2026-11-19 | shared shell (3k)            | elab, check, build by user   |
| 2026-11-19 | shell build, hardware        | pass (user), setup/hold met  |
| 2026-11-19 | shared third-party (step 4)  | check passed, no HDL change  |
| 2026-11-20 | high scores (3l)             | elab, check passed           |
| 2026-11-20 | high scores build, hardware  | pass, then faults (user)     |
| 2026-11-20 | high scores reverted (3l)    | fork at 0c6f8cd, check       |
| 2026-12-02 | ROMs on XPM sprom (3m)       | check, elab passed, synth    |
|            |                              | 1:18 (was 12:55), BRAM 39/50 |
| 2026-12-02 | XPM build, hardware (user)   | pass, build about 5 min      |
| 2026-12-07 | sprite faults (3n), 12-07    | 12-07 build faulty, 12-02    |
|            | and 12-02 builds (user)      | build correct, build         |
|            |                              | dependent                    |
| 2026-12-07 | clock enables stage 1 (3o):  | elab, check passed, build by |
|            | sprite engine                | user                         |
| 2026-12-07 | stage 1 build, hardware      | pass (user), WNS 15.164, WHS |
|            |                              | 0.062, no_clock 798          |
| 2026-12-07 | clock enables stage 2 (3o):  | elab, check passed, build by |
|            | tile colour, palette         | user                         |
| 2026-12-07 | stage 2 build, hardware      | pass (user), WNS 14.663, WHS |
|            |                              | 0.118, no_clock 764          |
| 2026-12-08 | stage 3 survey (3o)          | scope fixed, no MiSTer-only  |
|            |                              | module change                |
| 2026-12-08 | tree ported (`make port`)    | check passed                 |
| 2026-12-08 | clock enables stage 3 (3o)   | diffs, check, elab, audit    |
|            |                              | passed                       |
| 2026-12-08 | stage 3 build (agent)        | no_clock 0, unconstrained 0, |
|            |                              | WNS 14.876, WHS 0.050        |
| 2026-12-08 | stage 3 hardware, dkongjr    | graphics correct (user)      |
| 2026-12-08 | stage 3 build dkongjrj       | same timing as dkongjr       |
| 2026-12-08 | stage 3 hardware, dkongjrj   | looks good (user)            |
| 2026-12-09 | Quartus, CLK_CE = 0 (agent)  | compiled, 0 errors, setup    |
|            |                              | 0.322, hold 0.243            |
| 2026-12-09 | stage 3 hardware pass        | pass (user), stage 3 done    |
| 2026-12-09 | stages 1-2 behind CLK_CE (3p)| elab both, check passed      |
| 2026-12-09 | 3p build, Quartus (agent)    | Basys 3 met, Quartus passed  |
| 2026-12-09 | Quartus vs upstream 162b087  | fit identical, +10 warnings  |
| 2026-12-09 | 3p hardware                  | pass (user), 3p done         |
