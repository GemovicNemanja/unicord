# Agent rules — UnicordStore

`UnicordStore` is the module that touches disk: the folder lock, the managed write, the index and its reconcile, the dependency index, the watcher and adoption of hand edits, the journal and undo, reading settings and writing them back, widget snapshots, backups and trash. It implements `PLAN.md` §2.3 to §2.5 and §11, and the `spec/store` area.

## Purpose

- The managed write of `PLAN.md` §2.4: lock, revision check, validation, atomic replace, journal, notify. Every write by the app, the CLI and MCP goes through it.
- Keep files the only truth: the index, snapshots, the journal and the last-confirmed copy can be rebuilt or lost without losing an entry (I1). Nothing this module keeps outside the data folder is authoritative (`AGENTS.md` §4, the file-over-app rule), and each piece has its entry in `spec/store/state-register.json` and a `// state:` tag where it is created.

## Boundaries

- **Owns:** every read and write of the data folder and of the local paths under Application Support; the engine's input port over the index.
- **Depends on:** `UnicordFormat` and `UnicordEngine`; Keel's `KeelFiles` (the lock and the atomic write), `KeelWatch` (FSEvents, Darwin only), `KeelSettings` (the catalogue model that reads a value by its type, and comment-keeping line edits) and `KeelYAML` (the settings reader, under the format's profile through `FormatYAML.reader`).
- **Must not depend on:** `UnicordService`, `UnicordMCP`, UI or system UI frameworks.
- **Platform code:** file coordination for cloud folders and `notify_post` sit behind interfaces, so tests use fakes and disposable folders.
- **Sign-off gates:** Data-destroying for anything that deletes, migrates, truncates or replaces existing files (trash, journal truncation, "Keep on this Mac" moves); `spec/store` is gated the same way. Changes to the managed write, the journal or undo also get an independent review (`AGENTS.md` §7).

## Public API

Each public type and function is listed here, with the spec section it implements, in the pull request that adds it.

- **The managed write** (`write.md`, steps 1 to 7 without the journal): `ManagedWrite` with `locked(wait:_:)`, `read(_:)`, `replace(_:_:)` (validated, refused when the bytes changed since the read, retried once) and `create(_:_:)`; `StoreError`.
- **Device identity** (`local.md`, Device identity): `DeviceIdentity.current(_:now:random:)` mints `device.json` and the device file, or fails with `deviceUnknown`; `raise(to:_:)` stores the high-water mark.
- **Reading the settings file** (`spec/settings/README.md`, The file and Reading a file): `SettingsRead.read(folder:after:)` and `read(_:after:)` give every value `unicord.yaml` sets by `Scope` (`global`, `tracker`, `agent`) and key, each read by its key's type through `KeelSettings`.
  Its `problems` are `EntryProblem`s with `settings_*` codes, the line's dotted path as `part` and the name to write as `fix`; a refused line or file keeps what the read given as `after` held.
  `SettingsRead.catalogue` is `spec/settings/catalogue` compiled in through the links under `Catalogue/`.
- **Reading and watching the folder:** `FolderRead.files(_:including:)`, which opens only the paths it accepts, and `FolderRead.load(_:)` through `FolderLoader`; `FolderWatch` over `KeelWatch`, with `FolderWatch.Source.manual()` for tests.

## Internal patterns

- Write a temporary file, `fsync`, then rename, through `KeelFiles`; never write a data file in place. This module keeps the lock order, the revision check, the journal intent line, recovery, the reconcile and the index; the generic file steps, the FSEvents stream and the line edits are Keel's.
- A stale expected revision is refused and never overwrites (I6); a write overtaken between the hash and the rename retries once, then returns `write_overtaken`.
- Never write another device's log file (I11). A deleted entry never comes back (I12).
- Unsafe code is allowed here only with a `// SAFETY:` comment on the line above.
- The settings read checks only the rules a type can't state that a key's honouring code has merged for (`notifications.quiet_hours`); the code that honours `menu_bar.dashboard` or a `units.*` key adds its rule to `SettingsRead.allows`.

## Test expectations

- Tests in `Tests/UnicordStoreTests/` write only under a unique folder in the temporary directory; never the person's data folder or Application Support.
- Tests that start a Unicord process give it `--data` and `UNICORD_LOCAL` under that folder (`spec/store/local.md`).
- `SettingsReadTests` runs every case of `spec/settings/fixtures/settings-read.json` and proves the compiled-in catalogue is the spec's.
- Tests load every manifest `spec/store/README.md` lists, validate each local file the module writes against its `spec/store` schema, and kill a writer at each point of `spec/store/crash-points.json`.
- Concurrent writers (the app, three CLI processes, an editor) lose no entry and leave no invalid file; incremental reconcile equals a cold rebuild.
- Cloud-folder coordination tests are macOS-only and opt-in.

## Gotchas

- An evicted cloud file is not empty: report `data_folder_unavailable`, never read it as an empty file.
- The index lives in Application Support, not Caches, which the system may purge.
- Purging an entry never rewrites the journal: earlier lines keep its text until retention removes their month (`spec/store/journal.md`, owner decision 77).

## When to update this file

- When the public API, the managed-write steps, a local path, a fixture manifest or a gotcha changes.
