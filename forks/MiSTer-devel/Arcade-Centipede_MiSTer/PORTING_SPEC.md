# Centipede Basys 3 port: porting specification

Status: working on hardware (user, 2026-11-23): derived clock phase fix (section 3c),
mouse, sound, sw11 flip. Backlog in section 3d. Core changes behind Verilog defines,
trackball in a derived copy (3e, 2026-12-09): build and hardware test passed.

## 1. Upstream

| Item       | Value                                                                    |
|------------|--------------------------------------------------------------------------|
| Repository | <https://github.com/MiSTer-devel/Arcade-Centipede_MiSTer>                |
| Commit     | `709666e7e94b0e312b9fa05bdf5ec0d037c4d1d2` (2025-07-23)                  |
| ZIP_SHA256 | `a69244bcba45487acc5ab1af220f5e377175b54c3da41081d86c5d9933a730d9`       |
| SRC_DIR    | `rtl`                                                                    |
| Board      | MiSTer (DE10-Nano, Cyclone V), Quartus project                           |
| Board top  | none for the Basys 3: `Arcade-Centipede.sv` is the MiSTer `emu` top      |
| Romsets    | `centiped.zip` (Rev 4, MRA), optional Rev 3 (`centiped3`, see 2)        |

## 2. Survey (2026-11-20, agent, clone in /tmp)

