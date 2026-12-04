# Operational rules

Rules for agents working on the Basys 3 porting repositories. They govern how work is
done, not what the hardware does (see `30-hdl-conventions.md`).

## Terminology

- hardware: one hardware platform built in FPGA (one machine repository).
- machine: a hardware platform combined with one romset (some hardware supports several).
- Say "roms" / "romset", never "MAME roms". Describe machines and hardware, not "games" or
  "arcade". Upstream file names keep their names.

## Ownership and git

- The user stages, commits and pushes. Agents never stage, commit, push, amend, rebase or
  force-push; they prepare working-tree changes and give the user the commands.
- Each machine is its own git repository; run git from inside the target repository.
- Inspect git only when asked, once, read-only.
- Deleting or overwriting anything outside a clean rebuildable state (build outputs, local
  caches) needs the user's confirmation; list the targets first.
- MiSTer-devel fork working trees (`MiSTer-devel/Arcade-*_MiSTer`) have `origin` set to
  the MiSTer-devel upstream. They are committed locally only, never pushed (no personal
  forks yet). Give commit commands for them, push commands only for `retro_comp_basys3`.
- Commit messages: about one line, imperative, 72 columns max. What the change is
  (feature, fix with the issue named), then a brief how. Bullets only when one line
  cannot hold it. No rationale, measurements, test logs or attribution trailers
  (no Co-Authored-By).
- `retro_comp_basys3` commits start with the machine or project name
  (`Robotron: ...`) and cover one machine each. Shared changes (tooling, specs, rules)
  go in their own commit. The same mechanical change across many forks goes in one
  `forks: ...` commit.

## Builds

- Never run synthesis, implementation or bitstream generation (`make bitstream`, Vivado
  `launch_runs`) unless the user explicitly asks in that message.
- Allowed without asking: project creation, `clk_wiz` generation, parse-only
  `check_syntax`, opening a project read-only, `make project`, `make diffs`, `make patch`.
- Run Vivado batch from a directory under `/tmp` so `vivado.log` / `vivado.jou` stay out
  of the repository.
- Tool resolution: environment variable, then project default, then ask. `VIVADO`
  (default `/tools/Xilinx/Vivado/2020.2/bin/vivado`), `ROMDIR` (default `~/roms`),
  `ROMZIP` (explicit zip list).
- Long runs (xsim, agent synthesis checks, batches of `make` targets over many forks):
  one at a time, under `nice -n 19`. State the estimated run time and ask before a run
  over about 15 minutes. Reason: parallel or large runs stalled the VM (2026-11-19,
  2026-12-01).
- On the xc7a35t, resource use only has to fit. Prefer the shorter build time over
  saving block RAM or LUTs while the part has room.

## Static scripts and sources

- No shell here-documents (`<<EOF`) that write Tcl, VHDL, Verilog, XDC or shell scripts.
- Vivado logic lives in tracked `.tcl` files, parameterized with `-tclargs`; shell scripts
  only resolve paths and invoke Vivado.
- HDL (the Basys 3 top, imports) is a tracked file, edited directly and recorded as a
  patch; never emitted by a script.
- Reason: generated text is not reviewable or diffable as a file, hides changes from
  `git diff`, and duplicates content between the generator and its output.
- One-off agent helper scripts in a scratch directory are outside this rule; nothing they
  write is tracked unless reviewed as a file.
- New or edited comments in HDL, Tcl, scripts and Makefiles start with a capital letter
  and end with a period. A short end-of-line fragment is exempt. Upstream comments stay
  as they are.

## Filesystem scope

- Read and write only inside the working repository and approved locations: `/tmp`
  scratch, `ROMDIR` / `ROMZIP` (romsets, read only), the Vivado install, the Quartus
  install `/tools/intelFPGA_lite/17.0` (MiSTer build checks).
- Anything else needs the user's explicit permission.
- Experiment copies of forks and their builds go in `~/tmp/<name>` (approved). `/tmp`
  is cleared when the VM restarts. Vivado batch runs for normal builds still run from
  `/tmp` (logs only).

## Method

- Specification first: new work starts with a specification document (`.md`) that is kept
  aligned with the implementation as it changes.
- Findings are confirmed with the user before they drive changes; facts not verified in
  the session are stated as unverified.
- Prefer refactoring for long-term maintainability over minimal effort or risk; record
  each such refactor in the specification.
- Pilot first: apply a pattern to one machine, show the result, then roll out.
- Verify mechanically where possible: patch reproduces the tracked file, tree regenerates
  from the zip, parse-only checks pass. Report results faithfully, including failures.
- Hardware verification is the user's; record results with absolute dates.
- Do not post to external trackers (e.g. Jira) or publish anything without the user's
  confirmation.
