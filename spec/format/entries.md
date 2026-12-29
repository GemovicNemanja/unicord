# Entries

An entry is a line of a log's body that starts with `- `, and the row block under it when it has rows. This page states how an entry is written and read: the line's grammar, how it splits into parts, its time, its id and its rows. What each part binds to is the tracker's ([tracker.md](tracker.md#binding-a-line-to-the-schema)), what its metadata tokens mean is [provenance.md](provenance.md), and how a deleted or pending entry is written is [edits.md](edits.md).

## The line

```ebnf
entry-line = "- " , ( live | tombstone ) , EOL ;            (* tombstone: edits.md *)
live       = [ check ] , [ when ] , { token } , [ note ] , [ id ] ;   (* parts joined by spaces; one at least *)
check      = "[ ]" | "[x]" | "[X]" ;
when       = stamp | stamp , ".." , [ stamp ] | ".." , stamp ;
stamp      = [ date , "T" ] , hour , ":" , minute , [ ":" , second ] , [ offset ] ;   (* hour 0 to 23 *)
offset     = "Z" | ( "+" | "-" ) , hh , ":" , mm ;
token      = field | tag | link | word ;
field      = name , { "." , key } , "=" , value ;             (* focus=deep  apps.mail=40m *)
value      = member , { "," , member } ;
member     = quoted | link | bare ;
tag        = "#" , tag-word , { "/" , tag-word } , [ ":" , number ] ;   (* #work  #place/home  #ache:2 *)
link       = "[[" , slug , [ "#^" , ulid ] , [ "|" , text ] , "]]" ;
word       = quoted | bare ;
quoted     = '"' , { character | '\"' | '\\' } , '"' ;
note       = "//" , [ " " , text ] ;
id         = "^" , ulid ;                                      (* 26 lowercase Crockford characters *)
```

A reader splits a line in this order. A part that breaks its rule makes the line `entry_invalid`, and the entry is left out, unless a step names another code.

