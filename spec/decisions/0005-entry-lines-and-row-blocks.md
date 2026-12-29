# 0005 — Write each entry as one line, with one fenced block for its rows

**Status:** Accepted
**Date:** 2026-12-17
**Supersedes:** —
**Superseded by:** —

## Context

Entries are what agents write most and what the person reads most. Agents write them through MCP and, in `files` mode, by editing log files directly; the person reads and edits them in any editor and in Obsidian. A tracker may have nested rows, several levels deep, each with its own fields (`PLAN.md` §4.4).

The forms considered were:

- **One YAML record per entry.** Uniform and easy to parse, but verbose to read, costly in tokens, and full of quoting traps for agents writing by hand.
- **A table row per entry.** Compact, but nested rows do not fit and wide trackers become unreadable.
- **One line per entry, with a fenced YAML block only for rows.** Short for the common case, structured where structure is needed.

The owner's format decision of 2026-12-16 identifies every entry by a 26-character lowercase ULID written in the file, which also records when the entry was written; another format decision of that day makes pending entries Markdown task checkboxes. The open question is what these forms cost agents in tokens and errors.

## Decision

- **The entry line.** Under a `## <date> <weekday>` heading naming its logical day, each entry is one line: `- `, an optional review check (`[ ]` or `[x]`), an optional time or session, value words and `name=value` tokens, tags and links, metadata tokens, an optional `// note`, and ` ^<ulid>` at the end. The grammar, token order and binding rules are `PLAN.md` §3.5's, formalized in `spec/format`.
- **Rows.** An entry with rows has exactly one fenced `yaml` block directly under its line, indented two spaces, in the strict YAML subset. Containers whose rows have children use block style; leaf rows are one-line flow maps while they stay under 160 characters with at most 8 keys in their nested map, and block style otherwise. Both forms parse the same.
- **Pending entries** are `- [ ]` lines; ticking one by hand confirms it, and the confirmation is audited.
- **Deletions** are tombstones: the original content struck through with `~~`, then `deleted=`, `deleted_by=`, an optional `reason=` and the same ID, so a deleted entry never comes back.
- **Declared shorthand row patterns** are reserved in the format and not built.

**What this waits for.** The `entry-syntax` spike runs 30 logging and editing tasks on two hosts in `files` mode, with ULIDs, notes, dotted field names and row blocks in flow and block style, scored by a checker built from the draft grammar. It passes at 95% valid on the first write and 100% after one check round, and it measures the tokens per line read and written. On a pass this record's status becomes Accepted; otherwise the spike's record supersedes it with the line forms that change.

## Consequences

- **Buys:** a simple entry costs about one short line; the person reads a month file top to bottom; the ULID is also an Obsidian block ID, and a link names one entry as `[[<tracker>#^<ulid>]]`; rows keep full structure without making every entry YAML.
- **Costs:** two grammars in one file, the line and the YAML subset, each with its own diagnostics; a 27-character ID suffix on every line, whose token cost the spike measures; writers must keep a row block directly under its line.
- **Forecloses:** a second entry syntax for the same data. Shorthand row patterns can arrive later only as the reserved form.
- **Plan and spec changes:** none while the spike passes. `spec/format` states the grammar under the Format gate, and the spike's record is attached to that sign-off.
