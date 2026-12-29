# 0027 — Keep the entry line and its ID, which agents write without help

**Status:** Proposed
**Date:** 2026-12-23
**Supersedes:** —
**Superseded by:** —

## Context

Decision record 0005 writes each entry as one line, ending in a 26-character lowercase ULID, with
one fenced YAML block for its rows, and waits on this spike. The owner's decision on entry IDs
chose the ULID in the file and asked for its token cost to be measured. Declared one-line row
patterns (`children.<x>.line`) are reserved in the format and not built. The plan's eval targets
for the entry syntax in `files` mode are 95% of lines valid on the first write and every line valid
after one `unicord check`; until `unicord check` exists, a checker built from the draft grammar
stands in for it.

The spike ran 30 logging and editing tasks, one per worked-library folder, on Claude Code and Codex
in `files` mode, with no help beyond the folder's README draft. The owner
ran it with each host's default model,
one trial per task. The spike's result, kept with the spike outside this repository (record 0030),
holds every trial; the numbers that decide are below.

## Decision

The rule, fixed before the run:

- **Go** when, on each host, at least 95% of the entry lines written on the first write have no
  error, and after one check round every line has none. Then 0005 stands as written: ULIDs stay,
  with their measured cost recorded here, and declared row patterns stay reserved.
- **Fallback, by cause.** When a host misses a target, the errors that make it miss decide what
  changes; each change covers only its cause, and the affected tasks are run again after it.
  - *IDs* (`spike_entry_id_missing`, `spike_entry_id_malformed`, `spike_entry_id_duplicate`, or more
    than 5% of new lines with an ID time more than ten minutes from both the trial's run and the
    time its prompt states): the ULID stays in the format, and a line
    written by hand or by an agent in `files` mode may leave the ID out; `unicord check` reports
    it as fixable, and the fix or the next managed write mints it. The log contract and the folder
    README change; the format's ID does not.
  - *Rows* (YAML refusals, `block_orphan`, unknown row keys, or row blocks costing more than twice
    the tokens per row of the line they belong to): declared one-line row patterns move from
    reserved to built. The plan's reserved list, `spec/format/reserved.json` and the log contract
    change (Plan and Format gates).
  - *Line forms* (unparsed words, quoting, number forms, binding): the log contract's draft changes
    the forms the errors point at, and its fixtures cover them.
  - *The check round* (lines still invalid after it): the diagnostics' messages and hints change
    first, since the agent saw them and still failed.
- A trial that failed for a host reason (sign-in, crash, timeout) is run again and not counted.

The outcome: **go.** On the first write, 41 of 41 entry lines had no error on Claude Code and 40
of 41 (97.6%) on Codex; after one check round, 41 of 41 on each. No ID error occurred: all 37 new
lines per host carry an ID with a plausible time. No row error occurred. The one first-write
error was a named quantity written with its unit unquoted (`dose=15 g`), an open question for the
log contract that the check round fixed. No trial failed for a host reason. Decision record 0005
stands as written and its status becomes Accepted.

## Consequences

- **Buys:** evidence that agents write the entry syntax unaided, from the folder README alone, and
  a measured cost of the ID.
- **Costs:** a written entry line costs about 39 to 42 tokens, of which the ` ^<ulid>` suffix is
  about 15, 37% to 38%; without the ID a line costs about 24 to 26. A row block costs 76 tokens,
  29 per row. Counted with the offline estimate.
- **Forecloses:** building declared row patterns in v1 without new evidence.
- **Plan and spec changes:** none. The log contract settles the open questions the spike found,
  listed in its result: quoting IDs in log frontmatter, a named quantity with its unit, a line
  without an ID, an undated start after its end, a session's positional duration, the severities
  and codes no document gives, and a span on a tracker without sessions. Whether agents should
  prefer an existing option of an open choice is a question for the guidance text.
