# Missile Command Basys 3 port: porting specification

Status: base port (3a, 3b) and clock enables (3c) built, hardware test failed (flash
every 2 s, section 3c). Shared shell refactor (3d): built, flash remains. Cause found
in the netlist simulation (3e): core patch `vivado_res_tristate`. Build and hardware
test passed (user, 2026-11-24), mouse speed defaults set (section 4). Core changes
behind Verilog defines (3g, 2026-12-09): build and hardware test passed.

## 1. Upstream

| Item       | Value                                                                    |
|------------|--------------------------------------------------------------------------|
| Repository | <https://github.com/MiSTer-devel/Arcade-MissileCommand_MiSTer>           |
| Commit     | `5c0e6d4530d251e0da93477cacff1e152c564539` (2025-12-09)                  |
| SRC_DIR    | `rtl`                                                                    |
| Board      | MiSTer (DE10-Nano, Cyclone V), Quartus project                           |
| Board top  | none for the Basys 3: `Arcade-MissileCommand.sv` is the MiSTer `emu` top |
| Romset     | `missile.zip`, local in `~/roms` (section 2, revision)                   |

## 2. Survey (2026-11-18, clone in `MiSTer-devel/`)

- Core by JimmyStones (Jim Gregory, 2022), Verilog, GPL-3.0 (`LICENSE`, file
  headers). CPU `bc6502` (Bird Computer, non-commercial use). POKEY by Mark Watson
  (non-commercial use). `jtframe_resync` (Jotego) only in the MiSTer top.
- Files (`files.qip`): `missile.v`, `sync.v`, `micro.v`, `dpram.v`, `dpvram.v`,
  `spram.v`, `ls42.v`, `trackball.v`, `pause.v`, `hiscore.v`, `bc6502/`, `pokey/`.
  Inferable RAM, no Altera megafunctions apart from the PLL (`pll.v`).
- Clocking: `clk_10M` (10 MHz) with `ce_5M` (pixel), plus derived clocks:

  | Clock             | Source                            | Users                     |
  |-------------------|-----------------------------------|---------------------------|
  | `negedge clk_10M` | `clk_10M`                         | `dpvram` port b, MUSHROOM |
  | `s_phi_0`         | `s_phi_x \| s_phi_extend` (LUT)   | `bc6502`, MADSEL count    |
  | `s_J7`            | `s_phi_2 \| hcnt[1]` (LUT)        | `pokey`                   |
  | `s_OUT_n`         | address decode (LUT), async reset | F9 output latch (CTRLD)   |

  `s_phi_0` is the 6502 clock (1.25 MHz, stretched for the third colour bit). The
  sources of all derived clocks are registers on `clk_10M`.
- Video: 320 pixels x 256 lines at 5 MHz, 15.625 kHz, 61.0 Hz, horizontal game,
  256 x 231 visible. 3-bit RGB from an 8 x 4 colour RAM. Syncs active high.
- Sound: POKEY, 4 channels, 6-bit unsigned `audio_o`.
- ROM loading: at run time through `ioctl` index 0 (`dn_addr`, `dn_wr`, `dn_data`)
  into writable `dpram` instances:

  | Range     | ROM                             | Size  | Instance                  |
  |-----------|---------------------------------|-------|---------------------------|
  | 0000-0FFF | `035820` + `035821`             | 4 KB  | `pgrom0` (CPU 5000-5FFF)  |
  | 1000-1FFF | `035822` + `035823`             | 4 KB  | `pgrom1` (CPU 6000-6FFF)  |
  | 2000-2FFF | `035824` + `035825`             | 4 KB  | `pgrom2` (CPU 7000-7FFF)  |
  | 3000-301F | `035826-01.l6` (write mask)     | 32 B  | `L6`                      |

  MRA index 3 (hiscore configuration) and index 4 (NVRAM): not used.
- RAMs: video/work RAM 16 KB (`dpvram`, bit write enables, read port on the falling
  edge), colour RAM 8 x 4 (`spram`).
- Block RAM estimate (RAMB36): program ROM 3, video RAM 4, scan doubler 1: about 8 of
  50.
