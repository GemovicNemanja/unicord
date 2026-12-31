# Fields

A field is a named value on an entry, a row or an item. Its kind says how the value is written, checked, combined and drawn. One field spec serves every place a field is declared: a tracker's `value` and `fields`, every child's `fields`, a collection's fields, and the `of` of a `range` or `list`. Its shape is `$defs/field` in [tracker.schema.json](tracker.schema.json).

## Field names

- **Grammar.** A field, child, computed field or metric name is a lowercase letter, then lowercase letters, digits and `_`, 32 characters at most.
- **Reserved at the entry level:** the metadata tokens of [provenance.md](provenance.md) (`by`, `key`, `src`, `conf`, `estimated`, `rev`, `updated`, `ed`, `approx`, `deleted`, `deleted_by`, `reason`, and the reserved `owner`, `who`, `srcrev`), the universal fields `dur`, `pause` and `att`, `text`, the key of an entry's long text in its row block ([entries.md](entries.md#rows)), and `value`, `entry`, `parent`, `item`, `self`. **In a row:** `src`, `conf`, `rev`, `estimated`, `entry`, `parent` and `self`. **At every level:** `it`. **As a child's name:** also `entries`, `days` and `partitions`. **In a collection:** also the item keys of [item.schema.json](item.schema.json). A reserved name is `field_reserved`, and the field is left out.
- **One level, one name.** A name a field, child or option lists in `former_names` or `former_options` is never given to another at the same level (`name_conflict`), so an old line never becomes ambiguous.

## The field spec

