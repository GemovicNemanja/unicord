# Tracker definitions

A tracker definition, `trackers/<name>.md` with `type: tracker`, declares what its entries hold and mean: their fields and rows, what is computed from them, how they are judged and how they are logged. Nothing in Unicord knows what a tracker is about; every surface reads it through the keys below. The frontmatter's shape is [tracker.schema.json](tracker.schema.json), whose `$defs` also give the field spec, the child spec, formulas, actions, rules and the judgement keys their one shape. The body is free Markdown saying what counts and how to log, and is never parsed.

## Keys

| Group | Keys | Meaning stated in |
|---|---|---|
| Identity and display | `id`, `name`, `former_names`, `title`, `icon`, `color`, `group`, `archived`, `created`, `template`, `continues`, `why`, `order` | [identity.md](identity.md) and below |
| Schema | `value`, `fields`, `children`, `computed`, `metrics`, `formula`, `define`, `option_sets`, `units`, `convert`, `timing`, `exclusive`, `cardinality`, `entry_tags`, `valid`, `log` | Below, [fields.md](fields.md), [rows.md](rows.md), [expressions.md](expressions.md), [units.md](units.md) |
| Roles | `primary`, `polarity`, `stock_flow`, `aggregate`, `combine`, `partition_by` | Below |
| Day and periods | `day`, `log_period`, `week_start`, `year_start` | Below |
| Judgement | `goals`, `schedule`, `streak`, `consistency`, `records`, `excusable`, `effects`, `rules`, `alerts` | [judgement.md](judgement.md) |
| Logging surfaces | `actions`, `quick_log`, `widget_controls`, `reminders` | [actions.md](actions.md) |
| Behaviour | `review`, `sensitivity`, `sync`, `view`, `sources`, `plan` | Below |
| Housekeeping | `revision`, `changes` | [evolution.md](evolution.md) |

