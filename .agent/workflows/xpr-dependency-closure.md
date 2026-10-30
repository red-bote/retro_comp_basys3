---
description: Build the Vivado source list for a core by entity closure; classify the video path
---

# Source list for a Vivado project

1. Inventory the archive without extracting: `unzip -Z1 <zip> | sort`.
2. From the core top, follow every `entity work.<name>` (and Verilog module names) to the
   defining file; repeat to a fixpoint. Typical set: CPU library (T80 / T65), `gen_ram`,
   `io_ps2_keyboard`, video and sound modules, PROM VHDL (generated), the wrapper,
   `clk_wiz_0`, third-party imports.
3. Exclude: vendor PLL wrappers, 7-segment decoders, the source board top, unused CPU
   variants, `kbd_joystick` (replaced by the wrapper decoder).
4. Video path, confirmed by reading the code:

   | Core signature | Path |
   |---|---|
   | 15 kHz composite sync only | external scandoubler (MiST) |
   | internal `line_doubler` under `tv15Khz_mode` | internal doubling |
   | progressive branch under `tv15Khz_mode = '0'` (524/525 lines) | native 31 kHz |

5. Add sources and set the top in the project (`make open`, or batch Tcl from `/tmp`),
   then `make diffs` to record the `.xpr` patch.
6. Check: XML well-formed; file count matches the closure plus the XDC; `TopModule` set in
   `sources_1` and `sim_1`; read-only smoke test reports no missing source.
