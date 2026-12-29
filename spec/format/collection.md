# Collections and items

A collection, `library/<name>.md` with `type: collection`, declares the fields of a set of things entries link to. Each thing is an item, `library/<collection>/<name>.md` with `type: library`, holding its values. No collection is built in: a person, an agent or a template writes each one. The shapes are [collection.schema.json](collection.schema.json) and [item.schema.json](item.schema.json). The body of either is free Markdown and is never parsed.

## The collection

| Group | Keys | Meaning stated in |
|---|---|---|
| Identity and display | `id`, `name`, `former_names`, `title`, `icon`, `color`, `archived`, `template`, `item_title` | [identity.md](identity.md), [tracker.md](tracker.md#keys) and below |
| Schema | `fields`, `children`, `computed`, `define`, `option_sets`, `units`, `convert` | [fields.md](fields.md), [rows.md](rows.md), [expressions.md](expressions.md), [units.md](units.md) |
| Behaviour | `item_units`, `sensitivity` | Below |
| Housekeeping | `revision`, `changes` | [evolution.md](evolution.md) |

- **The same grammar as a tracker.** Each key of the table that a tracker also takes is written, checked and limited as [tracker.md](tracker.md#keys) says, with the same smallest unit left out. A collection has no positional value, roles, day keys, judgement or logging surfaces: those belong to the trackers that link it.
- **`fields`** are the items' fields. A field may not take a name an item reserves ([fields.md](fields.md#field-names)). **`children`** are rows each item may hold, and **`computed`** formulas over the item's own values and rows, recomputed from its current values whenever they are read and never written into the item.
- **`item_title`** is the singular name of one item in pickers and the gallery; without it, the `title`.
- **`item_units: true`** lets each item declare `units` and `convert` that hold for it alone ([units.md](units.md#scopes)).
- **`sensitivity: sensitive`** is a floor: every item, and every entry that links one, is sensitive whatever it says itself.

## Items

The item keys of [item.schema.json](item.schema.json) are the same for every item; every other key is a field of its collection, written in its kind's YAML form ([fields.md](fields.md#kinds)). A reader checks an item's keys against both, in this order.

1. **The collection.** `collection` is a reference to a collection ([identity.md](identity.md#references)); an item whose collection does not resolve is left out. Its folder is the name of that collection; another folder is `item_collection_mismatch`, and the item is read under the collection its `collection` names.
2. **The keys.** A key that is neither an item key nor a field is classified in two tiers ([conventions.md](conventions.md#the-closed-schema-in-two-tiers)), except that one the second tier would ignore is `item_field_undeclared`: it is ignored all the same, and its hint is to add the field to the collection (`collection_update`), so a value an agent found is not lost.
3. **The values.** Each field's value is checked against its field spec. A value that fails is left out and the item is kept; a `required` field without a value is `field_missing`, which leaves out the item. Rows are checked as [rows.md](rows.md#validation) says, each row on its own.

- **`title`** is the item's display name; without it, the `name`.
- **`parent`** names another item, of any collection, so items form a hierarchy that paths and groupings follow (`group_by: <link>.parent`). A `parent` that does not resolve is left out. Items whose parents lead back to one of them are each `parent_cycle`, and their `parent` keys are left out.
- **`units` and `convert`** are allowed only when the collection sets `item_units: true`; otherwise each is `item_units_not_allowed` and left out. A quantity field beside a link to the item reads them ([units.md](units.md#scopes)).
- **`revision`** starts at 1 and is raised by the writer when a value a snapshot copies changes, so an entry records which values it copied ([expressions.md](expressions.md#snapshots)).
- **`was`** lists earlier values of fields that a started goal, schedule or record reads, each `{until: <date>, <field>: <value>}`. A day reads each field from the first entry of `was` after it, by `until`, that holds the field, else from the item. Managed writes append to it when such a value changes; a backdated change, or a hand edit without its `was` entry, is a protected change (`PLAN.md` §7.6).
- **`source` and `conf`** say where the item's values came from and how sure the writer is, in the forms of the tokens `src` and `conf` ([provenance.md](provenance.md#tokens)). **`sensitivity`** raises the item above its collection's floor. **`archived`** is `true` or the date the item was archived; an archived item still resolves.
- **Lifecycles and snapshots.** An item's state and runs are derived from the entries that link it, so an item file never changes as entries are written ([fields.md](fields.md#choice)); a field with a `snapshot` copies item values into an entry when it is written ([expressions.md](expressions.md#snapshots)).
