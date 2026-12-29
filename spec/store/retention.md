# Trash, Keep on this Mac and backups

These paths move or remove files the person has, so each states what it may remove and nothing else (`PLAN.md` §11.3, §11.4). Every move here is journaled and rolls forward after a crash ([journal.md](journal.md#recovery)).

## Trash

- **Where.** Deleting a tracker or a dashboard moves its files to `.unicord/trash/<date>/<batch>/`, keeping their paths relative to the data folder: a tracker's definition and its whole log folder, or a dashboard's file. `<date>` is the day of the deletion, `YYYY-MM-DD` in the Mac's time zone; `<batch>` is the deletion's batch ULID, so two deletions never collide. Trash is outside what the watcher scans, so a trashed tracker leaves the index.
- **How.** One batch: one `trash` change line per file moved, then the moves, logs first and the definition last.
- **Undo.** Within 30 days, undoing the batch moves every file back. It is refused whole with `undo_conflict` when a file now stands at any original path.
- **Retention.** The app removes a batch's folder once its batch ULID's time is more than 30 days old, then any date folder left empty. It first renames the batch folder to `.unicord/trash/.removing-<batch>`, then deletes that, so an interrupted removal never leaves a batch that looks restorable; a leftover `.removing-` folder is deleted at the next run. The 30 days are a constant.
- **Emptying early** is a protected change the person makes in the app; no tool or command does it. It removes every batch folder as retention does.
- The app removes nothing else under `.unicord/trash/`.

## Keep on this Mac

Keeping a tracker on this Mac moves its definition and log folder from `trackers/` to `local.nosync/trackers/`, keeping their names, and sets `sync: false` in the definition, as one batch: a `move` change line for each file and an `edit` line for `sync: false` at the definition's new path; the log folder is renamed first, then the definition is renamed to its new path, and only then is `sync: false` written by a managed write there, so no moment holds two definitions with one `id`. Moving it back reverses the steps and is a protected change (`PLAN.md` §7.6). Undo moves it back the way it came, refused with `undo_conflict` when a file stands in the way.

## Backups

- **When.** Once a day, while `backups.daily_snapshots` is true, at launch and at each rollover, the app makes a backup when the current data folder has none for today's date in the Mac's time zone.
- **How.** `/usr/bin/ditto -c -k --sequesterRsrc --keepParent <data folder> <partial>`, writing to `Backups/<folder-key>/<yyyy-mm-dd>.zip.partial`, then renaming it to `<yyyy-mm-dd>.zip`. It takes no lock: every data file is replaced by rename, so each file in the archive is whole. A leftover `.partial` file is removed at the next backup run and never counts as a backup.
- **Restore** is the person's: a backup is a plain zip they open. Unicord never copies a backup over a live folder.

### Retention

After each new backup, the app keeps, among the folder's backups:

1. the newest `backups.keep_daily` of them;
2. the newest backup of each of the newest `backups.keep_weekly` ISO 8601 weeks that hold one;
3. the newest backup of each of the newest `backups.keep_monthly` calendar months that hold one;

and removes the other `<yyyy-mm-dd>.zip` files of that folder. It removes nothing else in `Backups/`, never runs while `backups.daily_snapshots` is false, and never removes the backup it just made. Lowering a `backups.*` key is a protected change, so retention never shrinks without the person. The cases in `fixtures/backup-retention.json` fix the arithmetic.
