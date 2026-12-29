# Changing a schema

People and agents change a tracker's schema whenever they like: add a field, rename one, retire one. Old lines keep their meaning without being rewritten. This page says how each change is written so that holds; which changes a person must allow is `PLAN.md` §7.6's one list.

## Changes

| Change | How it is written | Old lines |
|---|---|---|
| Add a field, at any level | A new key, with an optional `from`: the first logical date the field is expected | Lack it. Coverage and `required` count only entries on or after `from` |
| Rename a field or a child | The new name, with the old one in `former_names` | Read through the old name, with `field_via_former_name` |
| Rename an option or a map key | `former_options` on the choice; `key_aliases` on the map | Read with `option_via_former_name` or `key_via_alias` |
| Positional value to a named field | `former_names: [value]` on the field, and no `value` | Their value words bind to the field |
| Entry field to a row field | `moved_from: <entry field>` on the child | The old entry field reads as one row of the child |
| Retire a field or an option | `retired: <date>` on the field; `retired_options` on the choice | Still read and counted; a new value dated after it is `field_retired` |
| Remove a field | Only when no live line holds it; a managed write refuses otherwise (`fields_in_use`, `spec/mcp`) | — |
| Widen | `count` to a `quantity` of the same unit; more options; wider bounds; a single value to a `list` of its kind; `choice` to `multiple`; more link targets | Stay valid |
| Narrow | Smaller bounds or `required: true`: a managed write checks existing lines and refuses unless `required` gets a `from` that exempts them | Unchanged |
| Change `unit` or `default` | Always dated: the writer appends `{until: <date>, unit: <old>, default: <old>}` to the field's `was` | Lines dated before `until` read bare numbers in the old unit and take the old default |
| Change a kind otherwise | Refused (`kind_change_refused`, `spec/mcp`): a new field, or a tracker that `continues` this one | Unchanged |
| Change presentation | `primary`, `actions`, `quick_log`, labels, colours, `view`: edited in place | Not a change of meaning |

- **References elsewhere** follow a rename: a path in another tracker's formula, a dashboard, a define or a template that names a former name resolves, with `path_via_former_name`, whose safe fix writes the current name.
- **`was`** lists the earlier unit and default of a field, each until a date. A line is read with the entry of `was` whose `until` is the first after its logical date, else with the field's own.
- **Splitting and merging trackers** are reserved operations ([reserved.json](reserved.json)).

## Revision and digest

- **The digest** is computed over a definition's meaning-bearing keys, with their defaults filled in: `value`, `fields`, `children`, `computed`, `metrics`, `define`, `units`, `option_sets`, `aggregate`, `stock_flow`, `combine`, `polarity`, `partition_by`, `day`, `timing`, `cardinality`, `entry_tags`, `effects`, `records`, `sources`, `goals`, `schedule`, `rules`, `week_start`, `year_start` and `exclusive`. Every other key is presentation or housekeeping.
- **When the digest changes**, the writer raises `revision` by one and appends `{revision, date, note}` to `changes`. A file whose digest changed without both, as after a hand edit, is `definition_meaning_changed`, whose offered fix writes them.

## Former names

- **Never reused.** A name in `former_names` or `former_options`, or a key in `key_aliases`, is never given to another field, child, option or key at the same place (`name_conflict`), so an old line never becomes ambiguous.
- **Removed tracker keys never return:** `role`, `subject`, `per_entry_subject`, `extra_fields`, `extra_set_fields`, `extra_item_fields`, and inside `value` `shape`, `builtins` and `slots`. A later version gives none of them a meaning. `value` is a field spec, so its `snapshot` is the field spec's.