- **Closed in two tiers.** A key the schema does not name at its place is classified as [conventions.md](conventions.md#the-closed-schema-in-two-tiers) says, against the keys allowed there and the names [reserved.json](reserved.json) reserves there.
- **The smallest unit.** A value that breaks its key's schema is `field_type`. What is left out is the smallest unit holding it: the key at the top level, the field inside `fields`, the child inside `children`, the goal inside `goals` and the version inside a goal, the version inside `schedule`, the item inside `actions`, `rules` and `records`. The rest of the definition is read.
- **Limits** of [limits.json](limits.json) count in the order the file writes things, a child's contents where the child is written; each item past a limit is reported at its own place and left out, and the ones before it are read.
- **`formula`** on a tracker with `log: false` is read as `metrics: {value: {formula: <it>}}`; inside it a bare name no scope resolves falls back to a tracker's name, so the older derived form keeps reading.
- **Housekeeping keys.** `archived` is `true` or the date the tracker was archived; `template` names the template the tracker was made from and nothing else, so editing either never changes the other; `continues` is the `id` of the tracker this one carries on from; `created` is the logical date the definition was written.

## Schema keys

- **`value`** is the positional field: written on an entry line without a name. Without it entries have no positional value.
- **`fields`** are named entry fields. **`children`** declare rows ([rows.md](rows.md)); **`computed`** and **`metrics`** formulas ([expressions.md](expressions.md)).
- **`option_sets`** name option lists of this file; `options: $name` takes the file's set, else `registry.md`'s. A name neither holds leaves the field out with `field_type`.
- **`timing`** is `point` (the default) or `session`, whose entries are spans and may run as timers. A closed span on a point tracker is read as its start with a `dur`, and an open one is left out ([entries.md](entries.md#time)). **`exclusive`**, on a session tracker only (elsewhere `field_type`), is `true` or a group word: starting a session ends the running one of the tracker, or of every tracker with the same word, at the same instant. Hand-written lines that overlap there are kept with `session_overlap`.
- **`cardinality`** bounds entries per partition per day, week, month or year; past it is `cardinality_exceeded`, and the entries still count.
- **`entry_tags`** declares tag groups, whether undeclared tags are allowed (`open`), and the bounds of a tag's `:n` intensity.
- **`valid`** is a predicate each entry satisfies; it is a `refuse` rule ([judgement.md](judgement.md#rules)).
- **`log: false`** makes a tracker that only computes from others. A log folder for it is `log_not_allowed`.
- **Universal fields** any entry may carry without declaring them: `dur` (a duration, for an entry without both clocks), `pause` (paused spans of a session) and `att` (attachment paths). Their written forms are [entries.md](entries.md#what-the-parts-hold)'s. As a path, `dur` reads the entry's duration: its span less its pauses, or its `dur`.

## Roles

Every surface reads a tracker through its roles. A role a file does not write takes the default below.

| Role | Key | Default |
|---|---|---|
| Headline value | `primary` (a path) | `value`; else the first entry field, then computed field, of kind `quantity`, `count`, `duration` or `scale`; else the entry count |
| Direction | `polarity` | `build`; `limit` means lower is better and `neutral` neither |
| Stock or flow | `stock_flow` | `stock` when the primary's reducer is `last` or `first`, else `flow`; never read from a unit |
| Reducer | `aggregate` (a reducer for the primary, or paths mapped to reducers or pipelines) | The primary kind's default ([fields.md](fields.md#kinds)), `last` for a stock |
| Partitions | `partition_by` (a path) | None: one series |
| Stock across partitions | `combine` | `sum_of_lasts` for a stock, `none` for a flow |

- **A map primary** names one of its keys (`totals.energy`); a whole map is `field_type`, because a map is a group of series.
- **A stock summed over time** is `aggregate_stock_sum`, and the stock's default reducer applies.
- **Partitions.** `partition_by` names a link, choice or text path; each of its values is one series, judged on its own. An entry without the value belongs to the partition `(none)` with `partition_missing`. How partitions combine and what a per-partition formula sees is the engine's.
- **Empty days.** `day.empty` is `missing` or `zero`; a file that writes neither takes the engine's default (`spec/engine`, defaults).

## Day and periods

- **`day.rollover`** (`"HH:MM"`) is when this tracker's logical day starts, beating the setting `time.day_starts_at`. **`day.attribute_to`** files a session under the day of its `start` (the default) or its `end`, or with `split` spreads its additive values over the days it touches. **`day.completeness: true`** allows the day marks `complete` and `incomplete`.
- **`log_period`** is `month` (the default) or `year`, the span of one log file; a change applies from the next period ([log.md](log.md#periods)).
- **`week_start`** (`mon` to `sun`) beats `time.week_starts_on` for this tracker's weeks; **`year_start`** (`"MM-DD"`) starts its years and the quarters counted from them. Goals and panels may set their own. Neither changes `weekday` or `year` in formulas.

## Behaviour

- **`review`**: whose new entries are written pending: `none`, `agents`, `imports` or `all`. It combines with the setting `agents.review`, and the stricter wins.
- **`sensitivity`**: `sensitive` keeps the tracker's values out of widgets, notifications and agents without the grant; a field may carry its own. **`sync: false`** keeps the tracker's files on this Mac. Loosening either is a protected change (`spec/store`, protected values).
- **`sources`**: writer patterns, best first: a `by=` writer, or a prefix ending in `:` (`import:`). A list applies to every path; a map ranks per path, and a path it does not name keeps every source.
- **`plan: true`**: entries dated after today are expected, so no warning is raised for them.
- **`view`**: the default chart, period, tile, display unit and trend line, which presentation reads and judging never does.

## Colours

`color`, and each value of a field's `colors`, names one of ten hue families: `sky`, `blue`, `indigo`, `violet`, `pink`, `fuchsia`, `teal`, `cyan`, `green` and `lime` ([tracker.schema.json](tracker.schema.json), `$defs/hue`). Templates, the app and agents write only these.

A reader also accepts five retired names and reads each as one family. A retired name reports no diagnostic: the file keeps it as written, and nothing rewrites it.

| Retired name | Read as |
|---|---|
| `red` | `pink` |
| `orange` | `fuchsia` |
| `yellow` | `lime` |
| `purple` | `violet` |
| `gray` | `blue` |

`green`, `teal` and `blue` are both earlier names and families, and each reads as the family of its name. A colour is presentation, so changing one never changes what the tracker means ([evolution.md](evolution.md#changes)).

## Binding a line to the schema

How an entry line splits into parts is [entries.md](entries.md#the-line)'s. What each part binds to is this tracker's schema:

1. **Value words** bind to `value` by its kind's written form ([fields.md](fields.md#kinds)). Words left over are `entry_value_unparsed`, whose offered fix moves them into the note; when they follow a quantity field's value and read as a unit, it quotes them with that number instead (`dose=15 g` becomes `dose="15 g"`, [fields.md](fields.md#quantity)).
2. **A bare link** `[[slug]]` binds to the link field marked `positional: true`; else to the only entry-level link field; else to the one whose `to` holds the slug's file. Still more than one is `link_field_ambiguous`.
3. **`name=value`** binds to a declared field, then a universal field, then a metadata token. A dotted name addresses a map key. An undeclared name is classified in two tiers against the fields: `field_unknown` within distance 2, else `field_unknown_newer`.
4. **A former name** binds to the field that lists it, with `field_via_former_name`. When `value` is gone and a field lists `value` in `former_names`, positional words bind to that field.
