# 0015 — Coordinate writes through the system only in cloud-synced folders

**Status:** Proposed
**Date:** 2026-12-17
**Supersedes:** —
**Superseded by:** —

## Context

The data folder may live anywhere, including iCloud Drive or a Dropbox folder. v1 supports one Mac writing a folder; a sync tool may still upload, download and evict files while Unicord writes. A plain lock and `rename` (record 0003) tells a File Provider nothing, so the provider may create conflict copies or report a replaced file as deleted and recreated on another Mac; and a file the provider evicted has no data on disk where Unicord expects bytes.

The alternatives were:

- **Plain lock-and-rename everywhere**, warning that cloud folders are unsupported for writing.
- **Apple's file coordination everywhere**: `NSFileCoordinator` around reads and writes, and `FileManager`'s `replaceItemAt` in place of `rename`. Correct for File Providers, but slower, and needless on a plain local folder.
- **Coordination only where a File Provider manages the folder.**

The owner's storage decision of 2026-12-16 chose the third, and made the spike below required: there is no fallback that keeps that choice.

## Decision

- **Detect the folder's kind.** When the data folder is in iCloud Drive or another File Provider location, the managed write coordinates its reads and writes with `NSFileCoordinator` and replaces files with `replaceItemAt`. Everywhere else it is plain lock-and-rename (`PLAN.md` §2.4).
- **Evicted files** are reported as `data_folder_unavailable`, never read as empty.
- **One writer.** In a cloud-synced folder the app shows "Only one Mac should write this folder." Several Macs writing one folder is the multi-device work of a later version (`PLAN.md` §11.6).
- **The contract** for both paths, the detection and the eviction rule is specified in `spec/store` (record 0019).

**What this waits for.** The `cloud-folders` spike runs 1,000 managed writes through file coordination and `replaceItemAt` in an iCloud Drive folder and in a Dropbox folder, and passes with zero conflict copies and no "deleted then created" events seen on a second Mac; dataless files are reported as `data_folder_unavailable`; plain folders keep lock and rename. On a pass this record's status becomes Accepted. A failure has no fallback that keeps the owner's choice: the owner chooses between plain lock-and-rename in cloud folders with the one-Mac warning, and refusing to write cloud folders, and the spike's record supersedes this one.

## Consequences

- **Buys:** people who keep their files in iCloud Drive or Dropbox can use them without conflict copies, as far as the spike shows; local folders keep the simpler, faster path.
- **Costs:** two write paths in `UnicordStore`, each tested; detection of the folder's kind is one more thing that can be wrong; the coordinated path is slower; the spike needs a second Mac to watch for sync events.
- **Forecloses:** concurrent writing from several Macs in v1.
- **Plan and spec changes:** none while the spike passes. On failure, `PLAN.md` §11.5, `spec/store` and the cloud-folder ticket change with the owner's choice.
