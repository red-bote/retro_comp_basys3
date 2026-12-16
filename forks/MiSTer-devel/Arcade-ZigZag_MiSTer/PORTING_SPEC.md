# ZigZag Basys 3 port: porting specification

Status: ported, hardware pass (user, 2026-12-16). Selected outside the shortlist of
`forks/MiSTer-devel/SURVEY.md` 7.3 (user, 2026-12-16): Galaxian hardware model of the
Galaxian port.

## 1. Upstream

| Item       | Value                                                                    |
|------------|--------------------------------------------------------------------------|
| Repository | <https://github.com/MiSTer-devel/Arcade-ZigZag_MiSTer>                   |
| Commit     | `5753cfd4c6b6b2767fd6af872b4f86f42bb3d1d1` (2026-07-13)                  |
| ZIP_SHA256 | from `make fetch`                                                        |
| SRC_DIR    | `rtl`; root files `Arcade-ZigZag.sv`, `files.qip`                        |
| Board      | MiSTer (DE10-Nano, Cyclone V), Quartus project                           |
| Board top  | none for the Basys 3: `Arcade-ZigZag.sv` is the MiSTer `emu`; core       |
|            | entity `galaxian` (`rtl/galaxian.vhd`)                                   |
| Romsets    | `zigzagb.zip` (MRA `Zig Zag (Dig Dug Conversion) [bl].mra`, MAME 0.220,  |
|            | parent `digdug`), one MRA                                                |
| License    | no `LICENSE` file. Core VHDL (c) 2004 Katsumi Degawa, "freeware for      |
|            | non-commercial use"; T80 BSD-style                                       |

## 2. Survey (2026-12-16, agent, clone `~/tmp/zigzag_survey`, master at `5753cfd`)

- Core: Katsumi Degawa's Galaxian model (`mc_*.vhd`), MiSTer port by Sorgelig (2018),
  ZigZag hardware added: program ROM bank swap (`W_ROM_SWP`), AY-3-8910 as
  `ym2149.sv` at 0x4800 (data latch from the address bus). VHDL plus one
  SystemVerilog file. Older than the Galaxian upstream of the Galaxian port: of the
  `mc_*.vhd` files, `mc_logic`, `mc_clocks`, `mc_ld_pls` are identical to it,
  `mc_video`, `mc_adec`, `mc_col_pal`, `mc_inport`, `mc_hv_count` differ.
- Files (`files.qip`): `CLUT.vhd` (palette PROM as VHDL constants, 32 bytes),
  `cpu/` (`T80as`, `T80sed`, `T80`, `T80_*`), `spram`, `dpram` (Quartus
  `altsyncram`), `mc_*.vhd` (no `mc_clocks.vhd`), `ym2149.sv`, `galaxian.vhd`. No
  `hiscore.v`, `pause.v`. Line endings: CRLF except `ym2149.sv`, `README.txt`.
- Clocks: PLL 24 MHz (`arcade_video`), 12 MHz (`clk_sys`, `W_CLK_12M`), 6 MHz
  (`W_CLK_6M`, pixel). PCB 18.432 MHz XTAL: 12.288 / 6.144 MHz (MiSTer 2.3 % slow).
  Logic-made and gated clocks in `galaxian.vhd`:
  - `W_CPU_CLK = W_H_CNT(0)` (3 MHz): CPU `T80as` `CLK_n`, PSG `ym2149` `CLK`, the
    PSG data latch.
  - `W_CPU_RAM_CLK = W_CLK_12M and W_CPU_RAM_CS`: CPU RAM (`MC_CPU_RAM`) clock gated
    by the chip select.
  - The Galaxian upstream (ported, hardware pass) replaced both: `T80se` on
    `W_CLK_6M` with `CLKEN = not W_H_CNT(0)`, CPU RAM on `W_CLK_12M` with the chip
    select in the write enable.
  - Further logic-made clocks inside `mc_*` (as in the Galaxian port: none declared,
    timing met).
- Video: 3/3/3 RGB (`W_R`, `_G`, `_B`), `W_H_SYNC`, `W_V_SYNC` (inverted inside
  `galaxian.vhd`: active low out, to confirm), `HBLANK`, `VBLANK` (active high).
  Vertical (MRA `vertical (cw)`), `I_FLIP` (OSD "Flip Video").
- Sound: `O_AUDIO` 10 bits unsigned, sum of the three PSG channels.
- ROMs: index 0 download `dn_addr[15:0]`:

  | Offset    | MRA parts                         | Size  | Instance                   |
  |-----------|-----------------------------------|-------|----------------------------|
  | 0000-3FFF | `zz_d1`, `zz_d2`, `zz_d4`,        | 16 KB | `mc_roms` (`galaxian.vhd`) |
  |           | `zz_d3`                           |       |                            |
  | 4000-4FFF | `zz_6`                            | 4 KB  | `h_rom` (`mc_video.vhd`)   |
  | 5000-5FFF | `zz_5`                            | 4 KB  | `k_rom` (`mc_video.vhd`)   |

  Palette PROM `zzbpr_e9.bin` not loaded: `CLUT.vhd` constants. Total 24 KB.