- Inputs: `in0` (coin, start 1/2, player 2 fire, or trackball counts when CTRLD is
  high), `in1` (vblank, self test, slam, player 1 fire), `in2` and `switches` (DIPs).
- Trackball: `trackball.v` turns `ps2_mouse` (MiSTer format: `[7:0]` status byte,
  `[15:8]` X, `[23:16]` Y, `[24]` toggle per packet) or a digital joystick into
  trackball clock and direction. Mouse speed (`status[15:14]`, MiSTer default 25 %),
  joystick speed (`status[13]`).
- Mouse buttons (`status[12:11]`, MiSTer default LMR): mouse left, middle, right =
  left, centre, right base.
- DIPs (MRA, default `00 00`): language 2 bits, coinage 2, starting cities 2, bonus
  city 3, trackball speed 1. Fixed in the MiSTer top: upright, no coin multipliers,
  bonus credit off.
- Romset: local `missile.zip` (older MAME names `035820.02` etc.). 6 of 7 CRCs match the
  MRA (rev 3). `035822.02` (CRC a1cd384a) differs from the MRA `035822-03e.kl1`
  (CRC 1a2f599a): revision 2. Local `missile2.zip`: other revision, no PROM.
- Not ported: `hiscore.v`, `pause.v`, `jtframe_resync`, analog joystick mode.

## 3. Plan (user, 2026-11-18)

### 3a. Base port

- Fork: branch `Port-to-Basys-3` (user). Metadata here, layout as the other
  MiSTer-devel ports: `B3_DIR=basys3`, project `basys3/missile_basys3.xpr`,
  `basys3/tools/`, `basys3/roms/`, `machine.conf`, archive in `dloads/`.
- Clock (user, 2026-11-18: option A, replaced by option B in section 3c). Pixel 5 MHz,
  scan doubler 20 MHz (4 x pixel, as Defender).
  - Option A: core unchanged. One MMCM, VCO 600 MHz (M 6, D 1), 20 MHz (O 30) for the
    scan doubler and wrapper, 10 MHz (O 60) for the core. The derived clocks stay as
    MiSTer runs them. Assumed: Vivado propagates `clk_10M` through the LUTs and times
    them (it does not, section 3c). Exception to the one-clock rule.
  - Option B: refactor the core to `clk_10M` with clock enables: `bc6502` with a clock
    enable, POKEY on `clk_10M` with an enable, F9 latch and MADSEL count synchronous.
    Changes a third-party CPU and the cycle timing of the MADSEL / video RAM pipeline
    (one `clk_10M` period shift of the CPU edges). Not chosen first: option A keeps the
    core diff to upstream minimal. Chosen after the first hardware test (section 3c),
    without the timing shift.
- ROMs at build time (`missile_rom_init.patch`): `ROM_INIT` parameter on `missile`
  (default 0, MiSTer unchanged), `init_file` on `pgrom0..2` and `L6`. `dpram.v` reads
  `init_file` with `$readmemh` in a generate block when it is set. No derived Vivado
  copy as in Defender: the inferable upstream `dpram.v` takes the parameter directly
  (one file less, Quartus unaffected). The `.mem` files are project sources
  (`$PPRDIR/roms/`), found by name in synthesis.
- Vivado errors (`vivado_nettype.patch`), accepted by Quartus:
  - Ports without a net type under `default_nettype none` (VRFC 10-1103, and
    10-845 on operators): `wire` added in `missile.v`, `micro.v`, `spram.v`,
    `trackball.v`.
  - `default_nettype none` carries over to the files compiled after it (`addsub.v`
    failed): each file that sets it ends with `default_nettype wire` (`dpram.v`,
    `dpvram.v`, `ls42.v`, `micro.v`, `missile.v`, `spram.v`, `sync.v`, `trackball.v`).
  - Declarations in unnamed blocks (VRFC 10-552, `missile.v`, `sync.v`, `micro.v`):
    not patched, the core `.v` files are SystemVerilog in the `.xpr`
    (`SFType="SVerilog"`).
  - Identifiers used before their declaration in `missile.v` (VRFC 10-3380): warning
    in SystemVerilog, also in synthesis (Synth 8-6901, first build 2026-11-18).