| Key | Meaning |
|---|---|
| `kind` | One of the kinds below. `boolean` is read as `check` |
| `label`, `help` | A display name; one sentence shown in forms and served to agents |
| `required` | A value must be present on every entry or row dated on or after the field's `from`, else `field_missing` |
| `default` | The value the index uses when none is written, never written back. A bare number is in the field's unit; on a quantity of several dimensions without a `unit` it carries its unit, unless `count` is one of them, else `default_unit_missing` |
| `presets` | Quick values, which become actions when the tracker declares none |
| `direction` | `up`, `down` or `none` on numeric kinds and `range`: which way is better for colours, default records and narration. The primary takes its default from `polarity`; other fields `none` |
| `display`, `precision` | How values are shown ([units.md](units.md#display)) |
| `unit`, `dimension`, `convert` | The field's unit, or the dimensions its values may have, and conversions true for it ([units.md](units.md)) |
| `min`, `max`, `step` | Bounds and grid of numeric, date and time kinds, inclusive. Outside them, or off the grid counted from `min`, is `value_out_of_range` |
| `unit_keys`, `units_from` | `unit_keys`, on a `quantity` or `duration` in a row: whether it may be written under a unit key ([rows.md](rows.md#unit-keys)). `units_from`, on a `quantity`: the link field whose item's own units and conversions it also takes ([units.md](units.md#scopes)); without it, the only link field of its level |
| `snapshot` | Filled at write time from a linked item ([expressions.md](expressions.md#snapshots)) |
| `aggregate` | The field's reducer or pipeline ([rows.md](rows.md#aggregation)) |
| `from`, `retired`, `former_names`, `was` | Changes over time ([evolution.md](evolution.md)) |
| `sensitivity` | `sensitive` marks the field and every value computed from it |

Every other key is a kind's parameter, below. A parameter its kind does not take is `field_type`.

## Kinds

**Written** is how a value is written on an entry line (positionally, or after `name=`) and in YAML (a row, an item or a default); a value not of its kind's form is `field_type`, and its entry or row is left out. **Reducer** is the default when the field is reduced without one.

| Kind | Parameters | Written | Valid when | Reducer |
|---|---|---|---|---|
| `check` | `labels` (`{done, failed}`, display only) | positionally a status word; `true` or `false` after `=` and in YAML | A status word or a boolean | `any` |
| `count` | `unit` (a count unit) | `3`, `3 <unit>` | A whole number; `3.0` is `field_type` | `sum` |
| `quantity` | `unit` or `dimension`, `convert` | `250 mL`; a bare number in the field's unit; `<40`; `18.50 CHF @1.0710`; in YAML a number or a quoted quantity | A number whose unit converts to the field's (`unit_dimension_mismatch`); a clip mark; a rate only on a variable dimension | `sum`; `last` for a stock; `mean` in an affine dimension |
| `duration` | | `1h30m`, `45m`; in YAML the same quoted, or whole seconds | The written form of [conventions.md](conventions.md#written-forms) | `sum` |
| `scale` | `labels` (one per point, or `{low, high}`), `colors` | `4`, `-1`, or a label | On the grid from `min` to `max`, `step` at least 0.1 | `mean` |
| `choice` | `options` (a list or `$set`), `ordered`, `multiple`, `open`, `retired_options`, `former_options`, `colors`, `state_of`, `terminal` | `v60`; multiple `a,b` on a line, `[a, b]` in YAML | An option, below | `mode`; `union` with `multiple` |
| `text` | `max_length`, `multiline` | Quoted on a line when it holds a space; never parsed | At most `max_length` characters, else `value_out_of_range` | `count` of present values |
| `time` | `from_midday` | `"23:40"` | A clock `HH:MM[:SS]` | A circular mean |
| `date` | `approx: allowed` | `2026-03-01`; with `approx`, `2019-05` or `2019` | A day from 1900-01-01 to 2199-12-31, else `date_out_of_range` | `last` |
| `datetime` | | RFC 3339, the offset optional where it is the file's zone | A real date and time | `last` |
| `range` | `of` | `120..140 mg/dL`, `"00:41..01:37"` | Both ends valid for `of`, the low end not above the high (`range_inverted`) | The mean of `.mid` |
| `position` | `unit`, `levels`, `of`, `run_by`, `backwards` | `112..148`, `..148`, `48210`, `S01E03..S01E05` | Below | `sum` of `.delta` |
| `geo` | `precision` | `44.8176,20.4569`, with a radius in metres as a third number | Latitude −90 to 90, longitude −180 to 180, radius above 0 | `last` |
| `link` | `to`, `positional` | `[[slug]]` on a line; a bare slug in YAML; an entry as `[[slug#^<id>]]` or `"slug#^<id>"` | Resolves among the targets of `to` | `distinct` |
| `list` | `of`, `min_items`, `max_items` | `a,b,"c d"` on a line; a YAML list | Each member valid for `of`, the length in bounds | `count` per member |
| `file` | `accept`, `max_bytes` | A path relative to the folder, under `attachments/` | Below | `count` |
| `map` | `keys`, `value`, `units`, `unit_suffix`, `labels`, `key_aliases` | `name.key=value` on a line; a YAML mapping | Below | Each key by its value's kind |
| `tags` | | The entry's tags are its value | As `entry_tags` declares | `count` per tag |

A tracker that declares no `value` has entries without a value: each is one occurrence, counted.

### What every kind shares

- **Missing is absent.** A missing value is no field at all; `0` and `false` are values, and YAML has no null.
- **Statuses.** The words `done`, `partial`, `failed`, `skipped`, `excused` and `na` are valid as the positional value of every tracker, whatever its kind; what each counts as is the engine's. `partial` may stand with a value of the kind.
- **`?`** in place of a positional value is a value nobody could score: it counts as an entry and is left out of every value.
- **`colors`**, on `scale` and `choice`, maps a label or an option to a colour, named as [tracker.md](tracker.md#colours) says.

### choice

- **Option words** are a lowercase letter or a digit, then up to 31 lowercase letters, digits and `_ + . / -`, with no `..`, which writes a range: `7a+`, `5.11b/c`, `10` and `1a` are options. An option that YAML would read as a number is quoted there (`"10"`), and every option compares as text, or by its position when `ordered`.
- A word outside `options` is `option_unknown`, unless the choice is `open`: then any option word is valid, and words seen only in data are known to the index, never written into the definition.
- `retired_options` maps an option to the date from which a new value of it is `field_retired`; `former_options` maps an option to the old words it replaced, read with `option_via_former_name`.
- `writes`, the text a use writes for an option, belongs to a template's choice param ([template.md](template.md#params)); a definition's field that holds it is `field_type`.

- **Lifecycles.** `state_of` names a `link` field at the same level, and makes the choice the lifecycle of the item or entry that link names; `terminal` lists the options that end a run. Each linked item's current state and its runs are derived from entries, so item files never change as entries are written, and a formula reads the state as `<link>.state`. `state_of` naming anything but a link field of its level, `terminal` without `state_of`, or a terminal word outside `options` is `field_type`.

### count

A `count` without `unit` holds plain whole numbers: in a formula it multiplies, divides and compares as a dimensionless number, so `reps * weight` is a mass and `lengths * pool` a length. A `count` with a unit holds quantities of that count unit ([units.md](units.md#the-registry)).

### scale

A label of the scale is accepted in place of its number and reported as `scale_label_used`, whose safe fix writes the number. A negative `min` makes a two-sided scale.

### quantity

- A quantity with `dimension: dimensionless` and no `unit` is a plain decimal: a bare number, or one with `%`, `permille` or `ppm`.
- **Clip marks.** `<40` and `>600` are values clipped at a bound: comparisons on the side the clip guarantees hold, the other side is unknown, and the value is left out of means.
- **Rates** are [units.md](units.md#currencies-and-rates)'s. A quantity's subfields are `.rate` and `.entered`, the number and unit as written.
- **A named quantity on a line** is a bare number in its field's unit (`dose=15`), or its written form quoted (`dose="15 g"`, `price="18.50 CHF @1.0710"`), because a space outside quotes ends the field ([entries.md](entries.md#the-line)). A quoted value is read by its kind's written form ([Kinds](#kinds)). Unquoted, the unit after the space is a word left over (`entry_value_unparsed`), and a unit glued to its number (`dose=15g`) is `value_unit_glued`; the fix of either writes the quoted form.

### time, range and datetime

- **A time field is an instant.** As a named or row field it resolves to the instant of its clock nearest the entry's span, searched from 12 hours before its start to 12 hours after its end, a tie going to the earlier; on an entry without a time, to that clock on the entry's logical day after its rollover. With `from_midday`, times sort from 12:00 to 11:59.
- **A range of times** resolves its start as a time field does and its end to the first instant after the start, so `23:58..00:41` crosses midnight.
- **A range of times or datetimes is never the positional value**, because a line reads a bare `a..b` as its own time: `value_kind_reserved_for_when`. A session tracker's span is that value already.

### position

A position is a reading of a counter that only grows within a run: pages, an odometer, a meter, episodes.

- **Readings.** `a..b` is a reading from `a` to `b`; `..b` starts from the previous reading's end in the same run (`position_from_inferred`); a single number is a reading whose start is the previous end.
- **Runs.** `run_by` names a link field: each linked item has its own runs. A reading below the previous one is handled by `backwards`: `clamp` (the default) counts no change, `new_run` starts a run whose first reading counts from 0, and `allow` counts the change as it is.
- **Levels** such as `[{prefix: S, digits: 2}, {prefix: E, digits: 2}]` make readings like `S01E03`, compared level by level. A change in an upper level counts from the first step of the last level again.
- **`of`** is a path or expression giving the total, such as a linked item's length.

### link

`to` is a collection's name, a list of them, `tracker`, `tracker:<name>`, `entry` or `entry:<name>`; a list may mix them. A link resolves as [identity.md](identity.md#references) says among the files of its targets; a file of another kind is `link_target_wrong`. An entry link names a tracker and an entry ID.

### list

`of` is any field spec but `list` and `map`. A single value where a list is declared reads as a list of one. More members than `max_items` (default and ceiling in [limits.json](limits.json)) is `list_too_long`.

### file

The path names a file under `attachments/`; a managed write copies a given file to `attachments/<year>/` and writes its path. A path that names nothing is `file_missing`, and the entry still counts. `accept` lists the extensions allowed; `max_bytes` defaults to 20,000,000.

### map

- **Keys** of a stored map are a lowercase letter, then lowercase letters, digits and `_`, 64 characters at most; points address keys in paths. `keys` is `open`, a list, or `$set`; a key outside a list or set is classified in two tiers against it ([conventions.md](conventions.md#the-closed-schema-in-two-tiers)). A key in `key_aliases` reads as its key with `key_via_alias`.
- **Values** are checked against `value`, of kind `quantity`, `count`, `duration`, `scale`, `check` or `text`.
- **A key's unit** is `units.<key>`; else, with `unit_suffix: true`, the unit its suffix after the last `_` names: a unit ID, an alias, or a unique case-insensitive match (`part_g`, `total_ml`). No such unit, or more than one, is `unit_suffix_unknown`.
- More keys than `map_keys` is `map_too_large`.

## Subfields

Composite values expose subfields to paths and formulas. The index derives them; they are never written.

| Kind | Subfields |
|---|---|
| `quantity` | `.rate`, `.entered` |
| `range` | `.low`, `.high`, `.mid`, `.span`; of times or datetimes also `.start`, `.end`, `.dur` |
| `position` | `.from`, `.to`, `.delta`, `.of`, `.share` (`.to / .of`), `.run` |
| `geo` | `.lat`, `.lon`, `.radius` |
| `file` | `.name`, `.ext` |
| `link` | Every field and computed field of the linked item, `.slug`, `.title`, and `.state` ([expressions.md](expressions.md#names-in-scope)) |
| `map` | `.<key>` |
| The entry | `entry.when`, `.start`, `.end`, `.dur`, `.date` (its logical date), `.by`, `.tags`, `.recorded` (when it was first written, from its ID), `.updated` (its last managed edit, else `.recorded`) |