- RAM: `spram`/`dpram` in `mc_bram.vhd` (CPU RAM 1 KB, object RAM 256 B, video RAM
  1 KB, line RAM 256 x 5). Instances `work.dpram` / `work.spram` without the
  `entity` keyword (`galaxian.vhd`, `mc_video.vhd`, `mc_bram.vhd`): Vivado VRFC
  10-2945 in the Galaxian, Pac-Man, Moon Patrol ports. `clock_b => not I_RCLK` in
  `mc_bram.vhd` (expression as port actual, as Galaxian). Block RAM estimate
  (RAMB36): ROMs 6, RAMs 2, shell 1-2: about 10 of 50.
- Inputs (MiSTer top, active high): coin, start 1/2, up, down, left, right, fire;
  player 2 = player 1 (`joy = joystick_0 | joystick_1`). 4-way, 1 button.
- DIP: no MRA switches; OSD `m_dip = {4'b0000, status[9:8], ~status[12],
  status[10]}`: bit 0 lives (3, 4), bit 1 cabinet (inverted: upright = 1), bits 2-3
  bonus (1k/6k ... 4k/6k).
- No high scores, no pause in this core.
- Local romset: `~/roms/zigzagb.zip` holds the six MRA parts (and `zzbpr_e9.bin`).
  CRC check in the ROM script.

## 3. Plan

1. Tooling: `machine.conf` as Galaxian (`DERIVED="dpram.vhd:dpram_vivado.vhd
   spram.vhd:spram_vivado.vhd"`, `B3_COMMON="rom_mem.v"`, `B3_SHELL=1`), Galaxian
   MMCM (VCO 614.29 MHz, 100 / 7 x 43): O0 25 = 24.571 MHz (`clk_vid`), O1 50 =
   12.286 MHz (`W_CLK_12M`), O2 100 = 6.143 MHz (`W_CLK_6M`), 0.019 % from the PCB
   rates. XDC: the upstream SDC multicycle 12 to 6 MHz, as Galaxian.
2. ROMs at build time: `dpram` generic `init_file` (default "", MiSTer unchanged),
   names on `mc_roms`, `h_rom`, `k_rom`, entity keyword on the `work.dpram` /
   `work.spram` instances; `dpram_vivado.vhd`, `spram_vivado.vhd` from the Galaxian
   port. `make roms` from the MRA (CRC search), three `.mem` files.
3. CPU clocking (decision G): core patch as the Galaxian upstream: CPU on `W_CLK_6M`
   with `CLKEN = not W_H_CNT(0)`; PSG and its data latch on `W_CLK_6M` with the same
   enable; CPU RAM on `W_CLK_12M`, chip select in the write enable. This tree has no
   `T80se`: `T80sed.vhd` (T80 0238, entity `T80sed`, `CLKEN`, MikeJ's two-clock
   memory access variant) is in `files.qip` but unused. Options: `T80sed` from this
   tree, or the `T80se` of the Galaxian upstream (new files). Chosen at port time by
   `make elab` and the first build; to confirm with the user.
4. Wrapper `zigzag_basys3.vhd` on the shell: `galaxian` entity, `SYS_MHZ` 24,
   `AUDIO_BITS` 10 unsigned, RGB 3/3/3 to 6 bits, syncs and blanks per elaboration
   check.
5. Inputs: JXADC CX40 joystick and keyboard arrows (4-way as MiSTer, no filter),
   fire on stick fire and Left Ctrl. btnL start 1, btnR start 2, btnU coin. Both
   players on the same controls.
6. DIP (decision B): sw0 lives 4, sw1 cocktail, sw2-sw3 bonus, MiSTer OSD defaults
   (all 0: 3 lives, upright, 1k/6k). sw11 flip (`I_FLIP`).
7. Checks: `make elab`, `make audit`, `make diffs`, `make check`. Bitstream by the
   user.

Decisions (user, 2026-12-16: "go ahead with clock enables as proposed": A-F as
proposed, G1):

- A. Clocks: Galaxian MMCM settings (proposal).
- B. DIP mapping as item 6.
- C. Fork tree: user clones `MiSTer-devel/Arcade-ZigZag_MiSTer` to `MiSTer-devel/`,
  branch `Port-to-Basys-3` at `5753cfd`.
- D. Picture sideways (not rotated), as the Galaxian port; monitor portrait.
- E. Controls as pressed (Galaxian port decision M superseded: no rotation).
- F. License: port MIT (`basys3/LICENSE`); core non-commercial term applies to the
   bitstream.
