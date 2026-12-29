# 0002 — Keep Markdown files as the only source of truth

**Status:** Accepted
**Date:** 2026-12-17
**Supersedes:** —
**Superseded by:** —

## Context

The person's tracking history outlives any one release of Unicord, and agents, editors, Obsidian, git and sync tools all touch it. The alternatives were:

- **A database as the truth**, with export to files. Fast queries, but the person's data is opaque, every hand edit is impossible or needs an import, and a corrupt database loses history.
- **Files plus a database that owns some facts** (provenance, computed values, deletions). Two truths that can disagree, and neither alone restores the other.
- **Files as the only truth**, with every other store derived and rebuildable.

Two platform facts shape where the derived stores go. On macOS, an agent or editor that touches an App Group container gets a privacy prompt, so they must never need it. The system may purge `~/Library/Caches` at any time.

## Decision

- **The data folder is the truth.** A folder of human-readable Markdown, `~/Unicord` by default and any folder the person picks, holds every fact Unicord knows: definitions, entries with their provenance tokens, tombstones, collections, templates the person made, dashboards and settings. Its layout is record 0004's.
- **Everything else is derived.** The index, widget snapshots, the journal, the last-confirmed copy of protected values (`confirmed.json`) and agent requests can be deleted and rebuilt, or lost, without losing an entry or a definition. Losing the journal loses undo history, never entries.
- **Computed values are never written** to log files. They live in the index and in results, and are recomputed from the files.
- **Local state lives on this Mac**, under `~/Library/Application Support/dev.unicord.app/`, never in the data folder and never synced (`PLAN.md` §2.3). The index lives there, not in Caches.
- **The App Group container holds widget snapshots only**: never Markdown, never the index. The data folder is never inside it.
- **The index's form**, in memory per process or one shared SQLite file, is decided by measurement in the `index-form` spike. Either form is rebuildable from the files.
- **Invalid stays visible.** An invalid file or line stays visible with its diagnostics. A reader never falls back to a cached copy or drops a file silently.

## Consequences

- **Buys:** the person owns plain files that any editor, Obsidian, git or backup tool reads; two readers of the same files get the same totals, because meaning lives in the files; a corrupt or deleted cache costs time, never data.
- **Costs:** every launch reconciles the index against the files, and a cold rebuild must meet the budget of `PLAN.md` §12.3; a watcher, sweeps and hand-edit adoption are needed (`PLAN.md` §2.5, §11.2); parse errors are the person's to see and fix, so diagnostics need spans and fixes; any process in the person's account can read and change the files, which the threat model accepts (`PLAN.md` §7.1).
- **Forecloses:** storing a derived value as truth; a data folder inside the App Group container.
- **Plan and spec changes:** none. The local paths are specified in `spec/store` (record 0019).
