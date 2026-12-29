# Rows

An entry may hold rows: a list of things inside one entry, each a small record of its own. A tracker declares any number of named children, each one kind of row, and a row may hold rows of its own. How rows are written under an entry line is [entries.md](entries.md#rows)'s; this page says what they mean.

## The child spec

A child's shape is `$defs/child1` to `child3` in [tracker.schema.json](tracker.schema.json): one per level, so the third level below the entry has no `children`. Deeper children are `schema_too_deep` and left out.

| Key | Meaning |
|---|---|
| `label` | The display name; the child's name when absent |
| `fields` | The row's fields, of any kind but `tags` ([fields.md](fields.md)) |
| `children` | Rows inside each row |
| `computed` | Formulas evaluated once per row ([expressions.md](expressions.md)) |
| `min_rows`, `max_rows` | Bounds on the rows of one parent list: per entry for a child of the entry, per parent row below it. Defaults 0 and `rows_default`; `max_rows` at most `rows_max` ([limits.json](limits.json)). `max_rows: 1` makes a group of fields |
| `valid`, `rules` | A predicate each row satisfies, and rules evaluated per row ([judgement.md](judgement.md#rules)) |
| `ordered` | Whether row order means something; default `true`. With `false`, `unicord fmt` may sort rows by their first field |
| `aggregate` | Reducers for paths inside the child ([Aggregation](#aggregation)) |
| `former_names`, `moved_from` | Changes over time ([evolution.md](evolution.md)) |

A child has no designated link: a row links to as many things as it has `link` fields. A level counts toward `fields_per_level` and the tracker toward `fields_per_tracker`, computed fields included.

## Validation

Each row is checked on its own and a problem leaves out the smallest unit:

- **Keys.** Each key of a row is a field of its child, a unit key, a child of its child, or a row provenance key; any other is classified in two tiers ([conventions.md](conventions.md#the-closed-schema-in-two-tiers)). A child name the tracker does not declare is classified the same way, at the entry.
- **Values** are checked against their field specs; `required` fields are present from their `from` date. A failing `valid` is `row_invalid`. Each leaves out the row; the entry and its other rows count.
- **Bounds.** More rows than `max_rows` in one parent list is `block_too_large`, and fewer than `min_rows` is `field_missing` on the child; either leaves out the list.
- **Managed writes refuse** what a hand edit is reported for: a write that would produce any of these diagnostics, or fail a `valid`, writes nothing.

## Unit keys

A `quantity` or `duration` field with `unit_keys: true` may be written under a unit of its dimension instead of its name: `{kg: 92.5}`, `{s: 45}`. A unit key resolves to the one unit-keyed field of that unit's dimension in the row, so a row may hold several unit-keyed fields of different dimensions. Two keys resolving to one field are `field_unit_conflict`; a unit key that resolves to no field is classified as an unknown key. Unit keys match unit IDs exactly, or their aliases with `unit_alias`.

## Row provenance

Every row may carry `src`, `conf` and `rev` with the meanings of the metadata tokens ([provenance.md](provenance.md)), and `estimated`, a list of the row's field paths whose values are guesses. Estimated values count as present for coverage, and narration says how many are estimated.

## Aggregation

A value inside rows travels up four levels: rows, entry, day, period. A reducer at the lowest level rolls up through the others by its roll-up, which the engine states with coverage and weighting (`spec/engine`, aggregation).

- **A reducer** is one of the reducer names of [functions.json](functions.json), `min` and `max` included; an `aggregate` maps a path to a reducer or to a pipeline.
- **A pipeline** names a reducer per level, `{entry: mean, day: mean, period: mean}`, and optionally `weight`: `entry` (each entry counts once), `day` (each day counts once, the default at the period level) or a path or expression each value is weighted by. Rows inside an entry weigh one each unless a path is given. `weight` applies to `mean`, `weighted_mean`, `share`, `sd` and `var`, and is ignored by the others.
- **A computed field's `aggregate`** reduces it across rows, entries, days and periods, never across partitions; that is a metric's `rollup` ([expressions.md](expressions.md#where-formulas-live)).

## Paths, filters and grouping

- **A path** names a value anywhere in a tracker: `value`, a field, a row field through its children (`sets.reps`), a map key, a linked item's field, a subfield, a computed field. Every key that takes a field takes a path: `primary`, `aggregate`, `partition_by`, `quick_log`, a goal's `field`, a record's `of` and `group_by`, `sources`, and a panel's `field` and `group_by`.
- **`where`** is a predicate ([expressions.md](expressions.md)), evaluated at the deepest level it mentions; it narrows everything below that level. Under an entry-level measure, a row predicate keeps the entries where any row matches; `all(rows, pred)` asks for every row. The map form `where: {path: value}` reads as equality with `where_map_form`, whose safe fix writes the predicate.
- **`group_by`** takes a path, `{path, weight}` with a weight expression (`weight: value` weighs by a map's value), or `{expr}`. A list fans out to its members and a map to its keys; results that fan out carry `multi: true`, so a stack never claims its groups add up to the total. Groups beyond `groups_per_result` are cut, and the result says so.
