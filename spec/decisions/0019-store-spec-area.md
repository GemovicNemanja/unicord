# 0019 — Specify local files and the managed write in their own spec area

**Status:** Accepted
**Date:** 2026-12-17
**Supersedes:** —
**Superseded by:** —

## Context

Besides the data folder, Unicord keeps files of its own on this Mac: the data-folder pointer, the device file, the folder lock, the journal, the index, the last-confirmed copy of protected values, requests, the per-call MCP log, backups and, in the App Group, widget snapshots (records 0002, 0016). The managed write's steps and failures (record 0003), the retry rule, trash, backups and cloud-folder coordination (record 0015) are behaviour several processes must agree on, and code on these paths destroys or rewrites data.

The technical brief's spec areas had no home for any of this. The alternatives were:

- **Put it in `spec/format`.** The format describes the person's files, is published as the format's reference and is gated as Format; mixing in this Mac's private state would blur what a reader of the folder must understand and what only Unicord does.
- **Leave it to code and the plan.** The failures below the MCP envelope (a crash between rename and journal, lock timeouts, full disks, a vanished folder) would then be decided ad hoc in each process.
- **A separate area, `spec/store`**, gated with the code it governs.

## Decision

- **`spec/store`** is a spec area of its own, listed in the areas table of `spec/README.md` and formalizing `PLAN.md` §2.3, §2.4 and §11. It is gated under Data-destroying.
- **What it holds:** the local paths and what each file holds; the managed write's steps and its one retry on `write_overtaken`; the failures below the MCP envelope, each with its error code in `spec/mcp`'s error registry (a crash between the rename and the journal, with the journal intent line before the rename and the recovery at the next start; how long a writer waits for the lock and the error when it gives up; disk full, permission denied and other I/O failures, with whether they are retryable; a journal append that fails after the rename; a corrupt index, detected and rebuilt; a data folder that is missing, moved or on an unplugged disk, at launch or while the app runs); the journal's schema; the widget snapshot schema, with each action's one-tap check; backup and trash rules; `confirmed.json`; cloud-folder coordination; device identity and folder bootstrap, including what the CLI does when no data folder or device file exists.
- **Every local file carries a version**: the journal, the index, `confirmed.json`, requests, widget snapshots, `data-folder.json` and `device.json`. The spec says what a reader does with a newer version or after a downgrade: rebuild, refuse or ignore.
- **Crash points** are listed in Keel's crash-point registry convention, so tests can inject a crash at each one.
- **Schemas first**, with valid and invalid samples, as every area's are (`spec/README.md`).

## Consequences

- **Buys:** the processes that write (the app, every CLI and MCP process) agree on one written contract; each failure has a code and a test before the code that handles it exists; the person's format stays free of Unicord's private state.
- **Costs:** another gated area for the owner to review; local-file versions are one more thing to keep compatible across updates and downgrades.
- **Forecloses:** local file shapes defined only in code.
- **Plan and spec changes:** none. The `store` row of the areas table already exists; the area's README and contracts arrive with the pull request that writes them.