- Wrapper: `missile` and `trackball` (Verilog) instantiated through VHDL component
  declarations. With `entity work.<module>` synthesis cannot type constant port
  connections (`'0'`, `(others => '0')`: Synth 8-2784, 8-2396, first build
  2026-11-18). `make elab` did not report it.
- Risks of option A, to check at the first build: the F9 output latch is clocked by
  an address decode (`s_OUT_n`, glitches possible, as on MiSTer), the 6502 and POKEY
  clocks are LUT outputs (Vivado inserts BUFGs or routes them on fabric). Result:
  section 3c.
- `basys3/tools/make_missile_roms.sh`: ROMs selected by CRC (romset names differ
  between MAME versions), cut into `missile_pgrom0..2.mem` and `missile_l6.mem`.
  Revision 2 and revision 3 of `035822` accepted (user, 2026-11-18).
- Wrapper `missile_basys3.vhd`: PS/2 mouse host (new), `trackball.v` (as the MiSTer
  top, 10 MHz), buttons, switches, scan doubler (31.25 kHz VGA, sw13 15 kHz),
  scanlines (sw14), delta-sigma DAC (6-bit) to the PmodAMP2 on JA, sw15 audio off.
  Core syncs active high, inverted for the scan doubler. 10 MHz domain: core, mouse,
  trackball, inputs. 20 MHz: video sampling, scan doubler, DAC.
- `ps2_mouse.vhd` (`NEW_SRCS`): FF (reset) every 500 ms until a mouse answers, F4
  after AA 00, stream mode after FA. Packets synchronized on bit 3 of the first byte.
  A packet AA 00 in stream mode also triggers F4 (rare, costs one packet).
  led15 shows stream mode.
- License (open, user): the fork root has the upstream `LICENSE` (GPL-3.0). The MIT
  terms of the port additions are in `basys3/LICENSE` (Defender: root `LICENSE`, new
  there). The wrapper and README point to `basys3/LICENSE`.

### 3b. Controls (user, 2026-11-18)

- USB mouse on the USB-HID port (user: the mouse is detected by the Basys 3 IO demo).
  The PIC24 presents it as a PS/2 mouse. A new PS/2 mouse host module sends the
  enable command (F4) after reset and after a self-test-passed byte (AA, hot plug),
  receives the 3-byte packets and writes the MiSTer `ps2_mouse` format.
- Mouse buttons: MiSTer default order LMR (user): left, middle, right = left,
  centre, right base.
- One USB device at a time (no hub): mouse or keyboard, selected by sw10 (3i). Coin,
  start and test on the buttons.
- Board IO (user, 2026-11-18):

  | Input       | Function                                                      |
  |-------------|---------------------------------------------------------------|
  | sw0-sw9     | DIPs in MRA bit order: language 0-1, coinage 2-3, cities 4-5, |
  |             | bonus city 6-8, trackball speed 9. All down = MRA default     |
  | sw10-sw11   | mouse speed: 25, 50, 100, 200 % (`trackball.v`)               |
  | sw13-sw15   | 15 kHz video, scanlines, audio off, as the other ports        |
  | btnU        | coin                                                          |
  | btnL / btnR | start 1 player / 2 players                                    |
  | btnD        | self test (held)                                              |
  | btnC        | reset                                                         |

- CX40 on JXADC as fallback (user): `trackball.v` digital joystick mode moves the
  cursor, fire = centre base. Mouse and digital joystick work at the same time in
  `trackball.v` (joystick mode 0), no mode switch.

### 3c. Clock enables (user, 2026-11-18: option B)

- First hardware test (user, 2026-11-18): monitor locked (scanlines visible), no
  picture, a full-screen flash about every 2 s, no sound. Mouse (led15, led0-2) and
  btnC (reset stops the flashing) worked. Reading (confirmed by the user's choice of
  the fix, not proven on hardware): the CPU runs, colour RAM writes work, nothing
  visible in the video RAM, POKEY silent.
