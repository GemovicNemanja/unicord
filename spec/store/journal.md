# The journal

The journal records every change to a data folder: who made it, with what, and the full text before and after, so any change inverts without a model of it (`PLAN.md` §7.7, §11.1). It is local and private, one per data folder.

## Files and lines

- **Files.** `journal/<folder-key>/<yyyy-mm>.jsonl` in the local folder, one file per calendar month of the lines' `at` in UTC.
- **Lines.** UTF-8 JSON Lines: one JSON object per line, each ending in LF, each validating against [journal.schema.json](journal.schema.json). A line is a **change** or a **marker**.
- **Appending.** Only under the lock, each line in one `write` call, never rewritten or reordered.
- **A torn line.** A last line without its LF was cut off by a crash. The next appender first writes an LF, so the fragment stays an invalid line. Readers skip every line that is not valid JSON or fails the schema; such a line never satisfies a retry key and is never undone.

## Changes

A change line records one change to one file: one entry of a log, one whole other file, or one file moved. Its members are described in the schema; this section states what the schema cannot.

- **`before` and `after`.** For a log, the entry's whole text, its line and its row block joined by LF, with no final LF. For every other file (definitions, collections, items, templates, the registry, dashboards, the settings file, device files), the whole file. `null` where nothing exists: `before` of a creation, `after` of a removal. A file that moves records no text: both are `null`, and the file's revision is the same before and after.
- **`path` and `to`.** Paths relative to the data folder, with `/` between names. `to` is the new path of a file that moves (a `move`, a `trash`, or a `restore` from the trash) and `null` otherwise.
- **`file_sha_before` and `file_sha_after`.** The file's revision before and after the change ([write.md](write.md#the-steps)), `null` where the file does not exist. Every change line of one managed write carries the same pair.
- **`by`, `client` and `device`.** `by` is the format's writer vocabulary, as written into the entry's `by=` (the person's surface, an agent's client name, `hand`). `client` is the agent's client name and version, `<name>/<version>`, and `null` for the person. `device` is the slug of the device that wrote the line.
- **`batch`.** Every write is a batch: the changes of one call, one tap or one adoption share a batch ULID, and undo works by batch. Observed hand edits noticed together share one too.
- **`undoes`.** The `op` of the change an undo inverts; `null` otherwise. A redo is an undo of the undo.
- **`request` and `requested_by`.** When the person allows a request ([protected.md](protected.md#requests)), the changes that apply it name the request and the agent that asked; `null` otherwise.
- **`key`.** The retry key of the call that made the change, kept here and never in a file ([Retry keys](#retry-keys)).

| `action` | The change |
|---|---|
| `create` | An entry or a file is created |
| `edit` | An entry or a file changes, timers started, paused, resumed and stopped included |
| `delete` | An entry becomes a tombstone |
| `restore` | A tombstone becomes live again, or a trashed file comes back |
| `confirm`, `reject` | A pending entry is confirmed, or rejected into a tombstone |
| `move` | An entry moves to another day or period, or a file moves to or from `local.nosync/` |
| `trash` | A file moves into `.unicord/trash/` ([retention.md](retention.md#trash)) |
| `purge` | An entry's struck content is replaced with the purged form |
| `adopt` | Hand-written lines get their identifiers and provenance (`PLAN.md` §11.2) |
| `external` | A hand edit the watcher observed; it was not made by a managed write |

**Purging keeps no text.** A `purge` line holds `before: null` and the purged form as `after`. Earlier lines of the same entry keep the text they recorded until retention removes their month.

## Intents

Every change line but `external` is an **intent**: a managed write appends it, and `fsync`s the journal, before it replaces the file (step 7 of [write.md](write.md#the-steps)). After the replace it appends a marker that names the intents' `op`s: `done` when the change landed, `void` when it did not. An intent with neither marker is **unsettled**. A reader counts a change as made only once it is `done`; an `external` line counts as soon as it is written.

Because writers hold the lock from the intent to the marker, a folder has at most one write's intents unsettled at a time, and they are the last change lines of its newest journal file.

## Recovery

Every process that takes the lock for a data folder settles that folder's unsettled intents before anything else, and the app does so at launch. For each unsettled intent:

- **A change to a file.** When the target's revision equals `file_sha_after`, it is `done`; when it equals `file_sha_before`, it is `void`. When it equals neither, someone changed the file after the crash: for a log, the change is `done` when the entry's current text equals `after`, and `void` otherwise; for any other file it is `void`. The watcher then journals the difference between the file and the last settled state as `external`, so the crash never attributes a writer's change to `hand`, and never attributes a hand edit to a writer.
- **A move.** Moves roll forward: recovery makes each move whose source still exists and whose destination does not, then marks every move of the batch `done`. A move it cannot make, because both paths exist, is `void` and appears as a problem with both paths.
- **The high-water mark** is raised to every entry identifier in the settled intents ([local.md](local.md#device-identity)).

Recovery appends one marker per decision, so a crash during recovery leaves intents that the next recovery settles the same way.

## Retry keys

A call's retry key is looked up among the `done` change lines of the folder's journal whose `at` is within the last 30 days, after recovery. The same key with the same content returns the earlier result and writes nothing; with different content it is `key_reused` (`PLAN.md` §8.5). A `void` intent never matches, so a retry after a crash before the rename writes the change. The index may hold the same keys for speed; the journal decides.

## Retention

The app removes a month's file once the newest `at` it can hold is more than `history.keep_days` days old, whole files only, and nothing else in the journal. The CLI and `unicord mcp` never remove journal files. A batch whose lines are gone can no longer be undone; the files keep every entry. Lowering `history.keep_days` is a protected change (`PLAN.md` §7.6).

When a second device writes the folder, the journal moves into the data folder with the multi-device machinery the format reserves; this version has no such path.
