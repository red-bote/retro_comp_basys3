# Xevious Basys 3 port: porting specification

Status: passes on hardware (user): `sxevious` 2026-12-03, `xevious` 2026-12-04;
current tree (`8fda1c4`) rebuilt for `xevious` and passed 2026-12-15. Selected from
`forks/MiSTer-devel/SURVEY.md` section 7.3, rank 4 (user, 2026-12-01).

## 1. Upstream

| Item       | Value                                                                    |
|------------|--------------------------------------------------------------------------|
| Repository | <https://github.com/MiSTer-devel/Arcade-Xevious_MiSTer>                  |
| Commit     | `84b679c0ee8d36ae144cf3092a3c1cfed5e270de` (2025-12-09)                  |
| ZIP_SHA256 | from `make fetch`                                                        |
| SRC_DIR    | `rtl`                                                                    |
| Board      | MiSTer (DE10-Nano, Cyclone V), Quartus project                           |
| Board top  | none for the Basys 3: `Arcade-Xevious.sv` is the MiSTer `emu` top        |
| Romsets    | MRA `Xevious.mra` (`xevious`, with `namco50/51/54.zip`), MRA             |
|            | `Super Xevious.mra` (`sxevious`, parent `xevious`), merged               |
| License    | no `LICENSE` file, terms in the file headers (Dar: educational use only, |
|            | no redistribution of synthesized files with roms), as Galaga             |

## 2. Survey (2026-12-01, agent, local clone `MiSTer-devel/Arcade-Xevious_MiSTer`,
master at `84b679c`, clean)

