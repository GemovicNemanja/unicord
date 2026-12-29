# Widget snapshots

Widgets and controls draw from precomputed snapshots and never read the data folder or the index (`PLAN.md` §9.12, §9.13). A snapshot is one JSON file in the App Group container `group.dev.unicord.app`, under `snapshots/`, whose shape is [widget-snapshot.schema.json](widget-snapshot.schema.json). A process with `UNICORD_LOCAL` set writes them under that folder's `snapshots/` instead, so tests and development builds never touch the App Group ([local.md](local.md#the-local-folder)).

## Files

| File | `kind` | Holds |
|---|---|---|
| `snapshots/tracker-<id>.json` | `tracker` | One tracker: its headline, chart series, narration and actions |
| `snapshots/dashboard-<id>.json` | `dashboard` | One dashboard's panels that are marked for widgets |
| `snapshots/today.json` | `today` | Up to four rows of the menu's Today, one action each |
| `snapshots/catalogue.json` | `catalogue` | What a widget or control can be configured with: trackers with their actions, and dashboards |

`<id>` is the tracker's or dashboard's `id`, and each snapshot's `id` member is its file name without `.json`. Snapshots describe the app's current data folder only.

## Writing

- **Only the app** writes snapshots, by atomic replace; the CLI is not in the App Group and never touches them. The app rewrites the snapshots a change affects, every snapshot at launch and at rollover, and every snapshot as `unavailable` when the data folder becomes unavailable ([write.md](write.md#while-the-data-folder-is-unavailable)). How often widgets reload is `PLAN.md` §9.12's.
- **Size.** Each snapshot is 32 KiB or less. A writer whose snapshot would be larger leaves out its series, then its narration; one that still does not fit is written as `unavailable`.
- **Text is precomputed.** Every string the widget shows is in the snapshot, localized by the app: the widget does no arithmetic beyond scaling a series to its height.
- **A tracker that is gone** is written as `missing`, so a configured widget says so instead of showing old values.

## States

| `state` | What the widget shows | Controls |
|---|---|---|
| `ready` | The snapshot's content | Each action whose one-tap check passed, while the snapshot is fresh |
| `hidden` | That the tracker is hidden because it is sensitive | None |
| `missing` | That the tracker or dashboard no longer exists | None |
| `unavailable` | That Unicord has nothing to show, and to open it | None |

A snapshot is **fresh** while the clock is before both its `stale_after` and its `next_rollover`. After `stale_after` the widget shows "As of" and the snapshot's time and no controls. After `next_rollover` it shows the snapshot's `after_rollover` text, such as "Nothing logged yet", never a zero, and no controls until the app writes the new day's snapshot. A snapshot of a newer version than the widget's is drawn as `unavailable`.

## Actions and the one-tap check

Each action in a snapshot names a tracker action by its stable `id` (`PLAN.md` §4.7) and carries the result of the one-tap check, computed when the snapshot is written with the same checks a managed write of that action's entry runs: `one_tap: true`, or `false` with the `reason` the format's one-tap rule gives. A widget or control offers an action as a one-tap button only in a fresh `ready` snapshot with `one_tap: true`; otherwise a tap opens the quick-log panel. A control configured with an action `id` the snapshot no longer lists shows "Action removed · Choose another" and never falls back to another action.

`control` says how the action is drawn: a `button`, a `toggle` with `on` true when the action's entry exists today, or a `timer` with `on` true and `since` its start while its session runs. After a tap, the app writes `undo` with the batch and the time until which Undo is offered (`quick_log.undo_seconds`).

## Sensitive trackers

Nothing computed from a sensitive source reaches a snapshot (`PLAN.md` §7.4). A sensitive tracker's snapshot is `hidden`, unless the tracker's `widget_controls` is `data_free`: then it is `ready` in `data_free` mode, holding only the tracker's `id` and its actions with the labels the person wrote. Every action there is drawn as a `button`, with no `on` or `since`, because whether an entry exists today or a session runs is data. A dashboard panel or a Today row that reads a sensitive source is left out. The catalogue lists a sensitive tracker only with `data_free` controls, by its `id` and action labels.