1. **The id.** A line that ends with a space, `^` and a ULID ([IDs](#ids)) ends with its id. A last part that starts with `^` and is no ULID is `entry_id_invalid`.
2. **A tombstone** is content that starts with `~~` ([edits.md](edits.md#deletes)).
3. **The check.** `[ ]` right after `- ` makes the entry pending; `[x]` or `[X]` marks it confirmed by hand ([edits.md](edits.md#pending-entries)).
4. **Parts.** The rest splits at runs of spaces. A `"` opens a quoted string, and `[[` a link, only where a part, a field's value or a list member begins; a space inside either does not split, and one left open is `entry_invalid`. Inside a quoted string `\"` is a quote and `\\` a backslash. A part that begins with `//`, followed by a space or nothing, starts the note, which runs to the id: so a link `https://…` inside a word never starts one.
5. **The time.** The first part is the entry's time when it has the form of `when`. A first part of that shape whose date or clock does not exist, such as `25:00` or `2026-02-30T10:00`, is `time_invalid`. No later part is a time.
6. **Every other part** with an `=` outside quotes and links is a field; one that starts with `#` a tag; a whole link a link; anything else a value word. A field's name follows the field name grammar ([fields.md](fields.md#field-names)), with map keys after points ([fields.md](fields.md#map)); its value is never empty, because a missing value is no field at all. A tag word is a lowercase letter or digit, then up to 31 lowercase letters, digits, `_` and `-`; a tag not of the form is `tag_invalid` and only the tag is left out.

A line longer than `line_bytes`, its terminator left out, is `line_too_long` and is left out; a note longer than `note_chars` characters is `note_too_long`. A `#` and a tag word inside a note is `tag_in_note`: a notes app reads it as a tag and Unicord never does ([limits.json](limits.json)).

## What the parts hold

- **Value words** are the positional value, bound by its kind's written form, with every status and `?` the kinds share ([fields.md](fields.md#what-every-kind-shares)). A status beside another value is `value_conflict` and the entry is left out, except `partial` beside a value of the kind.
- **Fields** bind as the tracker says. Lists are written comma-separated without spaces, a member holding a space or a comma quoted (`"c d",e`). A named quantity written with its unit is quoted, since a space outside quotes ends the field ([fields.md](fields.md#quantity)). A field written twice on a line, or on the line and in the entry's block, is `field_twice`, and that field is left out.
- **Universal fields** are written `dur=1h30m` (a duration), `pause=00:10..00:20,00:41..` (the session's paused spans, clocks resolved as a time field's are ([fields.md](fields.md#time-range-and-datetime)), an open last span meaning paused now) and `att=<path>,<path>` (files under `attachments/`).
- **Tags** are the entry's tags. With `entry_tags.open: false` a tag that no group lists is `tag_unknown`. The number after `:` is the tag's intensity, within `entry_tags.intensity`; without those bounds, or outside them, it is `value_out_of_range`. Either leaves out the tag alone.
- **A link** binds to a link field, a whole link to an entry being `[[<tracker>#^<id>]]`; the text after `|` is shown and never read.
- **A session's value** is its own fact, never read from its span: a session line without value words has no value, which is missing and not zero, and `dur` is still the path to its length. A tracker whose value is its time declares no `value` and reads `dur`, which a `primary` of `dur` makes its headline ([tracker.md](tracker.md#roles)).
- **The note** is free text, never read for values, fields or tags.
- **Day marks.** An untimed entry whose only value word is `complete` or `incomplete` marks its day as logged in full or not, on a tracker with `day.completeness: true`; elsewhere it is `day_mark_not_enabled` and is left out. Of one day's marks, the one with the latest `updated=`, else id, counts.

## Time

The `when` part places an entry in time; an entry without one has its logical day and no instant. The heading fixes the logical day D, and the log fixes the zone and the rollover R. Day D's window runs from D at R to D+1 at R.

- **A clock** resolves to the instant inside D's window with that wall-clock time: on D when it is not earlier than R, else on D+1. So under `## 2026-12-15` with R at 04:00, `00:40` is 00:40 on the 16th. An `offset` reads the clock in that offset instead of the zone, and a writer adds one whenever the device's offset differs from the zone's, as while travelling.
- **A date and a clock** (`2026-12-09T19:00`) is that wall-clock time, whatever its logical day: the heading decides the entry's day.
- **A session** `a..b` is a span. When the tracker files sessions by their start (`day.attribute_to` `start` or `split`), `a` resolves as a clock and `b` to the first instant after it with that wall-clock time; filed by their `end`, `b` resolves as a clock and `a` to the last instant before it. A start or an end written alone resolves as a clock. `..b` is a session whose start is unknown, and `a..` one still running: a timer, written by the device that started it.
- **A span on a point tracker.** On a tracker whose `timing` is `point`, a span `a..b` resolves as a session's does and is read as the point `a`, with the span's length less its pauses as its `dur`, reported as `session_on_point`; its safe fix writes the line as `a dur=<length>`. A span with an open end there, `a..` or `..b`, is `timer_on_point`, and the entry is left out.
- **Daylight saving.** A clock that does not exist in the zone, inside a gap, is `time_nonexistent`, and the entry is left out; an offered fix moves it past the gap. A clock that exists twice is the earlier instant with `time_ambiguous`; a writer adds the offset to every such clock. A session whose dated end is not after its start is `time_invalid`.
- **Duration.** A session lasts from its start to its end, less its pauses. `dur=` gives the duration of an untimed entry, a point or a session with one end; beside both ends it is `value_conflict`, and the ends win.

## IDs

- **The form.** An entry's id is a ULID: 26 characters of Crockford's base 32 in lowercase (`0`–`9`, `a`–`z` without `i`, `l`, `o` and `u`), the first at most `7`. Its first 10 characters are the milliseconds since 1970 at which the entry was first written, so no other token records that. An id is also a block id, so a notes app links to the line in its log; Unicord's own link to an entry names its tracker, `[[<tracker>#^<id>]]`.
- **Minting.** A writer mints an id at the larger of the current millisecond and one past the highest id time this device has minted or read, ignoring times more than `clock_skew_minutes` ahead of its clock, so ids never go backwards; its last 16 characters are random. An id or stamp further ahead than that is `clock_future`, and still orders.
- **A backfill** is an entry whose id time falls after the end of its heading's day; nothing else marks it.
- **Forever.** An id is never reused or changed, and a deleted entry keeps its id ([edits.md](edits.md#deletes)), so no retry, import or other device can bring an entry back.
- **A line without an id** was written by hand. It is read and counted at once, reported as `entry_id_missing`, and gets an id when it is adopted ([edits.md](edits.md#hand-edits)).

## Rows

An entry with rows has one row block: a fenced code block directly under its line, with no line between, which writers indent two spaces.

````markdown
- 18:10..19:28 effort=8 ^01ma01yen0x2y1cf42xvgrecs8
  ```yaml
  blocks:
    - thing: alpha
      sets:
        - {kind_of: light, kg: 60, reps: 5}
        - {kind_of: main, kg: 92.5, reps: 4}
  ```
````

- **Fences.** The block opens with a line of three backticks and `yaml`, indented zero to three spaces, and closes with three backticks at the same indent; its other lines lose that indent and are read as one YAML document by the format's reader ([yaml.md](yaml.md)), whose value is a mapping. A fence indented other than two spaces is `block_indent`, whose safe fix re-indents the block. A block that never closes is `entry_invalid`, and it runs to the next heading.
- **Keys.** The block's keys are the tracker's child names, entry fields of kind `map` or `list` too long for the line, and `text`, the entry's long text, a literal block scalar read like a note. Each child's rows mean what [rows.md](rows.md) says. Any other key is classified in two tiers ([conventions.md](conventions.md#the-closed-schema-in-two-tiers)).
- **Written forms.** Values take their YAML forms ([fields.md](fields.md#kinds)): a link field a bare slug, an entry link `"<tracker>#^<id>"`. A writer writes a row whose rows have rows as a block mapping, and a leaf row as a one-line flow mapping while it stays under 160 characters with at most 8 keys in its one nested mapping or list; otherwise in block style. Both read the same.
- **Problems.** A block that is not directly under an entry line is `block_orphan`, kept and never read. A block larger than `block_bytes` is `block_too_large`, and its entry is left out. A refused block leaves out its entry; a refused row, its row ([rows.md](rows.md#validation)).

## The canonical line

Every managed write prints the lines it writes in this form and never reformats another line ([edits.md](edits.md)); `unicord fmt` prints every line of a log in it:

- Parts in this order, one space apart: check, time, the positional link, value words, the tracker's fields in definition order, `dur`, `pause`, `att`, tags, the metadata tokens in [provenance.md](provenance.md)'s order, the note, the id.
- Clocks as `HH:MM`, seconds only when not zero; durations in their written form; units as the registry spells them ([units.md](units.md)).
- A stamp of the time whose instant falls outside its heading's day window with its date, as `2026-12-15T23:10..06:50` under `## 2026-12-16`; every other stamp as a clock.
- A named quantity in its field's unit as a bare number, in any other unit quoted.
- A value quoted only when its bare form would read back as something else.
