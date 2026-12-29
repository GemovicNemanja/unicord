# The managed write

Every change to a file in the data folder by the app, the CLI or `unicord mcp` is a managed write (`PLAN.md` §2.4). Hand edits are expected, observed and journaled by the watcher, never prevented ([journal.md](journal.md#changes)).

## The steps

One managed write replaces one file. A batch that changes several files runs one managed write per file, in order, under one hold of the lock.

1. **Lock.** Take `locks/folder.lock` ([The lock](#the-lock)), then settle the folder's journal if a crash left it unsettled ([journal.md](journal.md#recovery)).
2. **Read.** Read the target's bytes, or nothing when it does not exist, and `stat` it. Its file revision is `sha256:` and the lowercase hexadecimal SHA-256 of the bytes.
3. **Check.** A call that carries `expected_revision` fails with `revision_conflict` when it differs from the file revision; an entry edit fails with `entry_changed` when the entry's text differs from the expected one. A log file whose device is not this Mac is never a target.
4. **Transform.** Parse the bytes and apply the change, minting identifiers as [local.md](local.md#device-identity) says.
5. **Validate.** Serialize the result and validate it with every check the format defines. A result with an error diagnostic fails with `validation_failed` and changes nothing.
6. **Re-stat.** `stat` the target again. If its size, modification time, inode or existence changed since step 2, the write is overtaken ([The retry rule](#the-retry-rule)).
7. **Replace.** Append the change's intent lines to the journal and `fsync` it ([journal.md](journal.md#intents)); write a temporary file beside the target, `fsync` it, rename it over the target and `fsync` the folder, through `KeelFiles`.
8. **Commit.** Append the marker that settles the intents as done.
9. **Publish.** Reconcile the index for the target, then `notify_post("dev.unicord.app.changed")`. Read the target again: if its bytes are not the ones written, an outside writer replaced it after the rename, and the watcher journals that change as theirs.
10. **Unlock.**

A write ends when step 7's rename returns. A failure in steps 8 and 9 never fails the write: the intent already records the change, recovery commits it, and the index is reconciled at the next read.

## The lock

- **One lock per Mac.** `locks/folder.lock` is taken with `flock(LOCK_EX)` by every Unicord process before it writes a data folder, `device.json`, the journal, `confirmed.json` or a request, and before it removes an index file. It serializes Unicord's own writers; editors, sync tools and git do not take it.
- **How long a writer waits.** At most 5 seconds. A writer that does not get the lock by then fails with `folder_busy`, changing nothing. The kernel releases the lock when its holder exits or crashes, so no lock outlives its process.
- **No nesting.** A process holds the lock for one batch at a time and takes no other lock while holding it.

## The retry rule

A write overtaken at step 6 keeps the lock and starts again at step 2, once, with the same change; it has appended nothing to the journal yet. The retry runs step 3 again, so a call with an expected revision fails with `revision_conflict` when the file's revision changed, and an append lands after the other writer's change. A second overtaking fails with `write_overtaken`, changing nothing.

What the lock and the re-stat do not cover: an outside writer that writes the target in place, without its own rename, between step 6 and the rename in step 7 loses its bytes. The window is the time between a `stat` and a `rename`, and editors that save by renaming are not exposed to it.

## Failures

Each failure the store reports maps to one error code. The MCP error registry holds every code's message, `retryable` and details; the codes below that the plan does not list (`folder_busy`, `storage_failed`) join it with the MCP surface.

| Failure | Code | `retryable` | What changed |
|---|---|---|---|
| The lock was not free within 5 seconds | `folder_busy` | true | Nothing |
| The target changed between steps 2 and 6, twice | `write_overtaken` | true | Nothing |
| A stale `expected_revision` | `revision_conflict` | false | Nothing |
| The data folder is missing, moved, unmounted, unreadable through its pointer, not a data folder, dataless in a cloud folder, or written by a device this Mac cannot be | `data_folder_unavailable`, with the reason of [local.md](local.md#resolution) | false | Nothing |
| Disk full, a quota reached, permission denied, a read-only volume, or another I/O error, up to and including the rename in step 7, in the data folder or the local folder | `storage_failed`, with `reason` `no_space`, `permission_denied`, `read_only` or `io` and the path | false | Nothing; the intent, if appended, is voided |
| A local file of a newer version stands in the way ([local.md](local.md#versions)) | `version_unsupported` | false | Nothing |
| The commit marker or the index reconcile fails after the rename | None: the write succeeded | | The change; recovery commits it |
| The process dies between the intent and the commit marker | None: no answer reaches the caller | | Settled by recovery; a retry with the same key finds the change when it landed ([journal.md](journal.md#recovery)) |
| The index file is corrupt | `index_rebuilding`, with `retry_after_ms`, while it is rebuilt | true | Nothing in the data folder |

**A corrupt index** is one whose SQLite calls return `SQLITE_CORRUPT` or `SQLITE_NOTADB`, or that fails `PRAGMA quick_check` when the app launches. The process that finds it removes the index file with its write-ahead log and shared-memory files, under the lock, and builds it again from the files; data calls answer `index_rebuilding` until it is whole. Nothing authoritative is lost.

## Cloud folders

Apple's file coordination is used only for a cloud folder: a data folder for which `NSURLIsUbiquitousItemKey` is true, or for which `+[NSFileProviderManager getIdentifierForUserVisibleFileAtURL:completionHandler:]` returns a domain identifier. Each process decides once, when it resolves the folder; the app decides again at each full sweep.

- **Writes.** Steps 2 to 7 run inside one coordinated write of the target, `NSFileCoordinator` with `NSFileCoordinatorWritingForReplacing`, and step 7 replaces the target from the temporary file with `-[NSFileManager replaceItemAtURL:withItemAtURL:backupItemName:options:resultingItemURL:error:]` instead of a rename. The lock, the intent and the commit stay as above.
- **Reads.** A file whose `NSURLUbiquitousItemDownloadingStatusKey` is `NSURLUbiquitousItemDownloadingStatusNotDownloaded` is read through a coordinated read, which asks the provider for it. A file that has not arrived within 10 seconds fails the call that needs it with `data_folder_unavailable` (`evicted`), naming the path. A dataless file is never read as empty and never replaced by an earlier copy.
- **One Mac writes.** The app says "Only one Mac should write this folder." while the folder is a cloud folder (`PLAN.md` §11.5).
- **Elsewhere**, a managed write is the lock and the rename above, with no coordination.

The coordinated path ships only once its spike shows coordinated writes leave no conflict copies (`PLAN.md` §13.6). If it fails, its decision record changes this section.

## While the data folder is unavailable

The app checks the folder at launch, when the watcher reports that the folder itself was removed or renamed, at each 30-second sweep and when a volume mounts.

- **Moved.** When the path is missing and the bookmark in `data-folder.json` resolves to an existing data folder ([local.md](local.md#resolution)), the app follows it: it rewrites `data-folder.json` with the new path and a fresh bookmark, moves the folder's local history to the new key ([local.md](local.md#the-folder-key)) and says where the folder went. The CLI never follows a bookmark; it reports `missing`.
- **Otherwise unavailable.** The menu shows that the data folder was not found, with its path and the choices to locate it or choose another, and no numbers, totals or cached values. Every widget snapshot is rewritten as `unavailable`, so no control offers a write ([widgets.md](widgets.md)). Pending reminders are removed. Writes from the app fail as above.
- **Back.** When the folder is back at its path, the app runs a full sweep, rewrites the widget snapshots and schedules reminders again.
