# The registry

`registry.md` at the root of the data folder, with `type: registry`, holds the definitions every file shares: units, conversions, option sets and defines. It belongs to the person like any other file, carries no identity, and is the only one of its kind. Its shape is [registry.schema.json](registry.schema.json); its body is free Markdown and is never parsed.

## Keys

- **`units`** are the global scope of units, after an item's and a file's and before [units.json](units.json) ([units.md](units.md#scopes)). The registry only adds units: one whose ID or alias is a unit of `units.json`, or reads as a prefixed one, is `unit_builtin_redefined` and is left out.
- **`convert`** declares conversions that hold everywhere, after every more specific place ([units.md](units.md#conversions)).
- **`option_sets`** are lists any tracker or collection takes as `options: $<name>`. A file's own set of the same name is used in that file, with `option_set_shadowed`.
- **`define`** names expressions visible to every file, after the file's own and before the standard pack's ([expressions.md](expressions.md#defines)).

Each key is written and checked as in a tracker definition ([tracker.md](tracker.md#keys)), with the same limits; what is left out is the one unit, set or define.

## Writers

The person and agents edit it by hand or with `registry_update`. Using a template merges the template's `registry` into it: an entry the registry lacks is added, one it holds with the same definition is left as it is, and one it holds with another definition is kept, which the use reports ([template.md](template.md#using-a-template)).

## The standard define pack

The [standard pack](defines/standard.md) ships inside Unicord, read-only, as a file of the same type: its `name` is `standard`, its `version` increases with each release that changes it, and its `successors` map a define's name to the define that replaces it. It is never part of a data folder; the shape of its frontmatter is `$defs/pack`. Calling a define that has a successor is `define_deprecated` ([expressions.md](expressions.md#defines)).
