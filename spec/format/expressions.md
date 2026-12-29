# Expressions

One expression language serves every formula and predicate a file holds: computed fields and metrics, `valid`, a rule's `when`, `where` filters, goal targets written `"= …"`, schedule parameters and predicates, snapshot scales, and the `{…}` holes of a rule's `say` and a label. How values are computed, missing values and the number model included, is the engine's (`spec/engine`, evaluation); this page says what a file may write and how it is checked.

## Where formulas live

| Level | Key | Evaluated |
|---|---|---|
| Row | `children.<child>.computed.<name>` | Once per row |
| Entry | `computed.<name>` | Once per entry |
| Item | `computed.<name>` in a collection | Once per item, from its current values |
| Day | `metrics.<name>` with `level: day` | Once per logical day |
| Period | `metrics.<name>`, the default level | Once per bucket asked for |
| Now | `metrics.<name>` with `level: now` | As of the current instant |

- **A formula** is a string, or a map whose `formula` is the string and whose other keys are `$defs/computed` or `$defs/metric` of [tracker.schema.json](tracker.schema.json): `unit` (the result's unit, checked against what the formula gives), `precision`, `display`, `label`, `help`, `aggregate`, and on a metric `level`, `period` (the bucket a `now` metric reads; the lifetime when absent) and `rollup`.
- **`rollup`**, on a partitioned tracker, makes the value over every partition: `recompute` over all partitions' entries, a reducer over the partitions' results, or `none`. Without it a metric is `recompute`, except that one reading its partition's bound name takes `sum` for a number, `any` for a boolean and `none` otherwise, reported as `rollup_defaulted`.
- **Values computed are never written** into a log. They live in the index and in results, and every surface reads them like stored fields.
- **`now()` and `bucket_open()`** are refused in row, entry and item formulas, which are evaluated once per revision and would go stale: `now_not_allowed`.

## Grammar

```ebnf
expr     = or ;
or       = and , { " or " , and } ;
and      = not , { " and " , not } ;
not      = [ "not " ] , cmp ;
cmp      = add , [ cmpop , add ] ;
cmpop    = "==" | "!=" | "<" | "<=" | ">" | ">=" | " in " | " contains " ;
add      = mul , { ( " + " | " - " ) , mul } ;                 (* binary + and - take a space each side *)
mul      = unary , { ( "*" | "/" ) , unary } ;
unary    = [ "-" ] , pow ;                                     (* -2 ^ 2 is -4 *)
pow      = postfix , [ "^" , unary ] ;                         (* right-associative *)
postfix  = primary , { "." , name | "[" , expr , "]" } ;       (* a path step, or a filter *)
primary  = quantity | number | string | "true" | "false" | "null" | list | map
         | call | name | tracker | "(" , expr , ")" ;
tracker  = "@" , ( slug | "self" ) , [ "[" , ( "all" | "for: " , expr ) , "]" ] ;
quantity = number , " " , unit ;                               (* 7 d, 1.6 g/kg *)
number   = digit , { digit } , [ "." , digit , { digit } ] ;
string   = "'" , { char - "'" | "''" } , "'" ;
list     = "[" , [ expr , { ", " , expr } ] , "]" ;
map      = "{" , [ key , ": " , expr , { ", " , key , ": " , expr } ] , "}" ;
call     = name , "(" , [ arg , { ", " , arg } ] , ")" ;
arg      = expr | name , ": " , expr ;                         (* a keyword argument *)
name     = lower , { lower | digit | "_" } ;
```

- **Spaces** are as the grammar writes them, and any run of spaces counts as one. Binary `+` and `-` need a space on each side, because a slug holds hyphens; `a-b` is `formula_invalid`.
- **Words.** `and`, `or`, `not`, `in`, `contains`, `true`, `false` and `null` are never names. A field so named is read as `entry.<name>` or `parent.<name>`.
- **Quantities.** After a number and one space, the unit is the longest run of characters without a space that reads as a unit expression ([units.md](units.md#unit-expressions)) resolving in scope: `1.6 g/kg * x` is `(1.6 g/kg) * x`, `2 m` two metres, `2 * m` two times a field `m`. A duration is a quantity of time: `90 min`, `4 h`, `7 d`; the compact forms `1h30m` belong to entry lines and YAML values. After a number and a space, `in` is the membership operator when a `[`, a name or `@` follows, and the inch otherwise; guidance writes the inch `inch`.
- **Strings** take single quotes, a quote inside doubled. In a file a formula is one double-quoted YAML string, so nothing else is escaped.
- **Filters.** `[pred]` after a collection keeps its elements where `pred`, written over `it` and the element's own names, is true. After a map or a single value it is `formula_filter_target`. `.name` after a collection projects it: `sets.reps` is the collection of the rows' `reps`.
- **Trackers.** `@slug` is another tracker; `@self` is this one. Brackets right after it choose a partition, `@slug[all]` or `@slug[for: expr]`; anything else there is `tsel_invalid`, whose fix filters `entries(@slug)[pred]` instead.
- **Map literals** have stored-map keys ([fields.md](fields.md#map)) reachable with `.key`; a key written twice is `formula_invalid`. Maps with other keys come from `group`, `map_with` and `map_where`, and `pick(m, key)` reads any key.
- **Holes.** In a rule's `say`, a schedule label and a `format` pattern, `{expr}` is evaluated and shown by the display rules ([units.md](units.md#display)); `{{` writes a brace.

## Names in scope

A bare name resolves, in order, in the context where the formula is evaluated:

| Context | Names |
|---|---|
| Row | The row's fields and computed fields, and its own children's rows by child name; `parent.` is the containing row, `entry.` the entry, `<link>.` a linked item |
| Entry | `value`, the entry's fields and computed fields, universal fields, and its rows by child name; `entry.` and `self.` name the entry |
| Item | The item's fields, computed fields and children |
| Day and period metric | This tracker's paths and metrics as series, each day or bucket seeing the value its reducer gives |
| Per partition | Also the `partition_by` field's name, bound to the partition's value or linked item even where it has no entry; `null` in the value over every partition |
| Element expression | The element's own names first: an entry's fields, a row's fields, an item's fields, a day's paths; over rows, `parent.` is the element's containing row; `it` is the element itself, and `it.date`, `it.when`, `it.recorded`, `it.dur` and `it.slug` reach what has no bare name |

- **Then** a define, then a function: a name followed by `(` is a call, resolved among the defines in scope, then [functions.json](functions.json). A name [reserved.json](reserved.json) reserves for a formula is `function_reserved`; any other name nothing resolves is `formula_invalid`.
- **Lexical scope.** Inside a filter, `sort`'s `by`, a reducer's expression, `group`, `map_where`, `map_with`, `scan` and `next_date`, every name of the enclosing formula stays visible; the bound names shadow outer ones and the innermost binding wins. The bound names are `it`; `k` and `v` in `map_where`; `x` and `y` in `map_with`; `acc` and `x` in `scan`; `d`, and at a slot `t`, in schedule predicates.
- **Shadowing.** A define with the name of a field of its file is `name_shadowed`, reported on the define: a bare name means the field and a call the define. A link's `.state` when the linked collection declares a field `state` is `name_shadowed` too, and the field wins.
- **Collections as arguments.** An argument naming a collection, as in `lookup`, is a quoted slug, `'reference-table'`, or a bare name in which `_` stands for `-`, since a slug never holds `_`.
- **Links.** `<link>.<field>` reads a linked item's field or computed field, and `<link>.state` its lifecycle state. An entry link is stored and resolved; reading through it in a formula is reserved.

## Calls

- **Arguments.** A call takes the positional and keyword arguments its signature in [functions.json](functions.json) lists; any other is `formula_invalid`. `|` in a signature separates forms, `[ ]` marks an optional part.
- **Reducers** take a path (`sum(sets.reps)`), a collection, a collection and an expression per element (`sum(sets[reps > 0], weight * reps)`), or a window: `r(x, n)` and `r(x, days: n)` over the last `n` days, `entries: n` over the last `n` entries, `within: <duration>` over the entries in that span before the evaluation instant. Over maps they work per key.
- **`min` and `max`** with two or more positional arguments are element-wise, even over a series; the windowed reducer takes `days:`. A series and an integer literal as positional arguments read element-wise with `minmax_positional`.
- **Positions** in collections are 1-based (`slice`, `position()`); `index` of an ordered choice is the one 0-based position.
- **Engine-state reads** take `@self` or another tracker, bound to the same partition as `@slug` is.

## Result kinds

- A formula gives a number or quantity, a duration, a boolean, a date, a datetime, a text, or a map of these. The kind is inferred; the branches of `if` and `case` agree in kind, `null` fitting any, else `formula_kind_mismatch`.
- A result that is not a number aggregates with `last`, a boolean with `any`, unless the formula says otherwise. A tile shows it as text; `table` charts it, and `strip` a boolean; any other chart is `chart_kind_mismatch`.
- A result whose `unit` is `%` is shown as a percentage of a plain ratio, so a formula never multiplies by 100 itself: one that does is `formula_percent_doubled`.

## Defines

`define` names expressions with parameters, in a tracker, a collection, a template or `registry.md`: `"pct(part, whole)": "if(whole > 0, part / whole, null)"`.

- **Pure.** A body uses its parameters, literals, functions and other defines in scope. A parameter may be a value or a collection, never an expression to evaluate per element. A body that names a tracker or a collection is `define_reads_data`: an `@` tracker, `entries`, `items`, `lookup` with a written collection, or another call [functions.json](functions.json) marks `readsData`. Data reaches a define only through its parameters.
- **Names.** A define never takes a function's name or one reserved for a formula (`define_reserved_name`). Defines call each other without a loop (`define_cycle`). A file holds at most `defines_per_file`.
- **Scope.** A file's own defines, then `registry.md`'s, then the [standard pack](defines/standard.md)'s. A file's define with a name from a wider scope replaces it in that file, with `define_shadowed`. A collection's defines are also in scope for its items' computed fields and in a tracker's formulas that read its items.
- **Measured, never expanded.** Each define's size is measured once, bottom-up, and counts toward a formula's `formula_nodes` as its expanded size; a define is compiled once and shared.
- **A standard define with a successor** is `define_deprecated` where a formula calls it; its body never changes.

## Snapshots

A field with `snapshot: {from, field, scale}` is filled at write time from a linked item, so editing the item later never changes what was written.

- **`from`** is a link field in the same row or entry. **`field`** is the item path copied, `fields` several paths copied into a map, and `field: all` every numeric field into a map. **`scale`** multiplies every number copied; it gives a plain number, else `snapshot_scale_unit`.
- **When.** A managed write that sets the link and leaves the field absent fills it and writes the item's revision beside it. A value the writer gives wins.
- **By hand**, a row with the link set and no value is `snapshot_missing`, whose safe fix copies the item as it is now.
- **Live reads.** A formula that reads a linked item's field directly (`<link>.<field>`) follows the item as it is now: `computed_reads_live_item`. Item values a goal, schedule or record reads resolve as of the judged day, from the item's dated values ([collection.md](collection.md#items)).
- `snapshot.expr` is reserved.

## Static checks and bounds

The language is total: no input or output, no clock but the injected one, no randomness, no loops and no recursion. A problem found when the definition is read leaves out the formula, which is `null` where it is read; a problem met while evaluating gives `null` with a reason, never a crash or a guessed zero. Text from entries is never evaluated.

- **Units.** Adding, subtracting and comparing need one dimension, `*` and `/` compose units, and a result converts to its declared `unit` within its dimension: else `formula_unit_mismatch` ([units.md](units.md)). A field of several dimensions passes when one of them fits; a value whose dimension does not fit gives `null` with a reason.
- **One dependency graph per entry.** An entry's computed fields, its rows' at every level and the item values they read are evaluated in dependency order; a loop is `formula_cycle`. `prev()` may read a field's own earlier values, since that reads an earlier entry. `next()` reads stored fields, their subfields and computed fields that call neither `prev()` nor `next()`, else `formula_cycle`. A formula never reads the state of a goal, schedule or streak that reads it.
- **Size.** A formula's size is its nodes: each literal, name, tracker, operator, path step, filter, call, list and map counts one, and a keyword argument its value. A define call counts its body's size with each parameter counted as its argument's size. A formula is at most `formula_nodes`, and a metric that reads no other tracker's metric is at depth 1, one that reads one is one deeper, at most `metric_depth`: else `formula_too_complex`. A series window is at most `series_window_days`.
- **Work.** One `sort` orders at most `sort_elements`, and is refused past it, never cut short; other collection operators stream within `rows_visited`. `dates()` holds at most `dates_per_range`; `next_date` searches at most `search_days_max`. An entry or row formula sees the last `history_entries` entries and `history_days` days of history, and says so with `history_truncated`. A projection reaches `days_ahead` past today. All are in [limits.json](limits.json).
- **Sensitivity** follows every source a formula reads, inside filters, sort keys, group keys, `scan` steps and predicates included (`PLAN.md` §7.4).
