# Actions

An action is one of a tracker's one-tap writes, declared under `actions`. The menu, widgets, controls, Shortcuts and the quick-log panel offer the same actions, and an action that needs input opens the panel prefilled, never a guess. Its shape is `$defs/action` in [tracker.schema.json](tracker.schema.json); a tracker declares at most `actions_per_tracker` ([limits.json](limits.json)).

## Keys

| Key | Meaning |
|---|---|
| `id` | A slug unique in the tracker and never reused. Surfaces store the tracker's `id` with it, so reordering or relabelling never makes a configured button write something else; a removed action is shown as removed, never replaced by another. A writer that creates an action without one mints it |
| `label` | The button's text; widgets and controls show at most 16 characters of it |
| `value`, `fields`, `children`, `tags`, `note` | The parts of the entry the action writes, in the written forms of [fields.md](fields.md); parts it leaves out take their defaults or the clock |
| `for` | A partition value, or a list of them: one entry per value |
| `entries` | Up to `entries_per_action` entries written as one batch with one undo, each made of the keys above |
| `repeat` | Copy the last entry, or the last matching `where`, or with `for` the partition's last, without its ID, time, provenance or note. `scale` and `text` fields are left out unless `keep` lists them; `except` leaves out more; with `resnapshot` (the default) snapshots are filled from the item as it is now. `repeat: last` is `{last: true}` |
| `start` | `true` starts a session timer; `{max: <duration>}` stops it after that long; `{switch: true}` also ends the running session of this tracker, or of its `exclusive` group, at the same instant |
| `toggle` | A second tap on the same day deletes the entry this action wrote that day |
| `pending` | The entry is written pending |

- `start` needs `timing: session`, and `toggle` an action that writes one `check` or one option of a `choice` with `multiple`; elsewhere either is `field_type`.

## The one-tap rule

An action logs in one tap only if the entry it writes passes every check a managed write makes: every `required` field at every level has a value, from the action, a default, `repeat` or the clock; each value is valid; row bounds and `valid` predicates hold; and `cardinality` leaves room for it. The rule is checked when the action is read, reporting `action_not_one_tap` with the reason, and again whenever widget snapshots are built, which carry the result (`spec/store`, widgets). An action that fails it opens the quick-log panel prefilled.

## Derived actions

A tracker that declares no `actions` gets actions derived from its roles and schema, in the first row that applies:

| Tracker | Derived actions | Their ids |
|---|---|---|
| `timing: session` | Start, and Stop while one runs | `start`, `stop` |
| Partitioned | For each due value, else each of the two most recently used: repeat that value's last entry | `repeat-<value>` |
| A schedule with `at` slots | One check per due slot, repeating the last entry | `slot-<HHMM>` |
| An interval schedule (`after_last`) | Repeat the last entry | `repeat` |
| Primary `check` | A toggle of `done` | `done` |
| Primary `count` | `+1`, and each of the first two `presets` | `plus-one`, `preset-1`, `preset-2` |
| Primary `quantity` or `duration` with `presets` | One per preset | `preset-<n>` |
| Primary `time` | Now | `now` |
| Primary `choice` with `multiple` and at most 6 options | One toggle per option | `toggle-<option>` |
| No value and no required field | Log now | `log-now` |
| Anything else | None: logging opens the quick-log panel | |

Every derived action follows the one-tap rule; one that fails it opens the panel instead of writing. A derived id holds the partition value, option or preset position it stands for, so a surface's button keeps its meaning while the schema keeps the reason the action exists.

## Related keys

- **`quick_log`** lists the paths the quick-log panel shows first, in order; every other field follows.
- **`widget_controls`** is `normal` (the default), `data_free` or `none`: whether the tracker's actions appear on widgets and controls, and with `data_free` only under a label the person writes, showing no value, name or history. A sensitive tracker's default is `none`, and turning `data_free` on is a protected change (`PLAN.md` §7.4, §7.6).
- **`reminders`** holds `ignore_quiet_hours` only: whether this tracker's reminders may arrive within quiet hours. When reminders fire is the schedule's and the settings'.
