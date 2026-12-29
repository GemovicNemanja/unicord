# 0004 — Lay out the data folder by tracker, period and device

**Status:** Accepted
**Date:** 2026-12-17
**Supersedes:** —
**Superseded by:** —

## Context

The data folder is the only truth (record 0002), so its layout decides how cheaply the index reconciles a change, how readable a tracker's history is, whether Obsidian's links work, and whether a second device can ever write without a migration.

Three layouts were judged against each other during planning:

- **Per-day files**, one note per logical day holding every tracker's entries. The best "what did I do today" view and the most natural in Obsidian, but every chart, import and history query reads every day of the range, and every device writes the same hot file.
- **Event records**, append-only create, update and delete records in per-device files, with state as a fold. The safest for sync and audit, but unreadable without a tool and impractical to edit by hand.
- **Per-tracker logs**, one folder per tracker and one file per period. The best for agents, queries and incremental reconcile; per-day reading and sync safety can be added on top.

The per-tracker log won and took the other two's strengths where they were cheap: device-suffixed files for sync, day headings for reading. An earlier draft named the logs `log/<tracker>/<yyyy-mm>.md` and added a device suffix only once sync was turned on; that would have renamed every file when a second device arrived.

## Decision

- **The tree** is `PLAN.md` §3.2's, its single home in the plan, and `spec/format/layout.json` is its one machine-readable definition, which the scanner and the docs both read. At the root: `unicord.yaml` (settings), `registry.md` (shared units, option sets and defines) and a `README.md` written at setup and never parsed.
- **A definition sits beside its logs**: `trackers/<slug>.md` is the definition and `trackers/<slug>/` holds its logs, so `[[<slug>]]` opens the definition in Obsidian.
- **Log files are `trackers/<slug>/<period>.<device>.md`.** The period comes first, the device suffix is always present, and no tracker prefix repeats the folder. One device writes each log file. A month is the default period and a year suits sparse data; whether a week is also accepted is settled in `spec/format`.
- **A log binds to its tracker by the UUID in its frontmatter**, never by its folder name, so a folder left stale by a crashed rename still reads (`log_folder_stale`).
- **The other folders:** `library/` for collections and items, `dashboards/` (empty until someone creates a dashboard), `templates/` for custom templates only, `attachments/<yyyy>/`, `devices/<device>.md`, `reviews/` for agent prose that is never parsed, `local.nosync/` with the same layout for trackers kept on this Mac, and `.unicord/trash/<date>/`. Built-in templates ship read-only inside the app bundle, never in the folder.
- **Basenames are unique** across trackers, collections, items and dashboards, because Obsidian resolves `[[name]]` by basename.
- **Nothing local lives in the folder** (record 0002). Folders reserved for later versions are named in `spec/format` and ignored by readers.
- **Location.** `~/Unicord` by default; any folder is allowed. The CLI resolves it from `--data`, then `UNICORD_DATA`, then the `data-folder.json` pointer, then `~/Unicord`, and `status` reports the result.

## Consequences

- **Buys:** a change touches one small file, so reconcile is incremental; an agent reads one tracker-month cheaply; a second device later writes its own files with no rename and no migration; Obsidian's links, properties and block references work on the files as they are.
- **Costs:** a day's entries across trackers span many files, so "what did I do today" is answered by the menu and dashboards, not by one file; a long history means many small files (the stress corpus has about 12k); the device suffix shows even on one Mac; renaming a tracker moves a folder.
- **Forecloses:** per-day files and event-sourced records as the storage form. A per-day view is a reading surface, never a second store.
- **Plan and spec changes:** none. `spec/format` formalizes the layout under the Format gate.
