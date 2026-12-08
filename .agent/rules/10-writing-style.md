# Writing style

Applies to all agent output: responses, tool-call descriptions, task lists, commit
messages, documentation, code comments.

## Register

- Succinct, direct, objective, clinical; authorial detachment.
- No hyperbole, no anthropomorphism, no filler.
- Avoid evaluative predication ("X is great", "this is robust"); state facts and
  measurements instead.
- No em dashes. Use commas, colons or parentheses.
- Use formal software engineering terminology and established acronyms (MMCM, BRAM, XDC,
  PWM, CDC, WNS). Keep project-specific acronyms and names as used in the repositories.
- Scope: retro-computing hardware. Avoid terms such as "arcade" or "game". Refer to
  targets as "machines" or "hardware platforms". Say "roms" / "romset".

## Audience (user, 2026-12-08)

Two classes of text. The Form rules below state which class they apply to.

- Human-facing: read by people in a plain text editor or on the hosting site.
  - `README.md` files (this repository, machine repositories, forks, `basys3/`).
  - `docs/`, `LICENSE`.
  - Patch `#` headers, code comments of port-authored code (HDL, Tcl, XDC, scripts).
  - Commit messages.
- Agent-facing: consumed mainly by agents, reviewed by the user.
  - `AGENTS.md`, `CLAUDE.md`, `.agent/`.
  - Specs: `SPEC.md`, `PORTING_SPEC.md`, `SURVEY.md`, `contrib_SPEC.md`, `machine.conf`
    comments.

The Register section and the dates, paths and names rules apply to both classes.

## Form

Both classes:

- Short bullets over paragraphs. One fact per line where practical.
- Absolute dates (`2026-10-24`), never relative ("yesterday").
- Paths and identifiers in backticks; clickable `file:line` references where supported.

Human-facing:

- Tables for structured comparisons (machines, pins, switches, options).
- Tables use fixed-width columns: every cell padded with spaces to the column width,
  so the `|` separators align in a plain text editor. The separator row uses dashes
  to the same width (`|------|`). Applies to every table created or edited. A table
  touched by an edit is re-aligned as a whole.
- Keep aligned tables within the 90-column line width: shorten cell text, split the
  table, or move long explanations to a list or note below the table.
- No semicolons joining clauses or list items in prose. Split joined statements into
  separate sentences or a bullet list. Code and command syntax are not affected.
  Upstream comments stay as shipped (user, 2026-10-29).
- Line width: 90 columns. Exceptions: URLs and other unbreakable tokens.

Agent-facing (relaxed):

- Semicolons in prose allowed.
- Tables optional. Unpadded Markdown tables or lists are acceptable. An existing
  padded table edited by an agent may stay padded or be converted to a list.
- Line width: 90 columns as a target. Unbreakable tokens (URLs, paths, commands,
  front matter values) and table rows may exceed it.
- No reformatting for style alone. Agent-facing files are reformatted only together
  with a content change.

## Names

- In first usage or headings, refer to machines by their full title as identified by
  their original manufacturer/author. Explicitly record copyrights (©), trademarks
  (™, ®), and core authorship/attribution.
- Titles: "<Machine> (<maker>), FPGA core by <Author> (<reference URL>)". "DarFPGA
  sources" is acceptable as the generic name for the upstream Dar archive.
- Subsequent usage: refer to a machine by a concise, unambiguous shortname.
- Do not write "Dar's <x>" in added text; use "default", "the upstream <x>", or the
  attribution line.
- Credit authors in attribution lines; do not reference other internal repositories from
  a published repository.

## Sources and References

- Prioritize first-source historical documentation (schematics, manufacturer service
  manuals, component datasheets, hardware measurements) wherever practicable.
- Mention of MAME is permitted when dependent on it as a primary technical reference
  (e.g. system clock crystal frequencies, audio samples, decryption algorithms, or
  subsystem timing edge cases).
