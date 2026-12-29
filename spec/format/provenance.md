# Provenance and metadata tokens

Every entry says who wrote it, who last changed it and when, and where its values came from. These facts are metadata tokens on the entry's line, `name=value` parts whose names no field may take ([fields.md](fields.md#field-names)). This page is the one list of them and of the writers `by=` names. Unicord stores provenance and never fetches facts to check it.

## Tokens

In the order a writer prints them ([entries.md](entries.md#the-canonical-line)):

| Token | Value | Meaning |
|---|---|---|
| `by` | A writer, below | Who wrote the entry |
| `key` | 1 to 64 of `A`–`Z`, `a`–`z`, `0`–`9`, `:`, `.`, `_`, `-` | A natural key: the id of a record copied from outside, as `<source>:<kind>:<id>` |
| `src` | A source word, optionally `:` and the source's own id | Where the entry's values came from |
| `conf` | `high`, `medium` or `low` | How sure the writer is of the values |
| `estimated` | A list of the entry's field paths, `value` for the positional one | Which values are guesses |
| `rev`, `rev.<link>` | An integer from 1 | The revision of the item a snapshot copied ([expressions.md](expressions.md#snapshots)); `rev.<link>`, naming the link field, when one entry copies from several items |
| `approx` | `year`, `month` or `week` | The entry's date is known only to that precision |
| `updated` | An instant in UTC with milliseconds | When the entry's content last changed |
| `ed` | A writer, or a device's slug | Who made that change, written only when it differs from `by` |
| `deleted`, `deleted_by`, `reason` | | A tombstone's ([edits.md](edits.md#deletes)) |

- **A token not of its form** is `field_type`, and the token alone is left out.
- **Rows** carry `src`, `conf`, `rev` and `estimated` as keys, in the same forms ([rows.md](rows.md#row-provenance)).
- **Reserved:** `owner`, `who` and `srcrev` ([reserved.json](reserved.json)). `who` and `srcrev` are reported as `field_reserved_newer` and ignored; a line with `owner` is a change copy ([edits.md](edits.md#change-copies)).

## Writers

`by=` names the writer of an entry, and `ed=` the writer of its last change. A writer is one of these words, `import:` and a source word, or an agent's name: a lowercase letter, then up to 63 lowercase letters, digits and `-`, as the person's agent connection names it. No writer carries a version; the journal records the version of the program that wrote (`spec/store`).

| Writer | Wrote it |
|---|---|
| `menu` | The menu, the default: an entry with an id and no `by=` is the menu's |
| `window`, `widget`, `control`, `shortcut` | The app's window, a widget, a control, a keyboard shortcut |
| `intent` | Siri, Spotlight or Shortcuts, which the system does not tell apart |
| `cli` | The command line |
| `hand` | A person editing the file; a line without an id and without `by=` is one |
| `inbox` | Notes filed from the inbox, a reserved path ([layout.json](layout.json)) |
| `rule` | A `stop` rule that ended a session ([judgement.md](judgement.md#rules)) |
| `import:<source>` | An import from the named source |
| An agent's name | An agent writing through Unicord's tools, such as `claude-code` |

The person's writers are `menu`, `window`, `widget`, `control`, `shortcut`, `intent`, `cli`, `hand` and `inbox`; every other writer acts for the person and may be held for review ([edits.md](edits.md#pending-entries)).

## Rules

- **`updated=`** is written with `ed=` on every change of an entry's content, as the largest of the current millisecond, one millisecond after the previous `updated=`, and one millisecond after the id's time, so it never goes backwards. A stamp further ahead of the reader's clock than `clock_skew_minutes` is `clock_future`, and still orders.
- **Natural keys block forever.** A writer never writes a second entry with a `key=` a live or deleted entry of the tracker holds; a tombstone keeps its key for this ([edits.md](edits.md#deletes)). The keys that make an agent's call safe to retry are not natural keys and never enter a file (`spec/store`).
- **Sources** are an open namespace with a core of `user`, `estimate`, `measured`, `label`, `import`, `device` and `derived`. A source word is a lowercase letter, then lowercase letters, digits, `_` and `-`; any word a writer chooses is kept and shown as written. `agent_estimate` is read as `estimate` with `src_alias`, whose safe fix writes `estimate`.
