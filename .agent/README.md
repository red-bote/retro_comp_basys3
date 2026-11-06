# AI Coding Agent Rules and Workflows

This directory contains workspace guidance and standardized procedures for AI coding
agents working on the `retro-comp-basys3` repository and machine ports.

Location: `retro_comp_basys3/.agent/` (moved from the workspace root 2026-10-28). Paths
in rules and workflows are relative to the `retro_comp_basys3` repository root unless
they name a machine repository.

## Structure

| Path         | Purpose                                                              |
|--------------|----------------------------------------------------------------------|
| `rules/`     | operations, writing style, doc partitioning, HDL, sources, layout,   |
|              | copyright                                                            |
| `workflows/` | procedures: machine ports, board top derivation, Vivado batch build, |
|              | dependency closure, publishing                                       |
| `templates/` | file templates (Basys 3 wrapper header, Basys 3 README)              |

## Conventions

- Rules are plain Markdown files, organized with one topic per file. Activation modes
  (always on, manual, or pattern-matched by file glob) are configured in the agent
  workspace settings.
- Workflow files carry a `description` front-matter attribute and numbered sequential
  steps.
- Agents operate strictly within approved filesystem boundaries and require explicit user
  permission for git inspection and execution of full synthesis/implementation runs.
