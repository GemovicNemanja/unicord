# 0028 — Ship a first build the owner uses before finishing the plan

**Status:** Accepted
**Date:** 2026-12-23
**Supersedes:** —
**Superseded by:** —

## Context

The plan reaches a menu bar the owner can use only after most of M1: the full parser, the engine,
the store, the service and MCP. The contracts are written and the parser reads single files and
folders, but nothing yet logs an entry or shows a number. The owner wants to use Unicord now and
decide what to change from use, not from the specification. On 2026-12-23 the owner decided
that a first usable version ship before the rest of the plan.

## Decision

A first build ships ahead of the remaining tickets. It holds:

- **Reading.** The data folder (`~/Unicord` by default, `-UnicordDataFolder` and `--data` to
  override) read through the existing parser. A file with problems is shown with them, never
  dropped.
- **Logging.** Entry lines parsed and printed for the grammar's common forms (a value, a quantity,
  named fields, a note, a time, a session span), appended through one managed write: lock,
  revision check, validation, atomic replace. Hand edits are picked up by watching the folder.
- **Numbers.** Today's value of each tracker by its aggregate, daily and weekly goals as met or
  open, and the current streak of a daily goal. A value the build cannot compute is shown as
  missing, never as zero.
- **Menu bar.** The status item and a panel listing the trackers with today's value, goal
  progress, one-tap actions for count and check trackers, a one-line log field, sensitive trackers
  blurred, "Open data folder" and "New tracker from template" over the built-in packs.
- **Agents.** `unicord` with `list`, `log`, `today` and `--json`, and `unicord mcp` with the
  `tracker_list`, `entry_record`, `template_list` and `template_use` tools named as in the plan's
  tool list, plus a `today` read.
- **Distribution.** `make app-signed` builds it with the CLI inside; the owner launches it.

Everything else in the plan follows after the owner has used the first build, reordered by what
the owner then asks for. The first build's MCP tools and menu panel are signed off as a whole by
the owner's direction above; later changes to them go through their gates as before. Every
non-negotiable of `AGENTS.md` still holds. A spec gap the first build meets takes the simplest
reading and is listed in its pull request.

## Consequences

The first build covers less of the format than the plan's v1 and shows it: files using what it
cannot compute read with their problems or show missing values. Tickets it touches are finished
later against their full "Done when"; the first build's code is kept and extended, not thrown away.
