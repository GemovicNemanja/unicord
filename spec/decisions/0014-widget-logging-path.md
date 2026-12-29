# 0014 — Log from widgets through an App Intent in the app process

**Status:** Proposed
**Date:** 2026-12-17
**Supersedes:** —
**Superseded by:** —

## Context

The owner's widgets decision of 2026-12-16 lets widgets log, not only display: buttons for presets on quantity and count trackers, check-off, starting and stopping sessions, and a Today row in medium widgets, each writing `by=widget`. Trackers whose kind needs input open the quick-log panel instead. Sensitive and stale widgets show no controls. The owner's surfaces decision of the same day adds Control Center and menu bar controls on the same logging path.

The widget extension is sandboxed and reads only the App Group container, which holds widget snapshots only (record 0002). Every write must still go through the managed write, with its lock, validation and journal (record 0003), and a tap must show in the file, the menu and the widget within 1 s (`PLAN.md` §12.3).

The alternatives were:

- **The App Intent runs in the app process.** A button runs `LogActionIntent(tracker, action)`; the system launches or reaches the app, which writes through the managed write like any other writer.
- **An App Group outbox.** The extension writes a request file into the group container and the app applies it later: no write from the extension, but a second queue, delayed entries while the app is not running, and more state in the group container.

## Decision

- **Widget buttons run `LogActionIntent(tracker, action)` in the app process.** The app writes the entry through the managed write as `by=widget`, journals it, refreshes the widget snapshots and the menu, and reloads the widget. A tap while the app is not running launches the app process to run the intent.
- **The extension stays read-only.** It draws from the widget snapshots in the App Group and never writes the data folder.
- **Undo** on the widget removes the entry's batch (`PLAN.md` §7.7).
- **Stale snapshots show no controls**, so a tap never acts on an outdated view. A sensitive tracker shows no data and no controls, except the data-free button the person may opt into (`PLAN.md` §7.4).
- **Controls** in Control Center and the menu bar run the same intent with `by=control`; whether they need their own extension and identifier is the `controls` spike's question.
- **The fallback** is an App Group outbox, taken only if the spike below fails.

**What this waits for.** The `widget-logging` spike proves, on a notarized build, that the app and the widget read widget snapshots from the App Group with no prompt; that reloads coalesce and each snapshot stays within 32 KiB; and that a widget button runs `LogActionIntent` in the app process, writes `by=widget` both while the app runs and after it was quit, and shows in the menu and the widget within 1 s, with Undo removing the batch and a stale snapshot showing no controls. On a pass this record's status becomes Accepted; otherwise the spike's record supersedes it with the outbox.

## Consequences

- **Buys:** one write path for every surface; no queue to drain, order or deduplicate; the widget's entry is validated, journaled and undoable like any other.
- **Costs:** a tap may launch the app, which must reach a writable state quickly enough to meet the 1 s budget; widget reloads are rationed by the system, so the app budgets them (`PLAN.md` §12.3).
- **Forecloses:** writes from the extension process.
- **Plan and spec changes:** none while the spike passes. On fallback, `PLAN.md` §2.3 and §2.7, `spec/store` and the widget tickets change in the spike's pull request.