- Build reports: timing met, but 2252 register pins without a clock (TIMING-17).
  `s_phi_0` and `s_J7` (LUT outputs of `clk_10M` registers) drive BUFGs. Vivado does
  not propagate `clk_10M` through the register outputs, so the CPU, POKEY and their
  paths to and from `clk_10M` are untimed. `s_phi_0` combines `s_A7_1`, `s_B8` and
  `hcnt[1]`, which change on the same `clk_10M` edge (glitches). The CPU samples data
  launched on that edge a few ns earlier (race, upstream relies on the new value, as
  in simulation).
- Refactor (`missile_clock_enables.patch`, refactoring favoured over a minimal fix):
  - Enables: rising edges of `s_phi_0` and `s_J7`, sampled on the falling edge of
    `clk_10M`. Both are decoded from `clk_10M` registers, stable at the falling edge.
  - `bc6502` on the falling edge of `clk_10M`, `rdy = ~pause & s_phi_0_ce`. It samples
    the values of the preceding rising edge, as with `s_phi_0` as its clock in
    simulation, and its outputs change before the next rising edge, as before. No
    cycle shift. Paths: half a `clk_10M` period (50 ns), timed.
  - `bc6502.v`: `rdy` gates all registers except the critical reset sequencer
    (`cres`, 8 cycles after reset), changed to step with `rdy`. Modification noted in
    the file header (Bird Computer license: derived works state origin and change).
  - MADSEL count: falling edge of `clk_10M` with `s_phi_0_ce`.
  - POKEY: falling edge of `clk_10M`, `enable_179 = s_J7_ce`, `wr_en` gated with it.
    The POKEY is written for a fast clock with `enable_179` (Atari 800 core), its files
    are unchanged.
  - F9 latch: `clk_10M`, loads at the rising edge of `s_OUT_n`, synchronous reset.
  - MiSTer uses the same files: the change applies there too, same behaviour.
- Rejected: option A variant (register the decoded clocks on the falling edge, BUFGs,
  generated clock constraints on netlist names). Keeps derived clocks and depends on
  synthesis names.
- Simulation (`sim/`, dev only): `missile_tb.sv` runs the core with the ROM files and
  writes a hash of video, CPU writes and audio per frame; `run.sh` compiles a given
  `rtl/` with xsim. Reference: the fork `rtl/` before the refactor. Equal traces = same
  behaviour. xsim needs two workarounds in the POKEY (not in the fork): a simulation
  copy of `pokey_noise_filter.v` (`audclk` blocking) and `my_key` of the keyboard
  scanner forced to 0. Both blocks assign a signal twice in a block sensitive to it,
  which oscillates in zero time in xsim (Verilator, synthesis: no effect).

### 3d. Shared shell (user, 2026-11-23)

- Picked up from the other session (user, 2026-11-23). Fault of 3c still open: flash
  every 2 s on hardware, title screen in RTL and netlist simulation.
- Last build (2026-11-18): timing met (WNS 32.710 ns, WHS 0.028 ns). `no_clock` 1:
  latch `sc` in `bc6502.v` (shift carry, `always @(ir or d or ci)`, held in the
  `default` branch), enabled by `ir[7]`. The latch is transparent whenever `sc` is used
  (`c = ~ir[7] ? sc : ci`): not taken as the cause.
- Refactor (maintainability, organization rule): the port moves to the shared shell
  (`forks/shell/SPEC.md`, `PS2_MOUSE`), as Centipede. Removed from this port: the own
  `ps2_mouse.vhd` (`NEW_SRCS`), synchronizers, scan doubler, VGA, DAC and JA code of
  the wrapper, the per-fork `third_party/` copies (`dac.vhd`, `scandoubler_new.v`
  without the scanline fix). `machine.conf` `B3_SHELL=1`. Effect: one board-side
  implementation for all MiSTer-devel ports, the scan doubler with the scanline fix,
  the shell mouse host (tested on Centipede).
- Changes of board behaviour by the shell:
  - btnD: coin in the shell. Self test stays on btnD: the top passes '0' as `btnD` to
    the shell and synchronizes btnD itself.
  - LEDs: the shell drives them (`LED_EXT` false). led15 (stream mode) and led0-2
    (bases) dropped.
  - Keyboard: optional, sw10 down (3i); mouse and keyboard share the USB-HID port.
