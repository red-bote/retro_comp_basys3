# Crystal Castles Basys 3 port: porting specification

Status: port passes on hardware (user, 2026-12-01); keyboard/mouse switch passes
too (user, 2026-12-10). NVRAM not kept across reset: backlog (section 3c). Selected
from `forks/MiSTer-devel/SURVEY.md` section 7.3, rank 1 (user, 2026-11-30).

## 1. Upstream

| Item       | Value                                                                    |
|------------|--------------------------------------------------------------------------|
| Repository | <https://github.com/MiSTer-devel/Arcade-CrystalCastles_MiSTer>           |
| Commit     | `41ee3f56cd28a4d9428da0e55091b7384fd1556c` (2024-05-27)                  |
| ZIP_SHA256 | from `make fetch`                                                        |
| SRC_DIR    | `rtl`                                                                    |
| Board      | MiSTer (DE10-Nano, Cyclone V), Quartus project                           |
| Board top  | none for the Basys 3: `Arcade-CrystalCastles.sv` is the MiSTer `emu` top |
| Romsets    | `ccastles.zip` (MRA `Crystal Castles.mra`, MAME 0.245)                   |

## 2. Survey (2026-11-30, agent, survey clone in `~/tmp/mister_survey/`)

- Core by Enceladus (0xECEAD), Verilog from the schematics, 2022. CPU `cpu_65c02.v`
  (Arlet Ottens 6502, 65C02 extensions by David Banks and Ed Spittles). Sound: POKEY
  (`rtl/Pokey/`, Verilog, Mark Watson's design, clock enable added), `SOUT` 8 bits
  unsigned. Upstream README: "SDRAM: no".
- Clocking: one game clock, 10 MHz (`clk_game`, PLL output 1), all dividers as clock
  enables (upstream README: logic signals do not drive clock inputs). `clk_sys` 20 MHz
  for the ROM download, `ce_pix` and the MiSTer video. Pixel 5 MHz. Exceptions to
  check: `nvram` has an asynchronous reset, `#1` delays (ignored by synthesis).
- Video: `RGBout` 9 bits (3/3/3), `HSYNC`, `VSYNC`, `HBLANK`, `VBLANK`. 320 x 256
  counter, 252 x 232 visible, 15.625 kHz, 61.03 Hz. Horizontal game (MRA
  `<rotation>horizontal</rotation>`). Sync polarity to check (`SyncChain.v`).
- ROMs: 7 x 8 KB EPROMs loaded through `dn_clk`, `dn_wr`, `dn_addr[15:0]`, `dn_data`
  (`ioctl` index 0), `dn_addr[15:13]` selects the chip:

| Offset | File            | Chip | Instance                                  |
|--------|-----------------|------|-------------------------------------------|
| 0000   | `136022-101.1f` | 1F   | `ProgramMemory.v` `dprom2764 ic1F`        |
| 2000   | `136022-102.1h` | 1H   | `ic1H`                                    |
| 4000   | `136022-106.8d` | 8D   | `MotionObjectPictureRom.v` `ic8D`         |
| 6000   | `136022-107.8b` | 8B   | `ic8B`                                    |
| 8000   | `136022-403.1k` | 1K   | `ProgramMemory.v` `ic1K`                  |
| A000   | `136022-404.1l` | 1L   | `ic1L`                                    |
| C000   | `136022-405.1n` | 1N   | `ic1N`                                    |

- Both ROM files have a `` `ifdef RUNSIMULATION `` branch: `rom2764` with
  `INIT_FILE` and `$readmemh` (`SupportChips.v`). Its file names are for the Rev 3
  program ROMs (`136022-303..305`), not the MRA set (`-403..405`).
- The four 82S129 PROMs of the romset are replaced by logic in the core: not loaded.
  `cram82S09` (color RAM) loads `cram.rom` (32 x 9 bits, initial colors) with
  `$readmemh` from the working directory.
- RAM (`SupportChips.v`, inferred): `dram` 32 KB (bitmap, TMS4416 x 4), `sram` 2 KB
  (work RAM), `nvram` 2 x 256 x 8 (X2212 with shadow copy, store/recall), `moram`
  256 x 4 (motion objects), `cram82S09` 32 x 9.
- Block RAM estimate (RAMB36): ROMs 14, `dram` 8, `sram` 1, others in LUT RAM or 1-2
  tiles, shell 1-2: about 25 of 50.
- Inputs (`CCastles.v` `playerSwitches`, active high at the ports): `STARTJMP1`,
  `STARTJMP2` (start and jump), `COINL`, `COINR`, `COINA`, `SLAM`, `SELFTEST`,
  `COCKTAIL`. No DIP switches (settings in the self test, stored in the NVRAM).
- Trackball: `TrackballEmu.v` (after Jim Gregory) makes the 4x quadrature signals
  `tb1VD/VC/HD/HC` from a digital joystick, an analog joystick, the MiSTer
  `ps2_mouse[24:0]` packets or a real trackball on the SNAC port (`mode`), with
  `sensitivity` 25/50/100/200 %. Same decaying-rate design as the Centipede
  `trackball.v` before its rewrite (Centipede `PORTING_SPEC.md` section 3d).
- Outputs: `STARTLED1`, `STARTLED2`, `LIGHTBULB`.
- NVRAM: no initial content (the `$readmemh` in `nvram` is commented out). The MiSTer
  port does not save it. The game recalls the NVRAM at boot.
- Local romset `~/roms/ccastles.zip`: all 7 CRCs of the MRA match, plus the four
  82S129 PROMs (not used).
- `make audit` on the survey clone: to run after `make project`.
- Upstream has a `LICENSE` file at the root.

## 3. Plan (proposal, for user decision)

1. Tooling: `machine.conf` as Centipede: `BOARD_TOP` empty, `B3_DIR=basys3`,
   `B3_SHELL=1`. MMCM VCO 600 MHz: `CLK_MHZ=10` (`MMCM_O0=60`, game clock) and
   `CLK2_MHZ=20` (`MMCM_O1=30`, scan doubler at 4 x the 5 MHz pixel rate, as
   Centipede 24 MHz for 6 MHz).
2. ROMs at build time: core patch, module parameter `ROM_INIT` (default 0) on
   `ProgramMemory` and `MotionObjectPictureRom`. 1 selects `rom2764` instances with
   the init files of `make roms` (`basys3/roms/`), named per chip. `cram.rom` path
   for Vivado (copy to `basys3/` or a parameter). `make roms` from the MRA CRC list
   (from the Centipede ROM script).
3. Wrapper `ccastles_basys3.vhd` on the shell: `PS2_MOUSE => true`, `SYS_MHZ => 10`
   (or 20, per the shell timer needs), `AUDIO_BITS => 8`, RGB 3 bits to 6
   (`expand6`), `LED_EXT` with the start LEDs and the light bulb.
4. Inputs (shell SPEC section 13):
   - Jump: mouse buttons and joystick fire, as `STARTJMP1`. btnL start 1, btnR
     start 2 (`STARTJMP2`).
   - Coin: btnU, key 5 (`COINL`).
   - Self test: sw12 (latched), as Centipede.
   - Cocktail and slam: fixed off.
5. Trackball: `TrackballEmu.v` as is, mode mouse. Proposal: sw10 selects the digital
   joystick (JXADC and arrow keys) instead of the mouse, sw9-sw8 the sensitivity
   (default 100 %). Hardware test first. The Centipede distance-based rewrite only if
   the mouse response is poor (refactor decision then).
6. NVRAM: zero at power-up, not saved. High scores in the QSPI flash: backlog (as
   `docs/hiscore-flash.md`, on hold).
7. Checks: `make elab`, `make audit`, `make diffs`, `make check`. Bitstream by the
   user.

Answered (user, 2026-11-30): mouse, sw10 up selects the digital joystick. Sensitivity
on sw9-sw8 (both down 100 %). Clone to `MiSTer-devel/Arcade-CrystalCastles_MiSTer`,
branch `Port-to-Basys-3` at `41ee3f5`, base port go ahead (no bitstream).

## 3a. Base port (user, 2026-11-30: go ahead)

- Fork tree: `MiSTer-devel/Arcade-CrystalCastles_MiSTer`, branch `Port-to-Basys-3` at
  `41ee3f5`. `machine.conf`, `make fetch` (SHA-256 `af819fca...`), first `make
  project`.
- Core patch `ccastles_rom_init`: parameter `ROM_INIT` (default 0) on `CCastles`,
  passed to `ProgramMemory`, `MotionObjectPictureRom` and `ColorMemory`.
  `dprom2764` gets `INIT_FILE` (`$readmemh` when not empty), the seven instances
  `ccastles_<chip>.mem` with `ROM_INIT` 1. `cram82S09` gets `INIT_FILE` (default
  `cram.rom`, as upstream), `ccastles_cram.mem` with `ROM_INIT` 1: Vivado gives
  `.rom` the file type Unknown (checked with `file_types.tcl`) and does not offer it
  to `$readmemh`. The upstream `RUNSIMULATION` branches stay as they are.
- ROM script `basys3/tools/make_ccastles_roms.sh` / `.py` (from Centipede): MRA parts
  by CRC, image cut by `dn_addr[15:13]` into seven 8 KB files, `rtl/cram.rom` copied
  to `ccastles_cram.mem`. Checked with the local `ccastles.zip`.
- Wrapper `ccastles_basys3.vhd` on the shell: component declarations for `CCastles`
  and `TrackballEmu` (mixed-case Verilog names, as Time Pilot), instance label
  `core` (VHDL names are case-insensitive: `ccastles` clashed with the component).
  `PS2_MOUSE`, `SYS_MHZ` 10, `AUDIO_BITS` 8, `SYNC_HIGH` (`SyncChain.v`: `HSYNC`
  high for counts 272-319, `VSYNC` high for lines 4-6), `LED_EXT` (led15 light bulb,
  led1-0 start lamps). Trackball mode on sw10, speed on sw9-8 (section 3 answers).
  Superseded by 3d (shell SPEC 19.6): sw10 selects keyboard/mouse; the trackball uses
  the keyboard arrows in keyboard mode.
  Jump/start 1: mouse left, stick fire, btnL. Start 2: btnR. Coin: btnU, btnD, key 5.
  Self test: sw12. Cocktail, slam, coin R and aux: off. Blanking undelayed (to check
  on hardware: Centipede needed one clock of delay).
- XDC: copy of the Missile Command XDC (same top ports, no generated clocks: the
  core uses clock enables only).
- `.xpr`: 53 sources (imports, eight `.mem` files, `rtl/Pokey/*.v`, `rtl/*.v`
  except `pll.v`, the wrapper), top `ccastles_basys3`. The 36 `rtl/` files are
  SystemVerilog (`SFType="SVerilog"`), as Missile Command: `TrackballEmu.v` declares
  variables in unnamed blocks (Synth 8-1873, first build 2026-11-30). `make elab` did
  not report it. No SystemVerilog keywords in the core outside comments.
- Fork files: `Makefile` (from Missile Command, one set), `basys3/build.tcl`,
  `basys3/LICENSE` (MIT for the port, upstream `LICENSE` GPL-2.0), `basys3/README.md`,
  `.gitignore` entries, root `README.md` section. Creation and core patches in
  `patches/`.
- Checks: `make roms`, `make elab` (passed, POKEY `keyboard_scan_enable` output
  unconnected), `make audit` (no findings: no VHDL entity instantiated from Verilog),
  `make diffs`, `make check` passed. Synthesis not run (user build).
- Open for the hardware test: picture (colors, right edge), trackball response with
  the mouse (`TrackballEmu.v`: decaying rate, 8-bit magnitude, 200 % may wrap as the
  Centipede module did), NVRAM behavior at power-up.

## 3b. Lamp outputs, logic analyzer port (user, 2026-12-01)

- Hardware observation (user, first bitstream): led15 (`LIGHTBULB`, latch 8N q0) on
  after the power-up test, then blinking for about 10 s, then on with a short flash
  about every 6 s. Blinking stopped when a game started (first report). led0 and led1
  (`STARTLED1`, latch q6 in `AutoIncOutput.v`, and `STARTLED2`, 8N q1) dark
  throughout. Meaning and polarity of the lamp outputs not confirmed.
- User decision: core patch `ccastles_scope_8n`, output port `DBG_8N` on `CCastles`
  (8N latch `q`, from `CoinCountOutput.v`), on Pmod JB (JB1-4 = q0-q3, JB7-10 =
  q4-q7), in every build. The upstream MiSTer top leaves the port unconnected. Topic
  name sorts after `ccastles_rom_init` (patches apply in glob order).
- Checks: `make diffs`, `make elab`, `make audit`, `make check` passed.
- Saleae capture (user, 2026-12-01, `~/tmp/ccastles_jb.csv`, 120 transitions; user
  times coins ~40 s, start ~50 s, trace events about 8 s earlier):
  - q4 (`RECALLn`) 0 to 1 at -8.7 s (power-up recall), then constant.
  - q7 (bank) bursts at -3.3 s, -1.9 s and 33.5 s.
  - q2, q3 constant 0: no NVRAM store in the capture.
  - q5 (`COINCNTL_R`): 10 pulses of about 65 ms, 32.5 s to 34.2 s. q6 constant 0.
  - q1 (`STARTLED2`) constant 0.
  - q0 (`LIGHTBULB`): toggles every 0.525 s (0 to 7.9 s, 34.8 s to 42.3 s), every
    0.262 s (23.7 s to 32.3 s), high with 16 ms low pulses every 4.2 s (7.9 s to
    23.7 s, 42.3 s to end), high during the coin pulses.
- MAME `ccastles.cpp` (master, 2026-12-01, source comments "derived from schematics"):
  8N is an LS259 at 0x9E80-0x9E87. Q0 "Trak Ball Light P1", Q1 "Trak Ball Light P2"
  (outputs `led0`, `led1`, both inverted: active low), Q2/Q3 store, Q4 spare, Q5
  "Coin Counter R" (counter 0), Q6 "Coin Counter L", Q7 ROM bank. 6P (0x9F00-0x9F07,
  D3) Q6 is "BOTHRAM": the core's `STARTLED1` (`AutoIncOutput.v` q6) is not a lamp.
- Second capture (user, 2026-12-01, `~/tmp/ccastles_jb_2.csv`: btnC released, stopwatch
  and capture started, 10 coins at ~40 s, start at ~50 s). Trace time 0 is the first
  q0 rising edge (Saleae trigger), not the stopwatch. The power-up sequence repeats
  to the millisecond (bank bursts -3.3 s, -1.9 s, q0 timing). Recall edge -8.7 s in
  the first capture (before the buffer of the second). Stopwatch 0 is about trace
  -8.7 s: 10 q5 pulses at 33.4-36.4 s (stopwatch ~42-45 s), one per coin, q0 blinking
  stops at 42.5 s (stopwatch ~51 s). The 0.262 s blinking from 23.7 s is in both
  captures before any coin: attract sequence.
- Conclusion (confirmed by the user, 2026-12-01): `LIGHTBULB` is the P1 trackball
  light and `STARTLED2` the P2 trackball light, both active low. q5 pulses once per
  coin. Core names not changed (wrapper comment and README give the MAME names).
- Change (user, 2026-12-01): led0 = not q0 (P1 light), led1 = not q1 (P2 light),
  led2 = q5 (coin counter), led15 unused, `STARTLED1` (6P q6) not shown. Core
  outputs `STARTLED1`, `STARTLED2`, `LIGHTBULB` left open, the LEDs and JB taken from
  `DBG_8N`. Core patch `ccastles_scope_8n` and JB kept (user). `make diffs`, `make
  elab`, `make audit`, `make check` passed. Build by the user.

## 3c. NVRAM across reset (user, 2026-12-01)

- Hardware observation (user): high score and lives setting lost after a btnC reset.
- Core model (`SupportChips.v` `nvram`): working RAM and shadow, store copies
  working to shadow (512 clocks), recall on a rising edge of `~RECALLn & ~SIREn`
  swaps the two (`bank` toggle). The X2212 recall copies the EEPROM over the working
  RAM. A reset clears 8N and 6P, so recall is active after every reset. `bank` resets
  to 0. `DCOKn` (power fail) not used (`CCastles.v`).
- Capture `~/tmp/ccastles_jb_3.csv` (user, 178 s: self test lives change, game with
  high score, btnC at 153.4 s, q4 and all 8N bits cleared, boot bursts after it):
  q2 and q3 constant 0. The game issued no store.
- MAME `ccastles.cpp`: both X2212 with `set_auto_save(true)`. `x2212.cpp`: auto-save
  does an implicit store when MAME writes the NVRAM file at exit. Power-fail store
  not modeled. The persistence in MAME comes from this exit store, not from the game.
- Conclusion (to confirm with the user): the game does not store during play or after
  the self test. The original board presumably stores at power down (not verified).
  On a reset the recall brings back the stale or empty copy.
- Options: A store before the btnC reset (core input on `nvram`), B A plus recall as
  a copy of the shadow (`nvram` rewrite, recommended, refactor), C B plus the shadow
  in the QSPI flash (`docs/hiscore-flash.md`). User, 2026-12-01: backlog
  (`forks/SPEC.md` section 7).

## 3d. Keyboard on the mouse port, sw10 selects (user, 2026-12-10)

- Shell SPEC 19.6: `PS2_MOUSE` builds both the keyboard decoder and the mouse host;
  input `mouse_sw` selects, '1' mouse, '0' keyboard. `frame_sw` removed; F5 outline in
  keyboard mode.
- Top: `mouse_sw => sw(10)`; `tb_mode` follows the switch, "10" mouse (up), "00"
  digital joystick (down). The keyboard arrows reach `TrackballEmu` through the shell
  `joy` bus; the JXADC stick works in keyboard mode. `kbd_btn` left unconnected (the
  jump/start 1 path already takes Left Ctrl through `joy(4)`).
- sw10 up mouse, down keyboard. Keyboard: arrows move, Left Ctrl jump/start 1, 2
  start 2, 5 coin.
- Makefile: `FRAME`/`GENERICS`/`_frame` removed; `build.tcl` unchanged. README:
  keyboard controls, sw10 function, F5 outline, `FRAME=1` bullet removed.
- Patches: `fork_makefile`, `ccastles_basys3_readme`, `basys3/ccastles_basys3_new.patch`.
- Checks (2026-12-10): `make roms`, `make elab`, `make audit`, `make check` passed.
  Build and hardware test passed (user, 2026-12-10).

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-11-30 | survey, spec, plan           | approved (user)              |
| 2026-11-30 | base port (3a)               | elab, audit, check passed,   |
|            |                              | build by user                |
| 2026-11-30 | first build                  | synthesis failed: Synth      |
|            |                              | 8-1873, `rtl/` set to        |
|            |                              | SystemVerilog, rebuild       |
| 2026-12-01 | rebuild, load                | pass (user), lamp naming     |
|            |                              | open (3b)                    |
| 2026-12-01 | JB logic analyzer port (3b)  | elab, audit, check passed    |
| 2026-12-01 | JB captures, LED remap (3b)  | elab, audit, check passed,   |
|            |                              | hardware pass (user)         |
| 2026-12-01 | picture, mouse               | pass (user)                  |
| 2026-12-01 | NVRAM across reset (3c)      | lost, no store by the game,  |
|            |                              | backlog (user)               |
| 2026-12-10 | keyboard/mouse switch (3d)   | elab, audit, check passed,   |
|            |                              | build, hardware pass (user)  |
