# 0016 — Keep the journal on this Mac

**Status:** Accepted
**Date:** 2026-12-17
**Supersedes:** —
**Superseded by:** —

## Context

Every managed write, every adopted hand edit and every undo is recorded in a journal, which undo reads to invert a batch and the app reads to show who changed what (`PLAN.md` §7.7, §11.1). Each journal line holds the full line text before and after the change, so the journal carries a copy of the person's data, sensitive trackers included.

The alternatives were:

- **In the data folder**, beside the files it describes. It would travel with the folder and sync with it, but a synced journal is a hot file every writer appends to, which invites the conflicts the layout avoids (record 0004), and it would copy entries' text, sensitive ones included, to wherever the folder syncs.
- **Git history** in the data folder, committed automatically. Readable with common tools, but it imposes git on the person's folder, cannot express Unicord's batches and retry keys, and git auto-commit is planned for a later version (`PLAN.md` §11.4).
- **On this Mac**, private and unsynced, beside the other local state (record 0002).

The owner's storage decision of 2026-12-16 chose a local journal that moves into the data folder when a second device appears.

## Decision

- **Location.** `journal/<folder-key>/<yyyy-mm>.jsonl` under `~/Library/Application Support/dev.unicord.app/`: JSON Lines, one file per month per data folder, never in the data folder and never synced.
- **Content.** One line per change, with the change's operation, time, writer, client and its version, device, batch, action, tracker, entry, retry key, path, the full text before and after, the file's sha256 before and after, the batch it undoes, and a note. Definition, dashboard and settings changes are journaled whole. The exact schema, its version and the crash-recovery intent line are `spec/store`'s (record 0019).
- **Retry keys** live in the journal and the index for 30 days, never in the data folder's files.
- **Retention.** `history.keep_days`, 400 days by default, is a protected key: shortening it waits for the person (record 0006).
- **Hand edits** detected by the watcher are journaled as `by=hand`.
- **Loss is survivable.** Losing the journal loses undo history and the change trail, never an entry or a definition (record 0002).
- **When a second device appears,** the journal moves into the data folder; that move belongs to the multi-device work and is specified then.
- **Gate.** Journal code is under the Data-destroying gate.

## Consequences

- **Buys:** undo of any batch without a model of the change; a full change trail that no sync tool can corrupt or spread; sensitive text stays on the Mac that wrote it.
- **Costs:** undo history does not follow the folder to another Mac or survive a reinstall that clears Application Support; the journal grows with every change until retention trims it, and trimming is itself a data-destroying path.
- **Forecloses:** syncing the journal in v1, and git as the history mechanism in v1.
- **Plan and spec changes:** none.