- Top: `clk_sys` 10 MHz (core, `SYS_MHZ => 10`), `clk_vid` 20 MHz (4 x the 5 MHz pixel
  rate). `AUDIO_BITS => 6` unsigned, `SYNC_HIGH => true`. RGB: bits 7-2 of each 8-bit
  core colour (the core replicates 1 bit per colour to 8), as the old wrapper.
  PS/2 lines through `IOBUF` (Centipede: with a plain 'Z' assignment Vivado leaves the
  read path unconnected). Trackball, DIP mapping, sw10-sw11 mouse speed, CX40 on JXADC
  (shell `joy`, stick fire = centre base) unchanged.
- Core patch `vivado_sc_latch`: `sc` default `1'b0` instead of holding (no latch).
  Same value wherever `sc` is used.
- If the flash remains: debug build with CPU status on the LEDs, then the netlist
  simulation past frame 122 (2 s), run time to be agreed.
- Files: metadata `third_party/` and `basys3/ps2_mouse_new.patch` removed, wrapper,
  XDC, `.xpr` patches regenerated (`make diffs`), `missile_basys3_readme.patch`
  regenerated (board side, third-party additions, LED text removed, latch bullet).
  `sim/` unchanged (test bench on the top ports, which are unchanged).
- Checks: `make check`, `make elab` passed (2026-11-23).
- Build (user, 2026-11-23): WNS 24.153 ns, WHS 0.117 ns, all timing checks 0. Flash
  remains.

### 3e. Flash: netlist trace (2026-11-24)

- Method: top-level simulation of the RTL and of the funcsim netlist of the user's
  synth_1 checkpoint, both tracing every change of the CPU address register `ma`
  (scratch test benches in `~/tmp/mc_trace`, not tracked). RTL: core copy with the
  POKEY keyboard scanner xsim fixes (3c), `keyboard_response` 00 and 11 give equal
  traces (ruled out).
- Netlist, 140 frames: lit frames 0-3 and 132, nothing drawn between. RTL: title from
  frame 47.
- First divergence at 2.64 ms (frame 0), $7BE8 `BCC`. Code from $7BDB: `LDA $F6`,
  `SEC`, `ORA #$0F`, `SBC $F7`, four `LSR A`, `CMP #$08`. Inputs ($4800, trackball
  counters, CTRLD) equal in both.
- Second `LSR A` ($7BE3): RTL A 7F to 3F, C 1. Netlist A 7F to 00, C 0. Sequencer
  states (`s_sync`, `s_exec`, ...) and `ir` equal. The netlist result bus `res`
  stays 00 in the exec cycle.
- Cause: `res` in `bc6502.v` defaults to `8'bz` when no source drives it. Vivado
  converts it to logic with `*_tristate_oe` registers for every register loaded from
  `res` (a, x, y, sp, flags, 2849 netlist references). The converted logic differs
  from the RTL.
- Fix, core patch `vivado_res_tristate`: default `8'h00`. Every load from `res`
  (a, x, y, sp, the flags) is gated by a condition that selects a driver: same
  values. Only `8'bz` in the core (`rtl/`).
- Not verified on a netlist yet (needs synthesis): user build and hardware test.
  Netlist re-check after the build: new funcsim netlist, compare `ma` at 2.64 ms.
- Files: `patches/vivado_res_tristate.patch` (`make corepatch`), README bullet "CPU
  result bus", `missile_basys3_readme.patch` regenerated.
- Checks: `make check`, `make elab` passed (2026-11-24).

### 3f. Synthesis time: program ROMs on XPM (user, 2026-12-02)

- Problem: synthesis 24:00 of a 27-min build (user build 2026-11-25), the longest of
  the MiSTer-devel ports. Log (`synth_1/*.vds`): RTL Optimization Phase 2 5:59, Cross
  Boundary and Area Optimization 12:23. The three 4 KB program ROMs (`pgrom0..2`,
  `rtl/dpram.v` with `init_file`) are not in the block RAM report: Vivado built them
  as LUT ROMs (LUT2 8365, MUXF7 5215, about 18600 LUTs in all). Block RAM in use: 8
  RAMB18 (video RAM) and 1 RAMB36 (scan doubler).
