# Documentation partitioning and level of detail

Each piece of information has one home, written for that home's reader at that home's
level of detail. Other documents point to it rather than repeat it.

- `README.md` (per machine repo, Basys 3 README of a fork)
  - Reader: end user who clones and builds
  - Content: layout and wording per `.agent/templates/basys3_readme.md`: identity line
    (machine, year and maker, core author, upstream link), Hardware, Build (`make roms
    bitstream load`, overrides), IO table, DIP table, Clock, VGA (where changed), Core
    changes (one line per patch, problem first), Third-party additions (only if any),
    License. No resource or timing figures (`make metrics`)
  - Level of detail: minimal: what it is and how to start; no implementation detail, no
    status narrative
- `LICENSE`
  - Reader: user, redistributor
  - Content: MIT for the port's own files and changes; scope preamble; upstream and
    third-party terms stay with their files
  - Level of detail: fixed text, identical across repos
- `contrib/SPEC.md` (per repo, identical across repos)
  - Reader: developer
  - Content: layout, source classes and provenance, dev lifecycle (`pristine` .. `check`),
    user build, conventions
  - Level of detail: complete and normative; no machine-specific content
- `PORTING_SPEC.md` (per machine, where kept)
  - Reader: developer
  - Content: design intent: clock choice, video path, input analysis, DIPs, each patch and
    why the wrapper could not do it
  - Level of detail: full technical reasoning; no status, no build report
- patch `#` header
  - Reader: reviewer
  - Content: what the patch changes and why
  - Level of detail: 1-5 lines, self-contained, no dates, no references to other
    repositories
- code comments
  - Reader: maintainer reading the HDL
  - Content: significant findings and deviations from the source
  - Level of detail: terse, at the logic they describe; see `30-hdl-conventions.md`
- `TODO.md` / `KNOWN_ISSUES.md` (workspace)
  - Reader: project owner
  - Content: open items, decisions, dated results, history
  - Level of detail: dated, factual
- specification for a task (`*_SPEC.md`)
  - Reader: owner, agent
  - Content: goal, decisions, steps, checks, status
  - Level of detail: updated as the work proceeds

## Rules

- Forks of git-hosted upstreams: `PORTING_SPEC.md` and patches are kept in
  `retro_comp_basys3/forks/<user>/<repo>/`, not in the fork
  (`retro_comp_basys3/forks/SPEC.md`).

- Status lives in one place (workspace tracking); machine READMEs carry at most "not
  verified" notes on specific features.
- History (dates, test narratives, previous designs) belongs in git and the tracking
  documents, never in code comments or published READMEs.
- Implementation detail belongs in specs, not READMEs.
- Every non-pristine file is attributable: origin URL, true author, license, local path.
  The pinned commit is recorded in `machine.conf`, the spec and the patch header, not
  in READMEs. Vendor templates (board XDC, empty Vivado project, IP
  output) are not listed.
- When content moves, leave a pointer, not a copy.
