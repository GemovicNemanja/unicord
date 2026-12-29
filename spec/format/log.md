# Logs

A log, `trackers/<folder>/<period>.<device>.md` with `type: log`, holds one period of one tracker's entries, written by one device. Its frontmatter's shape is [log.schema.json](log.schema.json). Its body is the data: day headings, and under each the day's entries, row blocks and day notes. How an entry is written is [entries.md](entries.md), what its metadata tokens mean is [provenance.md](provenance.md), and how writers change a log is [edits.md](edits.md).

## The frontmatter

| Key | Holds |
|---|---|
| `tracker` | The `id` of the tracker the log belongs to, quoted as writers quote every id. The log binds to that definition wherever its folder is ([identity.md](identity.md#logs-and-their-folder)) |
| `period` | The period the log holds, quoted: a month `"2026-12"` or a year `"2026"` |
| `device` | The slug of the one device that writes the log |
| `tz` | The IANA time zone the log's clocks are read in |
| `rollover` | The clock, quoted, at which the log's logical days start |

- **Copied once, never changed.** A writer that creates a log copies into it the zone the device is in and the tracker's `day.rollover`, else the setting `time.day_starts_at`. No later edit of the tracker or the settings changes either, so every clock in a log resolves without the settings' history, and a new rollover applies from the next log.
- **Bad or missing keys.** A log missing one of these keys, holding one not of its form, or naming a zone the reader's time-zone database lacks, is `log_header_invalid` and is left out, because none of its lines can be dated.
- **The path agrees.** `period` and `device` equal the file name's. A log where either differs is `log_identity_mismatch`: it is read under its frontmatter and never written, so a copied or swapped file is never written into as another.
- **The tracker.** A log whose `tracker` names no definition the identity checks kept is `log_tracker_unknown` and is left out until one does. Every log of a tracker with `log: false` is `log_not_allowed` and is left out.
- **One writer.** Only the device a log names writes it. Every other device reads it in full, never writes it, and shows it as written by another device, so two devices never write one file.

## Periods

- **A tracker's `log_period`** is `month` (the default) or `year`. A month log is named `YYYY-MM` and holds the logical dates of that month; a year log is named `YYYY` and holds that year's. Weeks and days are not periods: a month of the densest tracker fits the size limits below, and values denser than that belong in the sample sidecars reserved beside a tracker's logs ([reserved.json](reserved.json)).
- **Where an entry is filed.** A writer files an entry in this device's log whose period holds its logical date, a month log before a year log; with none, it creates the log of the period `log_period` names. A change of `log_period` therefore applies from the first period without a log, and nothing is rewritten.
- **A heading outside the period** is `day_outside_period`. Its entries count; an offered fix moves the day into the log of its period.

## The body

```ebnf
body     = { blank | comment | stray } , { day } ;
day      = heading , { blank | comment | note | entry | stray } ;
heading  = "## " , date , [ " " , weekday ] , EOL ;     (* weekday: Mon Tue Wed Thu Fri Sat Sun *)
note     = ">" , [ " " , text ] , EOL ;
entry    = entry-line , [ block ] ;                     (* entries.md *)
blank    = { " " } , EOL ;
comment  = "<!--" , { any } , "-->" , { " " } , EOL ;   (* may span lines *)
```

- **Headings.** A line that starts with `## ` is a day heading. Its date is the logical date of every entry under it, decided when each entry was written and kept by where the entry sits ([entries.md](entries.md#time)). The weekday is optional; a wrong one is `day_weekday_mismatch`, whose safe fix writes the right one.
- **A heading that is not of the form**, or whose date is not a day of the calendar, is `day_heading_invalid`: it and every line under it up to the next heading are left out, since their date is unknown.
- **Order.** Headings ascend, each date once. A heading after a later date is `day_unordered`, whose safe fix moves its day into place; a date's second heading is `day_duplicate`, whose safe fix appends its lines to the first. The entries of every heading count.
- **Day notes.** A line that starts with `>` under a heading is part of the tracker's note for that day; consecutive note lines are one note, joined by line feeds. A day note is the writing device's own and is never merged with another device's.
- **Comments** are kept and never read.
- **Stray text.** Every other line, and anything but blanks, comments and entry lines before the first heading, is `log_stray_text`: kept as written and never read, so a pasted paragraph hides nothing around it.
- **An entry before the first heading** is `entry_outside_day`: it has no day, so its line and any row block under it are kept as written and never read, and the entry is not counted.
- **The written layout.** A writer puts the first heading right after the frontmatter, one blank line after each heading and one before the next, and no blank lines between entries. It inserts an entry under its heading after the last entry whose time is not later than its own, an untimed entry before every timed one; a reader gives the order of entries no meaning.

## Size

A log larger than `log_bytes_warn` is `file_large`. One larger than `log_bytes`, or holding more entry lines than `log_entries`, tombstones included, is `file_too_large` and is left out, with nothing else of its body reported ([limits.json](limits.json)). The limits bound a reader's work and a file a person can still edit by hand.

## Checks across entries

These checks read every log of one tracker together, every device's included.

- **One id, one entry.** Lines of one tracker that hold the same id, change copies aside ([edits.md](edits.md#change-copies)), are one entry written twice. The line with the latest stamp counts: its `updated=`, else a tombstone's `deleted=`, else its id's time; on a tie a tombstone, then the first line by file path and position. Every other line is `entry_duplicate_id` and is left out.
- **Natural keys.** Among live entries of one tracker that hold the same `key=`, the one with the lowest id counts; every other is `entry_duplicate_key` and is left out ([provenance.md](provenance.md)).
- **Cardinality.** Entries of one partition past `cardinality.max` in one period are each `cardinality_exceeded`, in the order of their ids; they still count.
- **Named counts.** Where one day's values of a path are in two named counts, each entry whose count differs from that day's first entry's is `count_units_mixed`, and each count is reduced on its own ([units.md](units.md#the-registry)).
- **Running sessions.** A log holding more than one running session of its tracker reports each after the earliest start as `timer_multiple_open`. A session running longer than the setting `timers.max_open_hours` is `timer_stale`, and surfaces ask whether it is still running.
- **Exclusive sessions.** Two sessions that overlap on a tracker with `exclusive`, or across trackers with the same group word, report the later start as `session_overlap`; both count.
- **Attachments.** A path an entry names in `att=` or a `file` field that names no file is `file_missing`; the entry counts.