- Method, as Zaxxon (section 3l) and Xevious: the shared `rom_mem.v` with `XPM = 1`
  (`xpm_memory_sprom`, `MEMORY_OPTIMIZATION = "false"`): block RAM from the `.mem`
  file without the content analysis. 4 K depth is a power of two: no rounding, one
  RAMB36 per ROM, 3 more tiles.
- Refactor (maintainability, as Zaxxon and Robotron): derived copy
  `sources_1/new/dpram_vivado.v` of `rtl/dpram.v` (`DERIVED=dpram.v:dpram_vivado.v`),
  in the project in place of `rtl/dpram.v`. With `init_file` set, the instance is a
  ROM through `rom_mem.v` (`NEW_SRCS`, identical copy): port B reads (the CPU side),
  port A (the MiSTer download) unused, `q_a` 0. `XPM = 1` for `address_width` 12 and
  more (`pgrom0..2`), inferred for smaller ROMs (`L6`, 32 bytes, LUTs as before).
  Without `init_file` the copy keeps the upstream RAM. No core change: `missile.v`
  and `rtl/dpram.v` as before (MiSTer unchanged).
- Same timing: read latency 1 clock, registered when `enable_b` is high, as
  `dpram.v`. The XPM output register starts at 0 (upstream: X in simulation).
- Checks: `make check`, `make elab` passed (2026-12-02). Synthesis-only run
  (`tools/dev/synth.tcl`, 2 threads, nice 19, copy in `~/tmp/mc_xpm`): 1:04 (was
  24:00), Cross Boundary and Area Optimization 22 s. LUTs 1571 (was about 18600),
  MUXF7 3 (was 5215), RAMB36 4 (was 1), RAMB18 8. No init file messages: the XPM
  macros read `missile_pgrom0..2.mem`.
- Registers 957 (was 1119): FDRE 532 (611), FDSE 77 (159), FDCE and FDPE unchanged.
  Not traced: the old LUT ROMs had their own output registers, possibly replicated.
  Build and hardware test by the user.

### 3g. Core files: upstream as the default path (user, 2026-12-09)

- Rule (forks/SPEC.md section 1, core files of MiSTer forks): change core files only
  where the Basys 3 needs it; the default path is the upstream code as written. User:
  "so long as we're not changing mister files just because we think we know better
  than them". Audit (2026-12-09): `missile_clock_enables`, `vivado_sc_latch` and
  `vivado_res_tristate` changed the MiSTer path. Rework approved (user, "go for it").
- Method: Verilog defines, set in the Basys 3 `.xpr` only (sources_1 `<Config>`,
  `<Define Name=... Val="1"/>`, as TimePilot `MISTER_K503`). Quartus does not set them:
  the `` `else `` branches hold the upstream text verbatim.

  | Define               | Patch                   | Basys 3 path                     |
  |----------------------|-------------------------|----------------------------------|
  | `MISSILE_CLK_CE`     | `missile_clock_enables` | CPU, MADSEL, POKEY, F9 on        |
  |                      |                         | clk_10M with enables (`micro.v`, |
  |                      |                         | `missile.v`)                     |
  | `BC6502_CRES_RDY`    | `missile_clock_enables` | `cres` steps with `rdy`          |
  | `BC6502_RES_ZERO`    | `vivado_res_tristate`   | `res` default `8'h00`            |
  | `BC6502_SC_NO_LATCH` | `vivado_sc_latch`       | `sc = 1'b0` before the case      |

- Unconditional (additive, unused on MiSTer): `s_phi_0_ce` port and logic in
  `micro.v`, its wire and connection in `missile.v`. Quartus may report it as unused.
- `bc6502.v` header comment: names the three defines (in `missile_clock_enables`).
- `sim/run.sh`: `DEFINES`, default the four Basys 3 defines; `DEFINES=""` simulates
  the upstream paths.