- G. CPU clocking:
  - G1 (proposal): core patch to clock enables, as the Galaxian upstream (item 3).
    One clock domain pair (12/6 MHz) as the ported Galaxian; no logic-made CPU
    clock, no gated RAM clock in the timing analysis. Changes the core behind no
    parameter (same cycle timing intended, MiSTer build unchanged in function, not
    checked with `make quartus` unless requested). Refactoring for maintainability:
    aligns the ZigZag CPU interface with the Galaxian port.
  - G2: core as is; `create_generated_clock` for `W_CPU_CLK` (/2 of 6 MHz) and the
    gated RAM clock in the XDC. Risk: glitches on the AND-gated clock, hold timing
    across the logic clock (RallyX, ATetris precedent for counter clocks; no
    precedent for a gated clock).

## 3a. Base port (2026-12-16, agent)

Fork tree `MiSTer-devel/Arcade-ZigZag_MiSTer` (user clone, master at `5753cfd`; branch
`Port-to-Basys-3` to be created by the user). Deviations from section 3:

- Item 2: five ROM instances, not three. `mc_video.vhd` holds a second sprite unit
  `SPRITE2` with its own `h_rom`/`k_rom` (2 KB each, the upper halves of the gfx ROMs,
  download 4800/5800): names `zigzag_gfx_h2`, `zigzag_gfx_k2`. Five `.mem` files.
- Item 3 (G1): CPU `T80sed` (agent choice, this tree; to confirm with the user), bus
  timing as T80se with T2Write=1 (Galaga, Bosconian). CPU RAM: new `MC_CPU_RAM` port
  `I_CS` on the `spram` clock enable, clock `W_CLK_12M`: the gated clock
  `W_CLK_12M and W_CPU_RAM_CS` with the same edges, in place of the write-enable
  gating of the Galaxian upstream. `W_CPU_CLK` kept (unused input `I_CPU_CLK` of
  `mc_adec`).
- Decision F: `LICENSE` at the repository root, as the Galaxian port (upstream has no
  `LICENSE` file), not `basys3/LICENSE`.
- `make elab` findings, fixed by patches:
  - `SPRITE2` instanced in `MC_VIDEO` before its entity in the same file (VRFC
    10-2987 in analysis order): component instance, label `u_sprite2`.
  - `ym2149` inputs `SEL`, `MODE`, `IOA_in`, `IOB_in` absent from the VHDL component
    (VRFC 10-3353): declared and tied to 0, as Quartus ties them.
- No T80 vector-width patch: this T80 has no `ioq` (Galaxian `t80_vector_widths`).

Core patches: `zigzag_clock_enables`, `zigzag_entity_keyword`, `zigzag_psg_inputs`,
`zigzag_rom_init`. Fork files: `fork_makefile`, `fork_license`, `fork_gitignore`
(CRLF to LF, whole file), `readme_basys3_section`, `zigzag_build_tcl`,
`zigzag_basys3_readme`, `zigzag_roms_sh`, `zigzag_roms_py`. `basys3/`: wrapper, XDC
(Galaxian, multicycle 12 to 6 MHz), `.xpr` (files.qip list, `T80sed` in place of
`T80as`, without `T80as.vhd`), `dpram_vivado.vhd` (Galaxian copy without
`galaxian_roms_pkg`), `spram_vivado.vhd` (Galaxian copy).

Checks: `make roms` (5 `.mem`), `make elab` passed (dup-assoc clean), `make audit` no
finding, `make diffs`, `make check` passed. `make quartus` not run.

## 3b. First build (2026-12-16, user)

- Synth 8-509 at `mc_video.vhd:448`: `I_A xor x"20"`, 10 bits against 8 (Quartus
  accepts, xsim reports it only at run time). Patch `zigzag_vector_widths`: mask
  `"00" & x"20"`, the same bit 5. `make elab`, `make check` passed. Galaxian precedent:
  `t80_vector_widths` (same error class).
- Build 2 (user, 08:58): timing met, WNS 29.232 ns, WHS 0.034 ns; 2053 LUT, 1038 FF,
  11 BRAM, 1 DSP (`metrics.csv`). Hardware pass (user): "works as advertised".

## 4. Status

| Date       | Step                         | Result                       |
|------------|------------------------------|------------------------------|
| 2026-12-16 | survey, spec, plan           | decisions open               |
| 2026-12-16 | decisions A-G (user)         | A-F as proposed, G1          |
| 2026-12-16 | base port (3a)               | elab, audit, check passed;   |
|            |                              | not built                    |
| 2026-12-16 | build 1 (user)               | Synth 8-509; fixed (3b)      |
| 2026-12-16 | build 2, hardware (user)     | timing met; hardware pass    |
