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

## Form

- Tables for structured comparisons (machines, pins, switches, options).
- Tables use fixed-width columns: every cell padded with spaces to the column width,
  so the `|` separators align in a plain text editor; the separator row uses dashes
  to the same width (`|------|`). Applies to every table created or edited; a table
  touched by an edit is re-aligned as a whole.
- Keep aligned tables within the 90-column line width: shorten cell text, split the
  table, or move long explanations to a list or note below the table.
- Short bullets over paragraphs. One fact per line where practical.
- No semicolons joining clauses or list items in prose of user-facing docs (READMEs,
  LICENSE, patch headers) or in code comments of port-authored code. Split joined
  statements into separate sentences or a bullet list. Code and command syntax are not
  affected. Upstream comments stay as shipped. Agent-facing docs (`.agent/`, specs,
  `PORTING_SPEC.md`) are exempt (user, 2026-10-29).
- Absolute dates (`2026-10-24`), never relative ("yesterday").
- Paths and identifiers in backticks; clickable `file:line` references where supported.
- Line width for docs and comments: 90 columns.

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