- Patches regenerated in order (res_tristate, sc_latch, clock_enables), each base with
  the other two applied. `README.MD` section and `basys3/README.md` core changes
  updated.
- Checks (2026-12-09): `make elab` (defines set) passed; `xpr_elab.py` on a copy of
  the `.xpr` without the defines passed; `make check` passed; RTL sim 1 frame with the
  defines ran. `git diff 5c0e6d4`: every `` `else `` branch equals upstream.
- Build and hardware test passed (user, 2026-12-09). Open: `make quartus REF=5c0e6d4`
  in the Quartus batch (forks/SPEC.md section 7).

### 3h. Mouse speed fixed, outline on sw10 (user, 2026-12-09)

- Mouse speed: the 200 % response is right (user). sw11-10 removed. Top generic
  `MOUSE_SPEED : std_logic_vector(1 downto 0) := "11"` (`rtl/trackball.v` codes:
  0 25 %, 1 50 %, 2 100 %, 3 200 %, the MiSTer OSD order), kept to change the speed
  in the code. sw11 unused.
- Outline on sw10, up = on: shell input `frame_sw` (shell SPEC section 19.5).
  Superseded by 3i (shell SPEC 19.6): sw10 selects keyboard/mouse, outline on F5.
- Refactoring (org rule): `FRAME=1` build path removed: top generic `FRAME`, Makefile
  `FRAME`, `GENERICS`, `_frame` name, help lines; `build.tcl` unchanged (called with
  the `.xpr` only, as the keyboard ports). README: `FRAME=1` bullet removed, IO table
  (sw10 outline, sw11 unused), mouse speed text. Patches: `fork_makefile` (header),
  `missile_basys3_readme`, `basys3/missile_basys3_new.patch`.
- Checks (2026-12-09): `make elab`, `make check` passed. Build and hardware test
  passed (user, 2026-12-09).

## 3i. Keyboard on the mouse port, sw10 selects (user, 2026-12-10)

- Shell SPEC 19.6: `PS2_MOUSE` builds both keyboard and mouse host; input `mouse_sw`
  selects, '1' mouse, '0' keyboard. `frame_sw` removed; F5 outline in keyboard mode.
- Top: `mouse_sw => sw(10)`, `kbd_btn` added. sw10 up = mouse, down = keyboard.
  Keyboard: arrows move; Left Ctrl / Space / X = left / centre / right base. Stick
  fire or Left Ctrl on the centre base, keyboard Ctrl masked from the centre so it
  fires the left base only. 1/2 start, 5 coin.
- README: keyboard controls, sw10 function; "no keyboard" removed.
- Status: shell copy and top changed. `make check` / `make elab` passed. Build and
  hardware test passed (user, 2026-12-10).

## 4. Open items

- Flash (3e): fixed, hardware test passed (user, 2026-11-24).
- Mouse pointer speed (user, 2026-11-24): sw9 and sw11-10 inverted in the top, all
  down = trackball fast, mouse 200 %. sw9 down is no longer the MRA default (README).
  Wrapper patch and readme patch regenerated, check and elab passed. Build, hardware
  test (user): mouse speed right. Not done, not needed: `clock_base` lower, 200 %
  saturation, shell `E8`/`F3`.
- Self test (user, 2026-11-24): btnD held did not suit a latched cabinet switch
  (test switch on with the coin door open). Moved to sw12, up = on (shell SPEC
  section 13), synchronized (`test_meta`, `test_s`). btnD to the shell: coin, as
  btnU. Wrapper and readme patches regenerated, check and elab passed. Build and
  hardware test by the user.
- Right edge (user, 2026-11-24): "may be clipping a few pixel columns". Blank review
  (shell SPEC section 14): the shell blanks only hcnt 257, a copy of column 0, all
  256 columns shown. FRAME build (user, 2026-11-26): outline complete, closed.
- FRAME option (user, 2026-11-25, shell SPEC section 15): shell import, top generic
  `FRAME`, `build.tcl` in the Scramble form, Makefile `FRAME=1` (`_frame`), README.
  `fork_makefile`, `missile_build_tcl`, `missile_basys3_readme`, `basys3/*.patch`
  regenerated. Check and elab (both) passed. xsim (`tb_frame.v`) not run: zero-delay
  oscillation at 100 ps (iteration limit), before any video. Not investigated.
- Mouse speed switches dropped, outline on sw10: section 3h (2026-12-09).
- Fork branch `Port-to-Basys-3`: created (user, 2026-11-23).
- User: confirm `basys3/LICENSE` for the MIT terms (section 3a).
- User: first build and hardware test (mouse, buttons, CX40, sound).
- Hot plug of the mouse (AA 00 in stream mode): not tested.
- Simulation: the start input did not start a game (screen stays at PRESS START),
  audio_o stayed 0. POKEY behaviour not covered by the equivalence test yet.

## 5. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-11-18 | survey of the clone, plan    | spec draft                   |
| 2026-11-18 | plan (user)                  | clock A, romsets, IO chosen  |
| 2026-11-18 | base port (3a, 3b)           | elab, check passed           |
| 2026-11-18 | build (user)                 | synthesis failed, wrapper    |
|            |                              | literals (Synth 8-2784)      |
| 2026-11-18 | component declarations       | elab, check passed           |
| 2026-11-18 | build, hardware test (user)  | flash every 2 s, no picture, |
|            |                              | no sound (section 3c)        |
| 2026-11-18 | clock enables (3c)           | elab, check passed           |
| 2026-11-18 | simulation, 600 frames       | traces equal to reference,   |
|            |                              | title and attract screens    |
| 2026-11-18 | simulation, 700 frames,      | traces equal, game not       |
|            | coin 200, start 400          | started, audio 0 in both     |
| 2026-11-18 | build, hardware test (user)  | clock enables: still flash   |
|            |                              | every 2 s                    |
| 2026-11-19 | top-level sim, RTL           | lit frame 2 (boot), title    |
|            | (missile_basys3_tb.v)        | from frame 47                |
| 2026-11-19 | top-level sim, synth netlist | frames 0-10 equal to RTL     |
|            | (funcsim_netlist.tcl)        | (frame 2 hash f8858700)      |
| 2026-11-19 | board checks (user)          | flash with all sw down, no   |
|            |                              | mouse, no JXADC. btnC held:  |
|            |                              | no flash, release: flash     |
| 2026-11-23 | shared shell refactor (3d),  | elab, check passed, build by |
|            | `vivado_sc_latch`            | user                         |
| 2026-11-23 | build (user)                 | timing met, flash remains    |
| 2026-11-24 | netlist and RTL `ma` traces  | diverge at $7BE3 `LSR A`:    |
|            | (3e)                         | `res` 8'bz conversion        |
| 2026-11-24 | `vivado_res_tristate`        | elab, check passed, build by |
|            |                              | user                         |
| 2026-11-24 | build, hardware test (user)  | pass, no flash               |
| 2026-11-24 | sw9, sw11-10 inverted        | build, hardware test (user): |
|            |                              | pass, mouse speed right      |
| 2026-11-24 | self test btnD to sw12       | check, elab, build by user   |
| 2026-11-25 | FRAME option                 | check, elab, build by user   |
| 2026-11-26 | FRAME build (user)           | outline complete (Sylvania,  |
|            |                              | manual H position), right    |
|            |                              | edge closed                  |
| 2026-12-02 | program ROMs on XPM (3f)     | check, elab passed, synth    |
|            |                              | 1:04 (was 24:00), LUTs 1571  |
| 2026-12-02 | XPM build, hardware (user)   | pass                         |
| 2026-12-09 | core files behind defines    | elab (both), check passed,   |
|            | (3g)                         | build by user                |
| 2026-12-09 | 3g build, hardware test      | pass                         |
|            | (user)                       |                              |
| 2026-12-09 | mouse speed fixed, outline   | elab, check passed, build by |
|            | on sw10 (3h)                 | user                         |
| 2026-12-09 | 3h build, hardware (user)    | pass                         |
| 2026-12-10 | keyboard/mouse switch (3i)   | elab, check passed; build,   |
|            |                              | hardware pass (user)         |