- Core by Dar (darfpga), VHDL, top entity `xevious` (`rtl/xevious.vhd`), the same
  family as the Galaga port: T80se (`rtl/cpu/`, the five T80 files equal Galaga's),
  `dpram.vhd` (equals the Galaga and Pac-Man upstream file), `gen_ram.vhd` (equal),
  `mb88.vhd`, `sound_machine.vhd`, `sound_lpf.vhd` (differ from Galaga's).
- CPUs: three Z80 (T80se). Namco customs as MB88 programs: 50xx (2 KB), 51xx and
  54xx (1 KB each), from the romset. Sound: WSG with PROM tables in `rtl/`
  (`sound_seq.vhd`, `sound_samples.vhd`), 54xx through `sound_lpf`. No sampled sounds
  (the survey "samples" flag is the wave PROM file name). `audio` 16 bits unsigned.
- Clocking: one clock `clock_18` (MiSTer PLL 18.000 MHz, board 18.432 MHz), clock
  enables, `clock_18n = not clock_18`. No logic-made clocks. Same MMCM setting as the
  Galaga port possible (18.4375 MHz, scan doubler 24.583 MHz).
- Video: `gen_video.vhd`, RGB 4/4/4 (`red.vhd`, `green.vhd`, `blue.vhd` PROM tables),
  `video_hs`, `video_vs` (inverted in the MiSTer top), `blank_h`, `blank_v`,
  `video_en`. Vertical game (MRA `vertical (cw)`), `flip`, `h_offset`, `v_offset`.
- ROMs (`dn_addr[16:0]`, 88 KB image, `xevious` parts):

  | Offset      | MRA parts                          | Size  | Instance            |
  |-------------|------------------------------------|-------|---------------------|
  | 00000-10FFF | `xvi_1` to `xvi_18` (14 parts)     | 68 KB | `sram` (`dpram`     |
  |             | CPU programs, tiles, sprites       |       | 17-bit address)     |
  | 11000-11FFF | `xvi_9.2a`                         | 4 KB  | `terrain_2a`        |
  | 12000-13FFF | `xvi_10.2b`                        | 8 KB  | `terrain_2b`        |
  | 14000-14FFF | `xvi_11.2c`                        | 4 KB  | `terrain_2c`        |
  | 15000-157FF | `50xx.bin`                         | 2 KB  | `cs50xx_prog`       |
  | 15800-15BFF | `51xx.bin`                         | 1 KB  | `cs51xx_prog`       |
  | 15C00-15FFF | `54xx.bin`                         | 1 KB  | `cs54xx_prog`       |

  `sram` is read by all CPUs and the video through one bus (`rom_bus_addr_o`). Its
  range is 128 KB, its contents 68 KB: as Pac-Man, the ROM length per name from a
  generated package (`rom_depth`), so the inferred ROM is 68 KB, not 128 KB. Palettes,
  RGB and sound PROMs are VHDL constant tables in upstream `rtl/`.
- The ROM `dpram` instances are written `work.dpram generic map` without the
  `entity` keyword (7 places), as Galaga.
- RAM: `gen_ram` (4 KB x 2, 2 KB x 3, sprite RAMs) and one `dpram` (2 KB). Block RAM
  estimate (RAMB36): `sram` about 17, other ROMs about 6, RAMs about 5, shell 1-2:
  about 30 of 50. `rom_mem.v` `XPM` 0 (inferred): the Pac-Man notes give about 20 min
  synthesis for 55 KB, Galaga (42 KB) took 159 s. `XPM` 1 would round `sram` to the
  next power of two (128 KB, 32 tiles).
- Inputs (MiSTer top, active high): per player up, down, left, right, fire (zapper),
  coin, start. The bomb (blaster) buttons go into `dip_switch_b` bits 0 and 4 (active
  low, `~m_bomb1`, `~m_bomb2`). Service (`key_service`, momentary). Self test
  (`status[6]`, OSD on/off: latched). 8-way joystick, two buttons.
- DIP switches: `dsw = ~MRA bytes` (MiSTer top). `Xevious.mra` default "00,1d",
  `Super Xevious.mra` "00,80". A: coin A (0-1), bonus (2-4), lives (5-6), cabinet (7).
  B: flags award bonus life (9), coin B (10-11), difficulty (13-14), freeze (15).
- High scores: `hiscore.v` (81 bytes). Flash saving on hold (`docs/hiscore-flash.md`).
- Local romsets (`~/roms`): `xevious.zip` holds all 20 `Xevious.mra` parts,
  including `50xx.bin`, `51xx.bin`, `54xx.bin`. `sxevious.zip`, `namco50.zip`,
  `namco54.zip` not present: Super Xevious cannot be built or tested locally.
- Pixel select expressions (lines 734-735) are parenthesized (no Galaga Synth 8-509
  case found by search). A synthesis check before the first user build (Galaga
  precedent) is proposed.

## 3. Plan (proposal, for user decision)

1. Tooling as Galaga: `machine.conf` (`DERIVED=dpram.vhd:dpram_vivado.vhd`,
   `NEW_SRCS` `rom_mem.v`, `B3_SHELL=1`), MMCM VCO 885 MHz: 18.4375 MHz core,
   24.583 MHz scan doubler (decision A).
2. ROMs at build time: core patch `xevious_rom_init` (generic `ROM_INIT`, `rom_file`,
   `init_file` on the seven ROM `dpram` instances with the entity keyword, `dpram.vhd`
   `init_file`). `dpram_vivado.vhd` from the Pac-Man copy with its ROM length
   package (`xevious_roms_pkg`, written by `make roms`). Sets (decision B): `xevious`
   (default) and `sxevious` in the ROM script, `sxevious` untested.
3. Wrapper `xevious_basys3.vhd`: RGB 4/4/4 to 6 bits, `AUDIO_BITS` 16, syncs as the
   MiSTer top, offsets 0, pause and hiscore tied off. Picture sideways.
4. Inputs (decision C): fire on Left Ctrl and the stick button, bomb on the shell's
   fire 2 key (X) and, with sw12 up, the CX78+ second button (two-button pad as
   Scramble and Defender, JXADC 4 inout). btnL/btnR start, btnU coin. Service btnD
   (held). Self test sw11 (shell SPEC section 13 exception for CX78+ ports).
   Both players on the same controls, as MiSTer (`m_*2` from the same inputs).
5. DIP switches (decision D): sw0-sw7 invert the MRA default bits of DSW A (coin A,
   bonus, lives, cabinet), sw8-sw9 difficulty (B bits 13-14), sw10 flip screen. Coin
   B, flags award, freeze fixed at the MRA default.
6. Checks: `make elab`, `make audit`, `make diffs`, `make check`, synthesis check
   (agent, on request). Bitstream by the user.

Decisions for the user:

- A. Clock: 18.4375 MHz as Galaga (proposal), or 18 MHz as MiSTer.
- B. Sets: `xevious` default, `sxevious` in the script but untested (proposal), or
  `xevious` only.
- C. Bomb on key X and the CX78+ pad (sw12), self test on sw11 (proposal).
- D. DIP mapping as item 5.
- E. Branch `Port-to-Basys-3` at `84b679c`: created by the agent, base port go ahead.

Answered (user, 2026-12-01): A 18.4375 MHz. B `xevious` and `sxevious` (untested). C bomb
on key X and the CX78+ second button with sw12 up. With sw12 down (CX40, one button):
bomb on fire with the stick held down (user). Agent reading, to confirm on hardware:
the zapper is off while down is held with fire, down still moves the ship, the
combination works on the merged controls (keyboard Left Ctrl with Down too). D as item
5. E branch created by the agent, base port with a synthesis check (no bitstream).

## 3a. Base port (2026-12-01)

- Fork tree: `MiSTer-devel/Arcade-Xevious_MiSTer`, branch `Port-to-Basys-3` at
  `84b679c` (created by the agent, user approval). `machine.conf` (from Galaga, same
  MMCM), `make fetch` (SHA-256 `ec25fbc2...`), first `make project`.
- Core patch `xevious_rom_init` (as Galaga): generic `ROM_INIT`, `rom_file`,
  `init_file` names `xevious_sram`, `_ta`, `_tb`, `_tc`, `_50xx`, `_51xx`, `_54xx` on
  the seven ROM `dpram` instances with the `entity` keyword, `dpram.vhd`
  `init_file`. Both files normalized to LF.
- `dpram_vivado.vhd` (`DERIVED`): the Pac-Man copy with its ROM length package
  (`xevious_roms_pkg`): `sram` held at 68 KB (69632 bytes) of its 128 KB range.
  `rom_mem.v` (`NEW_SRCS`): copy of the Pac-Man file.
- ROM script `make_xevious_roms.sh` / `.py`: sets `xevious` (default) and
  `sxevious`, MRA parts by CRC, image 0x16000 bytes into seven `.mem` files, the
  package `xevious_roms_pkg.vhd` (`rom_depth`, `XEVIOUS_DSW_A`, `_B` from the MRA
  `switches default`). Checked with `xevious.zip` (DIP defaults 00, 1D).
- Wrapper `xevious_basys3.vhd`: JXADC 7 bits inout, CX78+ pad as Scramble (sw12).
  Zapper and blaster: sw12 up pad buttons, Left Ctrl, X. sw12 down fire alone =
  zapper, fire with down = blaster (section 3 answer C). Changed 2026-12-02
  (user) to fire always the zapper, then reverted (user, hardware test): fire with
  down = blaster only. DIP A = MRA A XOR sw0-sw7,
  B difficulty XOR sw8-sw9, both inverted into the core, B bits 0 and 4 = not
  blaster (as the MiSTer top). Self test sw11, flip sw10, service btnD
  (synchronized, shell `btnD` 0). `SYNC_HIGH` true: `gen_video.vhd` drives `hsync`
  (`not hsync0`) and `vsync` active high (the MiSTer top passes them uninverted).
  RGB 4/4/4, `AUDIO_BITS` 16. Offsets, `test_v`, pause, hiscore tied off.
- XDC: copy of the Scramble XDC (JXADC 5, 6 with pull-downs, no generated clocks).
- `.xpr`: 40 sources (imports, seven `.mem` files, `xevious_roms_pkg.vhd`,
  `rtl/cpu/*.vhd`, `rtl/*.vhd` except `dpram.vhd`, `rom_mem.v`, `dpram_vivado.vhd`,
  the wrapper).
- Fork files: `Makefile` (SET `xevious`, `sxevious`), `basys3/build.tcl`,
  `basys3/LICENSE`, `basys3/README.md`, `.gitignore` (normalized as Pac-Man and Time
  Pilot, entries), `README.txt` section.
- Checks: `make roms`, `make elab` (passed), `make audit` (no findings), `make
  diffs`, `make check` passed. Synthesis check: section 3b.

## 3b. Synthesis check (agent, user approval, 2026-12-01)

- `synth.tcl` on a copy in `/tmp`, 2 threads, nice 19.
- Run 1: Synth 8-509 at `xevious.vhd:739` (sprite graphics address 15 bits xor
  `spflips` 13 bits). Run 2: Synth 8-509 at line 867 (`bg_mask` 9 bits xor a 3-bit
  offset). Vivado stops at the first such error of a module, one per run. Core patch
  `vivado_xor_widths` covers both (four and six lines). `make check` passed.
- Run 3 (both fixes): past elaboration, still in synthesis after 600 s. The VM then
  stalled (kernel `rcu_sched` stall messages 12:18 to 12:35, earlier `soft lockup`
  messages from `vivado` during the Galaga check and the first Xevious runs) and was
  restarted by the user. `/tmp` cleared, no result. No OOM kill logged.
- Likely cause (not confirmed): the inferred 68 KB `sram` ROM (`rom_mem.v` `XPM` 0;
  Pac-Man notes: 55 KB took about 20 min) with the host CPU load of the VM.
- Options (user decision): A rerun with 1 thread under a memory cap
  (`systemd-run --user --scope -p MemoryMax=12G`, DK Jr precedent) with the user
  watching, B `XPM` 1 for `sram` only (block RAM without the content analysis, but
  rounded to 128 KB: 32 tiles, about 44 of 50 in total), C split `sram` in
  `dpram_vivado.vhd` into a 64 KB XPM part and a 4 KB inferred part (17 tiles,
  refactor of the Basys 3 copy), D the user runs `make bitstream` directly.
- User chose D (`FRAME=1`, 13:03 to 14:08, 65 min). From `runme.log`: synthesis 62
  min, of which "Cross Boundary and Area Optimization" took 61 min (all other steps
  under 1 min). Implementation and bitstream under 3 min. `sram` inferred as 131072 x 8
  (ports `ra`, `rb`). The other ROMs are 8 KB or less (Galaga, same ROM sizes: 159 s).
- Result: 6109 LUTs, 1979 registers, 35.5 block RAM tiles (31 RAMB36, 9 RAMB18), 12
  DSPs, timing met. B would add about 15 tiles (over 50), so B is out.
- Expected for C (not confirmed): synthesis in a few minutes, as Galaga.
- User chose C (refactor of the Basys 3 copy `dpram_vivado.vhd`, no core patch).
  A ROM over 64 KB (only `sram`) is split: `rom_lo` 64 KB, `rom_mem.v` XPM 1, file
  `xevious_sram_0.mem`. `rom_hi` the remaining 4 KB, inferred, file
  `xevious_sram_1.mem`. Address bit 16, registered with the read enable, selects
  the output. `make_xevious_roms.py` writes the two files, the xpr lists them.
  `make elab` passed. Synthesis time: user build open.
- User build of C: Vivado segfault (signal 11) in synthesis after about 20 s, after
  the XDC step (`hs_err_pid8803.log`, no stack). Cause: `rom_lo` was an
  `xpm_memory_dprom` with port A unused (the core leaves `sram` `q_a` open, port A
  is the MiSTer download), the Vivado 2020.2 crash noted in `rom_mem.v`. Fix: the
  split ROM is read on port B only. Both parts are single port (`PORT_B` 0) on port
  B's clock, enable and address. `q_a` is 0. `make elab`, `make check` passed.
- Synthesis check of the fix (`synth.tcl`, 1 thread, nice 19, `MemoryMax=12G`):
  completed in 127 s (Cross Boundary and Area Optimization 74 s, was 61 min). Cells
  after synthesis: 24 RAMB36, 9 RAMB18 (28.5 tiles), 12 DSPs. Placement figures:
  user build.

## 3c. CX40 fire on pin 7 (2026-12-02)

- User hardware test: no button function with sw12 down (CX40).
- Every implementation log of the pad ports (Scramble 11-19, Robotron 11-30,
  Defender 12-02, Xevious 12-01) has `CRITICAL WARNING: [Opt 31-430] Found a FDRE
  that its data pin is undriven ... shell/stick_meta_reg[4]`. In the Xevious
  synthesis checkpoint (`net_drivers.tcl`), `pad_meta_reg[0]/D` is driven by the
  JXADC 4 IBUF, `shell/stick_meta_reg[4]/D` has no driver. JXADC 4 is an inferred
  tristate (`'1' when sw(12) = '1' else 'Z'`) read both in the top and through the
  shell port. The shell's CX40 fire register reads no pin.
- Fix (Xevious): explicit `IOBUF` (unisim) on JXADC 4, `I` '1', `T` not sw12, its
  `O` read by both the pad sync and the shell (`stick_in`). Synthesis plus
  opt_design check (1 thread, 155 s): no Opt 31-430, `shell/stick_meta_reg[4]/D`
  driven by `jxadc4_buf/IBUF/O`. `make elab`, `make check` passed.
- `synth.tcl` (tools/dev): options `opt` (opt_design after synthesis, for Opt
  messages) and `dcp=<file>` (checkpoint for `net_drivers.tcl`).
- Scramble, Defender, Robotron: same wrapper pattern and warning. Same IOBUF fix
  applied (user, 2026-12-02), their `PORTING_SPEC.md` files.
- Process note: the first `dpram_vivado.vhd` split edit and the `synth.tcl` edit
  were made through shell here-docs (python), contrary to the no here-doc rule.
  Results equal direct edits.

## 3d. Double POST after configuration (2026-12-02, closed 2026-12-04: reset hold in the
shell, section 4)

- User: after programming, POST, title screen briefly, POST again, then normal
  operation. btnC: one POST. MAME: one POST. MiSTer: not available.
- Board reset: `btnC or not locked` only. The core has no watchdog. CPU1 resets only
  from the core reset. Sub CPUs and customs: latch `reset_cpu_n` written by CPU1.
- Hypothesis (not confirmed): CPU1 restarts itself (jump to 0000), triggered by the
  state after configuration (RAM all zero, btnC keeps RAM contents).
- Debug build (temporary, user approval, to drop after the capture):
  - Core patch `xevious_scope_cpu1`: outputs `dbg_cpu1_*` (address, ena, M1,
    MREQ, INT, NMI, HALT) and `dbg_reset_cpu_n`.
  - Wrapper: JB 1-4, 7-10 = reset, fetch at 0000 (1 ms), `reset_cpu_n`, VBLANK,
    NMI_n, INT_n, HALT_n, fetch at 4000 or above (1 ms). 7-segment: address of the
    fetch before the first fetch at 0000 after the post-reset one, decimal point on
    when captured, cleared by reset. XDC: JB, seg, dp, an enabled.
  - `make elab`, `make check`, synthesis plus opt_design (149 s, no critical
    warnings) passed.
- User results (non-FRAME debug build): intermittent, about 1 in 10 loads. On a
  restart the display shows 36C1: the third byte of `ld (7A18h),hl` at 36BF (task
  routine 36B8-36D7, resume address stored at `(IX)`). Not an instruction start, no
  `C1 36` in the CPU1 ROM. The pin 7 IOBUF hypothesis is dropped.
- Hypotheses (not confirmed): 1 a reset pulse shorter than a clock_18 period
  (`reset` = `btnC or not locked`, not synchronized, asynchronous resets in the
  core) resets part of the T80 (fetch at the operand address, then 0000). 2 a
  corrupted return address.
- Debug build addition (user approval): left decimal point = reset pulse detector
  (set asynchronously by any reset pulse, cleared by the first fetch after a reset
  the clocked logic saw). sw14 up: core reset synchronized to clock_18 (2 FF),
  candidate fix. sw14 also switches the scanlines. `make elab`, `make check`,
  synthesis plus opt_design (165 s, no critical warnings) passed.
- User results: restarts with sw14 down and up, 36C1 each time, left point never
  lit. Hypothesis 1 (reset pulse) ruled out. The synchronized reset does not help.
  T80 check: the address is set with M1 low, MREQ follows one CPU clock later, so
  36C1 is a real opcode fetch (capture logic not at fault).
- Debug build addition: history of the last 16 opcode fetches (address and opcode
  byte, core output `dbg_cpu1_di`), frozen at the first restart. sw0-sw3 select the
  entry (0: the fetch at 0000, 1: 36C1, 2..15 earlier), sw4 up shows the opcode
  byte (00XX). Synthesis plus opt_design (168 s, no critical warnings) passed.
- User results: entries 0-3 read 0000, 36C1, 366F, 366C. Opcode bytes all 00. Fault
  in the capture logic: the byte was taken on a clock enable after MREQ was first
  seen low, but T80 samples DI on that clock enable and M1 rises on it, so the
  branch never ran. Fix: the byte shifts in with the address. `make elab` and
  `make check` passed.
- User results (fixed capture): 0000 3E, "36C1" C2, "366F" FE, "366C" 3A, 045A E9,
  0458 66, 0457 DD. The bytes match ROM 3BBC/3BBF/3BC1 (a 7-segment "b" reads as
  "6"). Path: task dispatcher 0454 (`ld l,(ix+0); ld h,(ix+1); jp (hl)`) resumes
  the task at 3BBC: `ld a,(8063h); cp 05h; jp nz,0000h`. 3B9E-3BE2 sends commands
  to the custom chips through the 06xx (call 0110) and reads 4 bytes into 8060-8063
  (call 00E5). A wrong reply restarts the game (second POST). The CPU1 path is
  sane, the restart is the game's own check.
- Candidate cause (unconfirmed): state without reset that differs at the first
  start after configuration, e.g. in the 06xx logic (`cs06XX_control`, the NMI
  counter) or in the MB88 50xx (`interrupt_pending`, RAM). Since the fault is
  intermittent, the trigger is not deterministic. The clock_18 edges before the
  MMCM locks are a likely source.
- Fix (user approved): `machine.conf` `CLK_SAFE=1`, `clk_wiz_0` regenerated with the
  safe clock startup (BUFGCE on both outputs, enabled 8 clocks after LOCKED). The
  core reset is asserted with the shell reset and released synchronously 1 ms
  (18438 clocks) after it. The sw14 reset option is removed. `forks/tools/dev`
  changes: `clk_wiz.tcl` option `safe`, `project.sh` passes it for `CLK_SAFE=1`.
  `make elab`, `make check` passed (the check regenerates the same `clk_wiz_0`).
  Synthesis plus opt_design passed, no critical warnings. 2 BUFGCE (Netlist 29-345:
  the wizard's SIM_DEVICE is changed to 7SERIES, Xilinx-generated). Debug build kept
  until the hardware test passes.
- Superseded (user, 2026-12-04): split test, either measure alone prevents the double
  POST. Reset hold in the shell only, `CLK_SAFE` removed, `clk_wiz_0` plain BUFG
  again (shell `SPEC.md` section 20).
- User test: at least 10 loads, no restart. Ready to ship (user). Debug build
  removed: core patch `xevious_scope_cpu1` reversed and deleted, wrapper JB,
  7-segment, history and pulse detector logic and ports removed, XDC lines commented
  again. `make elab`, `make check` passed.
- Process note: `synth.tcl` was run on the fork `.xpr` (documented as copy only)
  and left the absolute Path. Restored from the patch-generated copy.

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-12-01 | survey, spec, plan           | decisions answered (user)    |
| 2026-12-01 | base port (3a)               | elab, audit, check passed    |
| 2026-12-01 | synthesis check (3b)         | 2 x Synth 8-509 patched, run |
|            |                              | 3 VM stall                   |
| 2026-12-01 | user build (D)               | 65 min, timing met, hardware |
|            |                              | test open                    |
| 2026-12-01 | split sram ROM (3b, C)       | user build segfault, fixed   |
|            |                              | (single port), synth 127 s,  |
|            |                              | user build open              |
| 2026-12-02 | CX40 fire mapping (user)     | zapper always, down + fire   |
|            |                              | adds blaster, elab passed    |
| 2026-12-02 | CX40 fire pin 7 (3c)         | IOBUF fix, opt check passed, |
|            |                              | user build open              |
| 2026-12-02 | CX40 down + fire (user)      | blaster only (reverted to    |
|            |                              | 3a), elab passed             |
| 2026-12-02 | double POST debug build (3d) | prepared, capture open       |
| 2026-12-02 | build.tcl generics (user)    | always set, clears stale     |
|            |                              | FRAME in .xpr                |
| 2026-12-02 | double POST cause (3d)       | 50xx check 3BBC fails, game  |
|            |                              | restarts                     |
| 2026-12-02 | safe clock startup (3d)      | opt check passed, user test  |
|            |                              | passed (10+ loads)           |
| 2026-12-02 | debug build removed (3d)     | elab, check passed           |
| 2026-12-02 | first commit (user)          | base port and fixes          |
|            |                              | committed together           |
| 2026-12-03 | Super Xevious hardware (user)| pass                         |
| 2026-12-04 | fresh clone, port, build     | hardware pass (user), macOS  |
|            | (`xevious`)                  | VirtualBox, xHCI             |
| 2026-12-04 | build with FRAME built in    | WNS 8.438, WHS 0.062, met,   |
|            | (F5, shell 19.2), `xevious`  | 6412 LUT, 28.5 BRAM tiles    |
| 2026-12-04 | reset hold moved to the      | diffs, check passed, build   |
|            | shell, `CLK_SAFE` removed    | by user                      |
|            | (shell SPEC 20)              |                              |
| 2026-12-04 | reset hold in the shell,     | about 10 loads, no double    |
|            | hardware (user)              | POST, pass                   |
| 2026-12-04 | btnC reset, shell hold       | single POST, pass            |
|            | (user)                       |                              |
| 2026-12-15 | rebuild, current tree        | pass; WNS 8.830, WHS 0.084,  |
|            | `8fda1c4`, `xevious` (user)  | 6407 LUT, 28.5 BRAM tiles    |
