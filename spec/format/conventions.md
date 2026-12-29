# Conventions every file shares

The rules below hold for every file the [layout](layout.md) parses, in the order a reader applies them: bytes, then the frontmatter, then the header, then the type's own schema. A problem that leaves out the file stops the steps after it. A file left out is still listed with its diagnostics, never dropped silently and never replaced by an earlier copy.

## Bytes

- **Encoding.** A file is UTF-8 (RFC 3629) with no NUL byte, and a CR byte only right before an LF. Anything else is `encoding_invalid`, spanning the first offending byte: the first byte of an ill-formed sequence, the NUL or the CR. Only the problem at the lowest offset is reported.
- **Byte-order mark.** The bytes EF BB BF at offset 0 are accepted and reported as `bom_present`, whose safe fix removes them. Spans still count them. U+FEFF anywhere else is an ordinary character.
- **Line endings.** Each line ends with LF or CRLF. A file that uses both is read as it is and reported as `line_endings_mixed`, spanning the first terminator that differs from the file's first one; its safe fix removes every CR before an LF.
- **Writers write LF.** A managed write into a file whose every line ends with CRLF writes CRLF in the lines it adds, so a write never mixes a file's endings. `unicord fmt` writes LF.
- **The final newline.** Writers end every file with a line terminator. A reader accepts a last line without one and reports nothing; a managed write that adds a line after it writes the missing terminator first, and `unicord fmt` adds it.

The settings file is read under the same byte rules; its contract (`spec/settings`) says how its problems are reported.

## Frontmatter

Every parsed Markdown file starts with frontmatter.

- **Opening.** The file's first line, after a byte-order mark, is exactly `---`. Otherwise the file is `frontmatter_missing`, spanning its first line without the terminator; an empty file spans zero bytes at its start.
- **Closing.** The frontmatter ends at the next line that is exactly `---`. With none, the file is `frontmatter_unclosed`, spanning the opening `---`. A line holding `---` with anything else, trailing spaces included, or holding `...`, closes nothing: inside the frontmatter it is a YAML document marker.
- **The frontmatter** is the bytes after the opening line's terminator, up to the start of the closing line. Longer than the `frontmatter_bytes` limit ([limits.json](limits.json)), it is `frontmatter_too_large`, spanning those bytes, and is not read.
- **The body** is everything after the closing line's terminator, and may be empty.
- **Reading.** The frontmatter is read as YAML under the format's profile ([yaml.md](yaml.md)). Its value must be a mapping; anything else, an empty frontmatter included, is `frontmatter_not_mapping`, spanning the frontmatter.

## The header

The members every file shares are defined in [header.schema.json](header.schema.json). A reader checks them in this order, and a step that leaves out the file stops the steps after it.

1. **The version.** `unicord` is the format version. Without it the file is `version_missing`. With any value but the integer 1 it is `version_unsupported`: the file is shown read-only, never written and never interpreted ([versioning.md](versioning.md)).
2. **The type.** `type` names what the file is. A file without one, with a value that is not a type, or with a type other than the one [layout.json](layout.json) gives its path, is `type_invalid`. A `pack` exists only inside the app, so a data folder never holds one.
3. **The shared keys.** `aliases`, `cssclasses` and `tags` are lists of strings and `metadata` is a mapping, on every file, so the folder works as a notes vault: its properties panel, tags and aliases read them. Unicord never reads `metadata`. A shared key of the wrong shape is `field_type`; the key is left out and the file is kept.
4. **Identity.** A tracker, a collection, an item, a dashboard and a custom template carry `id`, `name` and optionally `former_names` ([identity.md](identity.md)).

Every other key is the type's own, and its schema is the type's contract.

## The closed schema in two tiers

Each type's schema names every key it allows at each mapping it defines, and the shared keys are allowed at the top of every file. A key it does not name is classified against the keys allowed at that place:

| The key | Reported as | Then |
|---|---|---|
| Reserved at that place ([reserved.json](reserved.json)) | `field_reserved_newer` | Ignored |
| Within edit distance 2 of an allowed key | `field_unknown`, suggesting the closest allowed key | Left out; an offered fix renames it to the suggestion |
| Anything else | `field_unknown_newer` | Ignored |

The edit distance is the Levenshtein distance: the fewest insertions, deletions and substitutions of single Unicode scalar values that turn one key into the other. Among allowed keys at the smallest distance, the suggestion is the first in byte order. A typo therefore fails loudly, while a key a newer version wrote leaves an older reader working ([versioning.md](versioning.md#compatible-changes)).

## Written forms

The forms below are shared by every value of their kind, in frontmatter, row blocks and entry lines alike. The contracts that bind values say where each form is expected and what is reported when a token is not of the form at all.

- **Numbers** are the YAML subset's integers and decimals without an exponent: an optional `-`, digits without leading zeros, and optionally `.` and one or more digits. No `+`, no thousands separators, no exponent. Where a number is expected, digits with a comma among them (`1,5`, `1,500`) are `number_locale`. When the token holds one comma, no point, and other than three digits after the comma, an offered fix replaces the comma with a point; `1,500` gets no fix, because it could mean 1.5 or 1500.
- **Quantities** are a number, one space and a unit: `250 mL`. A unit is one or more characters, none a space, the first not a digit, `+`, `-` or `.`; which units exist is the unit table's. Where a quantity is expected, a number with a unit glued to it (`250mL`) is `value_unit_glued`, whose safe fix inserts the space.
- **Durations** are one to four components in the order days, hours, minutes, seconds, each digits followed by `d`, `h`, `m` or `s`: `30d`, `1h30m`, `45m`, `90s`, `2h05m10s`. Its value is the total in seconds, a day being 86,400; a component may exceed 59. Where a duration is expected, a colon form (`1:30`, `1:30:00`) is `duration_colon_form`, because it could mean hours or minutes; it has no fix, since only the writer knows which was meant.
- **Dates** are `YYYY-MM-DD`, a day of the Gregorian calendar.
- **Instants** that machines stamp are RFC 3339 in UTC with milliseconds: `2026-12-16T14:02:11.513Z`, a real date and a time with seconds from 00 to 59.

## Revisions

Two different things are called a revision, and the format never confuses them.

- **A definition's revision** is the integer `revision` member that writers raise when the definition's meaning changes. Its rules are the tracker schema's.
- **A file's revision** is `sha256:` and the lowercase hexadecimal SHA-256 of the file's bytes as stored. The managed write compares it (`spec/store`). It is computed, never written into a file.

## Bodies

A file's body, after its frontmatter, is free Markdown for people and agents, and Unicord never parses it, except in a log, where the body is the data.
