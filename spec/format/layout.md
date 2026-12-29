# Folder layout

Where each file of a data folder lives and what a reader does with it. [layout.json](layout.json) is the one definition: the scanner, the watcher and the documentation all read it, and nothing else lists paths. This page says how to read it.

## Classifying a path

A reader classifies every file under the data folder by its path relative to the folder, with `/` between names. Folders are not classified; only the files in them are.

- **Order.** The file takes the role of the first entry in `paths` whose pattern matches its path. A path no pattern matches is ignored.
- **Patterns** are segments joined by `/`, matched one to one against the path's names.
  - `**` matches any number of whole names, none included.
  - In any other segment, literal characters match themselves, `*` matches one or more characters other than `/`, and `<name>` matches one or more characters that the placeholder's regular expression in `placeholders` matches in full. The segment must match the whole name.
- **Exact names.** Matching compares the names the file system reports, character for character: `Trackers/` is not `trackers/`, and `notes.MD` is not a Markdown file.

## Roles

| Role | What a reader does |
|---|---|
| `settings` | Reads the file under the settings contract (`spec/settings`) |
| `registry`, `tracker`, `log`, `collection`, `item`, `template`, `dashboard`, `device` | Parses the file. Its frontmatter's `type` must be the entry's `type` ([conventions.md](conventions.md#the-header)) |
| `attachment` | Watches the file and never parses it; an entry names it by its path |
| `ignored` | Never reads, reports, changes or deletes the file |
| `reserved` | The same as `ignored`. The path belongs to a later version, and writers of this version never create it ([versioning.md](versioning.md#reserved-names)) |
| `refused` | Reports the entry's `code` on the file, which is left out |

The watcher watches every path whose role is neither `ignored` nor `reserved`, so a change to any other file never wakes the index.

## Rules the patterns do not show

- **The definition sits beside its logs.** `trackers/<name>.md` is a tracker definition and `trackers/<name>/` holds its logs, so a wiki link to the tracker's name opens its definition. The folder name only places the logs: a log names its tracker by the tracker's `id` ([identity.md](identity.md#logs-and-their-folder)).
- **A log's file name** is its period, its device's slug and `.md`. A period is a year (`2026`) or a month (`2026-12`); a device slug is a kind and four lowercase hexadecimal characters, the form `spec/store` mints. One device writes each log file, so a second device never needs a migration.
- **Every Markdown file among a tracker's logs is a log.** One that is not named like a log is `log_path_invalid`, so a stray note there is caught instead of quietly ignored. Sample sidecars are reserved there.
- **"Keep on this Mac."** `local.nosync/trackers/` has the layout of `trackers/`, for trackers whose files stay on this Mac. A tracker lives in exactly one of the two.
- **Names on paths.** A definition's file name is its `name` and `.md` ([identity.md](identity.md#names)). The patterns accept any file name, so a file whose name drifted is still read and reported, never dropped.
- **Hidden files are never read**, whatever folder they are in: version control, editor settings, system files, and Unicord's own `.unicord/`, where trash keeps deleted trackers and dashboards. The local state Unicord keeps for itself lives outside the data folder (`spec/store`).
- **Everything else is ignored.** Notes, `reviews/`, the root `README.md` and anything a person adds outside the read folders are never reported and never deleted. A folder may therefore sit inside a notes vault or hold one.