- Core by lisper (`rtl/centipede.v`, Verilog, from the schematics), MiSTer port by
  Alan Steremberg. CPU T65 (`rtl/T65/`, VHDL; `bc6502` via `p6502.v` also present).
  Sound: POKEY (`rtl/pokey/`, Verilog, converted from Mark Watson's VHDL), 8-bit
  unsigned output (`audio_o`).
- Clocking: MiSTer PLL `clk_12` (`clk_sys`, core `clk_12mhz`) and `clk_24` (video,
  `ce_pix` = `clk_24` / 4). The core derives and clocks logic on internal signals:
  `s_6mhz`, `s_6mhz_n` (divider of `s_12mhz`), `s_1h`, `s_8h`, `s_32h`, `s_256h_n`,
  `s_16v`, `s_6_12`, `blank_clk`, several with asynchronous set/reset (about 20
  `always` blocks). `clk_6mhz_o` out.
- ROM loading: at run time through `dn_addr` (16-bit) / `dn_data` / `dn_wr` (`ioctl`
  index 0), image layout from the MRA:

| Offset | Size  | Contents (Rev 4 / Rev 3)            | Instance (`centipede.v`)      |
|--------|-------|-------------------------------------|-------------------------------|
| 0000   | 8 KB  | `136001-407..410` / `-307..310`     | `dpram #(13) rom` (program)   |
| 2000   | 2 KB  | `136001-211.f7`                     | `pf_rom_0`                    |
| 2800   | 2 KB  | `136001-212.hj7`                    | `pf_rom_1`                    |
| 3000   | 256 B | `136001-213.p4`                     | `dpram #(8) vprom` (sync)     |

- `dpram.v` (JimmyStones generic, Verilog): inferable, `init_file` parameter with
  `$readmemh` already present. No derived Vivado copy expected (`DERIVED` empty).
- RAM: work RAM 1 KB (`spram #(10,8)`), playfield RAM (`pf_ram_dp`, 4 x
  `ram_256x8dp`), color RAM (`color_ram`, 16 x 4), all inferred Verilog. `nvram.v`
  (high scores to the MiSTer HPS, 64 bytes, EAROM), `pause.v` (OSD pause, dimming).
- Block RAM estimate: ROM 12.25 KB, RAM about 2 KB: about 4 to 6 of 50 RAMB36 tiles.
- DIP switches from the MRA (`default="00,54,02"`): `sw1_i` = x"54" (language
  English, 3 lives, bonus 12000, difficulty, credit minimum 1), `sw2_i` = x"02"
  (coinage 1C_1C, untimed, no bonus coins).
- Inputs (`playerinput_i`, active low): coin R/C/L, self test, cocktail, slam, start
  2/1, fire 2/1. `joystick_i` (8 bits, two players), `trakball_i` (8 bits, h/v
  direction and clock pairs) from `trackball.v` (JimmyStones, PS/2 mouse packets
  `ps2_mouse[24:0]`, speed setting `status[16:14]`). Mouse button 1 ORed into fire.
- Video: 9-bit RGB (3/3/3), 15 kHz, active-high or low syncs to be checked, vertical
  game (MiSTer `screen_rotate`, `rotate_ccw=1`).
- Romsets: the first local `~/roms/centiped.zip` held the Rev 3 program ROMs
  (`136001-307..310`, CRCs `5ab0d9de 4c07fd3e ff69b424 44e40fa4`), graphics and
  PROM identical to Rev 4. The pinned commit removed `Centipede (Rev 3).mra`
  (setname `centiped3`, zip `centiped.zip|centiped3.zip`, MiSTer `_alternatives`);
  its CRC list is in the parent commit `f2f1991`. Since 2026-11-20 (user) the local
  `centiped.zip` is Rev 4: all 7 CRCs of the MRA match (`c4d995eb bcdebe1b 66d7b04a
  33ce4640` program, `880acfb9 b1397029 6fa3093a`).
- Upstream has no `LICENSE` file at the root.

## 3. Plan (decisions: user, 2026-11-20)

1. Tooling: `machine.conf` as Naughty Boy: `BOARD_TOP` empty, `B3_DIR=basys3`, MMCM
   VCO 600 MHz, 12 MHz (`MMCM_O0=50`) and 24 MHz (`MMCM_O1=25`), `B3_SHELL=1`.
2. Clocking (user): keep the upstream derived clocks, declare them as generated
   clocks in the XDC (precedent: Naughty Boy `hcnt0`, BurgerTime sound clocks).
   Conversion to clock enables to the backlog.
3. Input (user): USB mouse on the Basys 3 USB-HID host connector in place of the
   keyboard. The PIC24 presents the mouse as a PS/2 mouse; the host must send the
   enable command (`F4`) before the mouse streams packets, so the PS/2 lines need a
   host-to-device transmitter (open drain, `inout`). The shared shell has
   `ps2_clk` / `ps2_dat` as inputs (keyboard, receive only). PS/2 mouse handling in
   the shared shell (user, 2026-11-20: shared makes sense; Missile Command also uses
   a PS/2 mouse and `trackball.v`): shell generic `PS2_MOUSE`, design in
   `forks/shell/SPEC.md` section 11. The Centipede top makes the board PS/2 pins
   `inout` and drives them low from the shell's `ps2_clk_oe` / `ps2_dat_oe`. Packets
   from the shell port `mouse` (MiSTer `ps2_mouse[24:0]` format) to `trackball.v`.
   Coin, start: buttons (shell `joy`, btnU/btnD coin, btnL start 1, btnR start 2).
   Fire: mouse button 1 and joystick fire (JXADC). Joystick directions on JXADC kept
   (`joystick_i`). Trackball speed fixed at 100 % (`mouse_speed` 0).
4. Video (user): picture sideways, as Zaxxon (no rotation).
5. ROMs at build time: core patch, parameter `ROM_INIT` and `init_file` names on the
   `rom`, `pf_rom_0`, `pf_rom_1`, `vprom` `dpram` instances (`$readmemh` files in
   `basys3/roms/`). `make roms SET=centiped|centiped3` (default `centiped`, Rev 4)
   from the MRA CRC lists (Rev 3 list from commit `f2f1991`), files found by CRC.
6. Wrapper `centipede_basys3.vhd` on the shell: DIPs fixed at the MRA defaults,
   `sw1_i` x"54", `sw2_i` x"02", no switches (user, 2026-11-20: DIPs deferred).
   Audio 8-bit unsigned, RGB 3 bits to 6 (`expand6`). `nvram` and `pause` not
   instantiated (no HPS, no OSD); `hs_*` ports tied.
7. Checks: `make elab`, `make diffs`, `make check`; bitstream by request.
8. Later: high scores in Quad-SPI flash (as Pac-Man, DK), clock enables, README,
   GitHub fork.

Answered (user, 2026-11-20): default `SET` `centiped` (Rev 4 zip now local), PS/2
mouse in the shared shell, DIP switches deferred (fixed defaults).

Backlog: DIP mapping on sw0-sw12 (16 DIP bits, 13 switches).

## 3a. Base port (user, 2026-11-20: go ahead)

- Fork tree: `MiSTer-devel/Arcade-Centipede_MiSTer` (clean clone found there, user:
  use it), branch `Port-to-Basys-3` at `709666e`, `make fetch` (SHA-256 verified).
- Core patch `centipede_rom_init`: module parameter `ROM_INIT` (default 0); 1 gives
  the four ROM `dpram` instances the `init_file` names `centipede_prog.mem`,
  `centipede_pf0.mem`, `centipede_pf1.mem`, `centipede_vprom.mem` (upstream
  `dpram.v` already has `init_file` with `$readmemh`). No derived Vivado copy.
- Core patch `vivado_verilog2001`: Vivado synthesis reads `.v` as Verilog 2001.
  `centipede.v`: the `always` block with declarations named (`tb_sample`).
  `trackball.v`: block named (`movement`), the four inputs declared `wire` (Vivado
  rejects untyped inputs under `default_nettype none`, also with the file type
  SystemVerilog: tried, synthesis failed), `default_nettype wire` restored at the end.
  `trackball.v` is also the last Verilog file in the `.xpr`. `make elab` compiles
  Verilog as SystemVerilog, where the T65 port `do` is a keyword: `machine.conf`
  `ELAB_VERILOG=rtl/centipede.v` compiles it as Verilog (dev tool option,
  `forks/SPEC.md` section 5).
- First build (user, 2026-11-20): synthesis failed in `trackball.v`. The agent had
  dropped the `trackball.v` part of the patch after the elab tool change, from `make
  elab` alone (elab reads it as SystemVerilog; synthesis does not). Restored;
  synthesis of a clean copy passed (71 s). Rule: check a core change with synthesis,
  not only `make elab`.
- Build (agent, 2026-11-20, after the fix): bitstream `centipede_basys3_centiped.bit`,
  timing met (WNS +36.030 ns, WHS +0.053 ns), 1661 LUTs, 5 block RAM tiles.
  CRITICAL WARNING Opt 31-430 (D pin of `shell/ps2_clk_meta_reg`,
  `ps2_dat_meta_reg` undriven) and DRC RPBF-3 (buffering incomplete on `ps2_clk`,
  `ps2_dat`), with a plain `'Z'` assignment and with explicit `IOBUF` instances (now
  in the top). The routed checkpoint shows both D pins driven by `ps2_*_buf/IBUF/O`
  from the pad (agent, Tcl trace): the messages come before the `IOBUF` macro is
  expanded. To confirm with the mouse on hardware.

## 3b. Hardware test, gated clocks, flip (2026-11-21 to 2026-11-23)

- First load (user): white screen, sync and scanlines present. Debug build (scratch
  copy, CPU status on the LEDs): CPU clock, reset, ROM fetch, color RAM writes all
  active, CPU at 0x38xx at frame start. Simulation (xsim, POKEY stubbed: the converted
  `complete_address_decoder.v` and `pokey_keyboard_scanner.v` loop in xsim, their
  combinational blocks list their own outputs): picture mostly black with red and
  green from frame 2. Later load (user, 2026-11-23): game runs, sound, mouse control;
  tiles and static imagery correct, sprites recognizable with artifacts. The white
  screen was not seen again; cause not isolated.
- Sprite artifacts: two clocks gated in logic from the 12 MHz clock, `s_6_12 =
  ~(s_6mhz & s_12mhz)` (`xxx1`, horizontal blank) and `blank_clk = ~s_12mhz &
  (h_counter[3:0] == 1111)` (`s_256hd`, `s_256h2d`, `vblankd`: sprite line buffer
  clear, `mob_n`). A LUT gating a clock can glitch (`s_6_12` when `s_6mhz` falls on the
  rising 12 MHz edge). Core patch `vivado_gated_clocks`: both on the falling 12 MHz
  edge with an enable (`s_6mhz`; `h_counter[3:0] == 1111`), same edges. Build:
  `multiple_clock` 4 to 0, timing met (WNS +35.203 ns, WHS +0.055 ns).
- Flip (user): sw11 inverted, down = flipped, up = not flipped (`scrn_flip_i <= not
  sw(11)` in the top).
- Hardware test (user, 2026-11-23): sprites still not clean. White screen of the
  first load: probably the btnC-after-load effect of the second environment
  (`forks/shell/SPEC.md` section 12), not this core.

## 3c. Derived clock phase (2026-11-23)

- Paths from the 12 MHz clock into the clocks made from h_counter bits (routed
  checkpoint, Tcl trace): `mr` to `gry` (sprite line buffer to sprite picture),
  h_counter into the `negedge s_6mhz` blocks with `h_counter[3:1]` enables (motion
  object picture latches), RAM data into the CPU (`phi0a`). The derived clock edge
  comes from the same 12 MHz edge as the source register change. In a zero-delay
  simulation (and the core's design, from simulation) the logic on the derived clock
  sees the new value; in hardware with hold met it sees the old one: sprite pixels one
  12 MHz cycle off.
- Core patch `vivado_derived_clocks` (replaces `vivado_gated_clocks`): the
  `s_6mhz` ... `s_256h` bits come from `h_clk`, a copy of `h_counter[9:0]` on the
  falling 12 MHz edge (reset value as h_counter). Derived edges then come half a period
  after the 12 MHz registers change: new values captured, as in simulation. As data at
  the rising 12 MHz edge `h_clk` equals `h_counter`. Also in the patch: the two gated
  clocks of 3b (`xxx1` enable now `h_counter[0]`, the undelayed bit, as the original
  gate). XDC generated clocks on `h_clk_reg[n]`.
- Build (agent): timing met (WNS +25.427 ns, WHS +0.075 ns), `no_clock`,
  `unconstrained_internal_endpoints`, `multiple_clock`, `generated_clocks` all 0.
  `make check`, `make elab` passed. Load attempts failed while the board dropped from
  the VM (OHCI USB 1.1 controller: `unable to open ftdi device`, `unable to configure
  bitbang mode`); loaded after reconnect.
- Hardware test (user, 2026-11-23): working well after btnC (sprites clean, sound,
  mouse, sw11 flip).

## 3d. Backlog

- Right edge clipped by at least 1 pixel column (user, 2026-11-23 and 2026-11-24, Dell
  UltraSharp 1704FPV).
  - Core-only simulation (2026-11-24, `~/tmp/cent_blank`, not tracked), 12 MHz samples
    as the shell takes them: `hblank_o` low for 512 samples (256 pixels), from
    h_counter E10 to D10. `rgbi` (registered at the rising `s_6mhz_n` edge after
    `blank_disp_n`) carries pixels from E12 to D11: 1 sample (half a pixel) later.
  - The shell blanks with the undelayed `hblank`: sample D11 (second half of the last
    pixel) is black. The scan doubler takes one sample per pixel. When that is the
    second half, the last column is lost.
  - Fix (user, 2026-11-24): `hblank` and `vblank` delayed by one `clk_sys` cycle in
    the top before the shell. Shell window E11 to D11: all 256 pixels, E11 is black
    from the core. Wrapper patch regenerated, check and elab passed. Hardware test
    (user, 2026-11-24): clipping fixed.
- Mouse speed (user, 2026-11-24): was fixed 100 % (`MOUSE_SPEED`). The core's
  `trackball.v` has 25, 50, 200 and 400 % (`mouse_speed` 3, 4, 1, 2). Now sw10 down
  400 % (default), up 200 %. README IO table, header, readme patch updated. Check and
  elab passed. Hardware test (user, 2026-11-24): still slow with sw10 down.
  - `trackball.v`: toggle period `3500 + 16 * (255 - mag)` cycles at 12 MHz, 3500 to
    7580 over all magnitudes (2.2x), at most about 3400 toggles/s. The speed setting
    has little effect.
  - `mag` is 8 bits: at 400 % (`<< 2`) a delta of 64 wraps to 0, 65-127 come out
    small. Fast moves are the slowest.
  - Each report sets a speed that decays by 1 every 2048 cycles: cursor distance does
    not follow mouse distance. Missile Command's `trackball.v` is the same design.
  - Options: rewrite to counts from distance, tune (saturate, lower `clock_base`), or
    saturate only. User chose the rewrite (2026-11-24).
  - Limit: the core counts trackball clocks in a 4-bit counter (`centipede.v`
    `tb_h_ctr`), read by the IRQ 4 times a frame (32V, about 240 Hz): at most 7 counts
    per read, about 1680 counts/s. The old module peaked at about 1700.
  - Rewrite, core patch `trackball_distance` (refactor for long-term maintainability,
    organization rule): per axis a backlog in quarter counts. Each report adds
    |delta| x speed (25 % 1, 50 % 2, 100 % 4, 200 % 8, 400 % 16 quarters per mouse
    count, same `mouse_speed` codes), capped at `MAX_BACKLOG` 24 counts. A report in
    the other direction restarts the backlog. Emitted as one clock period per count
    every `COUNT_CYCLES` 7200 clocks (1667 counts/s at 12 MHz, 6.9 per read). The
    direction is latched at the start of each period. Module interface unchanged
    (`flip` unused, as before). The `trackball.v` hunks of `vivado_verilog2001` moved
    into this patch (overlap, glob order).
  - Unit test (`~/tmp/cent_tb_trackball`, not tracked): 100 % (-7, -2) gives 7 and 2
    counts, 400 % delta 100 gives 24 (cap), 10 reports of (5, 3) at 400 % give 174
    (rate limit) and 120, reversal +20 then -1 gives +1 (period under way), -1.
  - README core-change bullet, readme patch regenerated. Check and elab passed.
    Hardware test (user, 2026-11-24): response improved.
  - Missile Command's `trackball.v` (with joystick input) has the same design. Not
    changed: Missile Command response accepted as is (user, 2026-11-24).
- bc6502 result bus `res` default `8'bz` (user, 2026-11-24: fix as Missile Command).
  The Missile Command netlist turned it into `tristate_oe` registers and computed wrong
  results (hardware flash). Centipede shows no symptom on hardware. Core patch
  `vivado_res_tristate`: default `8'h00`, same values (registers load `res` only when
  a source drives it). README core-change bullet. Check and elab passed. Hardware
  test (user, 2026-11-24): pass.
- DIP switches on sw0-sw12 (section 3).
- btnC after JTAG load in the second environment: `forks/shell/SPEC.md` section 12.
- `releases/Centipede (Rev 3).mra` restored from `f2f1991` (creation patch
  `centiped3_mra`).
- ROM script `basys3/tools/make_centipede_roms.sh` / `.py` (from Pac-Man): MRA parts by
  CRC, image cut per the core download decode (`prog` 0000-1FFF, `pf0` 2000-27FF,
  `pf1` 2800-2FFF, `vprom` 3000-30FF), package `centipede_roms_pkg.vhd` with
  `CENTIPEDE_SW1` / `CENTIPEDE_SW2` from the MRA default. `SET=centiped` checked
  (Rev 4 zip); `SET=centiped3` stops with "not found" on the Rev 4 zip (expected).
- Top `centipede_basys3.vhd` on the shell: `PS2_MOUSE => true`, `SYS_MHZ => 12`,
  `AUDIO_BITS => 8`, `SYNC_HIGH => true` (core `hsync` / `vsync` regs, active high as
  named, to check on hardware), RGB `bbb_ggg_rrr` 3 bits each through `expand6`.
  `PS2Clk` / `PS2Data` `inout`, driven low from `ps2_clk_oe` / `ps2_dat_oe`.
  `trackball.v` (speed 100 %) from the shell `mouse` packets. Inputs as the MiSTer
  top (active low): fire = mouse left or stick fire, coin btnU/btnD, start btnL/btnR,
  self test and slam off, cabinet as MiSTer status 0; player 2 = player 1. sw11 flip
  (`scrn_flip_i`). `pause`, `dn_*`, `hs_*` tied (typed constants: Vivado synthesis
  cannot resolve literal types on ports of Verilog modules without a component).
- XDC (from Naughty Boy): generated clocks for the logic-made clocks, from the
  synthesis `check_timing` (`no_clock` 1262 pins to 0, `unconstrained_internal_endpoints`
  0):

| Clock    | Pin (Q)                      | Relation                                    |
|----------|------------------------------|---------------------------------------------|
| `s_6mhz` | `centipede/h_counter_reg[0]` | 12 MHz / 2                                  |
| `s_1h`   | `h_counter_reg[1]`           | / 4                                         |
| `s_2h`   | `h_counter_reg[2]`           | / 8                                         |
| `s_4h`   | `h_counter_reg[3]`           | / 16                                        |
| `s_8h`   | `h_counter_reg[4]`           | / 32 (`hsync_reg`)                          |
| `s_32h`  | `h_counter_reg[6]`           | / 128 (`hs_reg`)                            |
| `s_256h` | `h_counter_reg[9]`           | 768-clock line, high 512: edges 1 1025 1537 |
| `s_16v`  | `v_counter_reg[4]`           | / 32 of the vertical counter clock (1)      |
| `phi0a`  | `centipede/phi0a_reg`        | / 2 of its clock (falling `s_1h`), CPU      |

(1) `irq_reg`.

- Synthesis (agent, `tools/dev/synth.tcl` on a /tmp copy): passed, 61 s, no critical
  warnings. Estimated timing on the synthesized netlist: WNS +36.8 ns, WHS -3.1 ns
  (476 endpoints): hold on the logic-made clocks, to be fixed by the router or not;
  the routed figures come from the first build.
- `.xpr`: 36 sources (shell, third party, T65, POKEY, core, ROM files), `trackball.v`
  last among the Verilog files.
- Fork files (creation patches): `Makefile` (from Pac-Man: per-set bitstream
  `basys3/centipede_basys3_<SET>.bit`), `LICENSE`, `basys3/build.tcl`, ROM scripts,
  `basys3/README.md`; `.gitignore` and root `README.md` section (patches).
- Checks: `make roms`, `make elab`, `make diffs`, `make check` passed.
- Open for the build: routed hold slack, sync polarity, mouse on the PIC24 (reset
  `FF` / `AA 00` / `F4` / `FA` sequence as documented for PS/2 mice, not yet seen on
  this board).

## 3e. Core files: upstream as the default path (user, 2026-12-09)

- Rule (forks/SPEC.md section 1, core files of MiSTer forks): change core files only
  where the Basys 3 needs it; the default path is the upstream code as written. Audit
  (2026-12-09): `trackball_distance` (user decision 2026-11-24), `vivado_derived_clocks`
  and `vivado_res_tristate` changed the MiSTer path. Rework approved by the user.
- `centipede.v`, `bc6502.v`: Verilog defines set in the Basys 3 `.xpr` only
  (sources_1 `<Config>`, as Missile Command 3g). Quartus does not set them: the
  `` `else `` branches hold the upstream text verbatim.

  | Define                     | Patch                   | Basys 3 path               |
  |----------------------------|-------------------------|----------------------------|
  | `CENTIPEDE_DERIVED_CLOCKS` | `vivado_derived_clocks` | `h_clk` copy, `xxx1` and   |
  |                            |                         | `blank_clk` registers on   |
  |                            |                         | 12 MHz with enables        |
  | `BC6502_RES_ZERO`          | `vivado_res_tristate`   | `res` default `8'h00`      |

- `trackball.v`: derived copy `sources_1/new/trackball_vivado.v` (machine.conf
  `DERIVED=trackball.v:trackball_vivado.v`, patch
  `basys3/trackball_to_trackball_vivado.patch`, as Missile Command `dpram_vivado.v`),
  module name `trackball`, in the `.xpr` in place of `rtl/trackball.v`. Content: the
  rewrite (section 3d), with a header naming the copy. `rtl/trackball.v` is upstream;
  core patch `trackball_distance` removed. The plan (a minimal Vivado syntax fix in
  `rtl/trackball.v` and a parameter to select the rewrite) is not needed: Vivado does
  not compile `rtl/trackball.v`, the wrapper instantiates `trackball` from the copy.
  Refactoring (organization rule): no core change and no second code path for the
  trackball.
- `vivado_verilog2001` header: the trackball note now names the derived copy.
- READMEs: root section (defines, trackball unchanged), `basys3/README.md` core
  changes (defines, trackball copy) and board side.
- Checks (2026-12-09): `make elab` (defines set) passed; `xpr_elab.py` on a copy of the
  `.xpr` without the defines (`ELAB_VERILOG=rtl/centipede.v`) passed; `make check`
  passed. `git diff 709666e`: `rtl/trackball.v` equal, every `` `else `` branch equals
  upstream. xvlog applies `-d` with `-prj` (test module).
- Build and hardware test passed (user, 2026-12-09). Open: `make quartus REF=709666e`
  in the Quartus batch (forks/SPEC.md section 7).

## 3f. Mouse speed fixed, outline on sw10 (user, 2026-12-09)

- Outline on sw10 as Missile Command (user, "why not same switch as missile
  command?"): sw10 was the mouse speed (down 400 %, up 200 %). Speed fixed at 400 %
  (user): top generic `MOUSE_SPEED : std_logic_vector(2 downto 0) := "010"`
  (`trackball_vivado.v` codes: 0 100 %, 1 200 %, 2 400 %, 3 25 %, 4 50 %, the MiSTer
  OSD order). The signal `mouse_speed` removed (VHDL names are case-insensitive: it
  clashed with the generic); the trackball takes the generic.
- sw10 up = outline: shell input `frame_sw` (shell SPEC section 19.5).
  Superseded by 3i (shell SPEC 19.6): sw10 selects keyboard/mouse, outline on F5.
- Refactoring (org rule): `FRAME=1` build path removed (top generic, Makefile
  `FRAME`, `GENERICS`, `_frame`, help lines); `build.tcl` unchanged. README:
  `FRAME=1` bullet removed, IO table sw10, mouse speed text. Patches:
  `fork_makefile` and `centipede_build_tcl` (headers), `centipede_basys3_readme`,
  `basys3/centipede_basys3_new.patch`.
- Checks (2026-12-09): `make elab`, `make check` passed. Open: build and hardware
  test (user): sw10 outline, mouse speed as sw10 down before.

## 3g. Outline gaps: vblank inside the displayed line (2026-12-09)

- Hardware (user, 3f build): left and right outline edges complete. Top edge: a short
  piece at the left, a piece near the right, gaps between and at the right end.
  Bottom edge: complete except the right end.
- Cause (static analysis, sources): the core's `vblank_o` is `vprom_reg[3]`, loaded
  at the falling `s_256h` (wrap of `h_counter`). The core's display blank uses
  `s_256hd` and `vblankd`, loaded 16 counts (8 pixels) later, and `hblank_o` follows
  `s_256hd`. So `vblank_o` changes about 8 pixels before the end of the displayed
  line. Bottom: the last 8 pixels of the last line blanked. Top: an 8-pixel piece of
  the line above counted as outline line 0 (right end), the first full line counted
  as line 1 (only pixel 0 and the piece's last pixel marked). Not verified in xsim
  (user: apply).
- Fix (wrapper only, no core change): `video_vblank_d` loads `video_vblank` only
  while `video_hblank` is '1', so the shell's vblank changes between lines, at the
  same clock as `video_hblank_d` rises.
- Checks (2026-12-09): `make elab`, `make check` passed. Build and hardware test
  passed (user, 2026-12-09): outline complete.

## 3i. Keyboard on the mouse port, sw10 selects (user, 2026-12-10)

- Shell SPEC 19.6: `PS2_MOUSE` builds both keyboard and mouse host; input `mouse_sw`
  selects, '1' mouse, '0' keyboard. `frame_sw` removed; F5 outline in keyboard mode.
- Top: `mouse_sw => sw(10)`, `kbd_btn` added. sw10 up = mouse, down = keyboard.
  Keyboard: arrows move, Left Ctrl fire (same as the stick fire), 1/2 start, 5 coin.
- README: keyboard controls, sw10 function; "no keyboard" removed.
- Status: shell copy and top changed. `make check` / `make elab` passed. Build and
  hardware test passed (user, 2026-12-10).

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-11-20 | survey, spec, plan           | awaiting approval            |
| 2026-11-20 | machine.conf                 | written                      |
| 2026-11-20 | open questions answered      | Rev 4, shell mouse, DIPs off |
| 2026-11-20 | base port (3a)               | elab, check, synthesis pass  |
| 2026-11-23 | hardware test (3b)           | runs, sound, mouse; sprite   |
|            |                              | artifacts                    |
| 2026-11-23 | gated clocks, sw11 flip (3b) | bitstream, timing met        |
| 2026-11-23 | sprites still glitch (3b)    | hardware (user)              |
| 2026-11-23 | derived clock phase (3c)     | pass (user), after btnC      |
| 2026-11-23 | merge to master, `make port` | elab, check passed; build,   |
|            | on a fresh clone, Rev 4 zip  | hardware pass (user). WNS    |
|            |                              | 25.427, WHS 0.075            |
| 2026-11-24 | self test on sw12 (shell     | elab, check passed, hardware |
|            | SPEC 13)                     | pass (user)                  |
| 2026-11-24 | bc6502 `res` default 0       | elab, check passed, hardware |
|            | (`vivado_res_tristate`)      | pass (user)                  |
| 2026-12-09 | core files behind defines,   | elab (both), check passed,   |
|            | derived `trackball_vivado.v` | build by user                |
|            | (3e)                         |                              |
| 2026-12-09 | 3e build, hardware test      | pass                         |
|            | (user)                       |                              |
| 2026-12-09 | mouse speed fixed, outline   | elab, check passed, build by |
|            | on sw10 (3f)                 | user                         |
| 2026-12-09 | 3f build, hardware (user)     | sw10 outline: gaps in top    |
|            |                              | and bottom edges             |
| 2026-12-09 | vblank latched in hblank     | elab, check passed, build by |
|            | (3g)                         | user                         |
| 2026-12-09 | 3g build, hardware (user)    | pass, outline complete       |
| 2026-12-10 | keyboard/mouse switch (3i)   | elab, check passed; build,   |
|            |                              | hardware pass (user)         |
