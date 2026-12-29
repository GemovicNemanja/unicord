# Store

This area specifies what Unicord keeps outside the person's files and how it writes them: the local folder on this Mac, the data folder's resolution and bootstrap, device identity, the managed write and its retry rule, the failures below the MCP envelope, the journal and its recovery, the last-confirmed copy and requests, widget snapshots, trash, "Keep on this Mac" and backups. It formalizes `PLAN.md` §2.3 to §2.6, §7.6, §9.12, §9.13 and §11.

Three rules hold over everything below.

- **Files are the only truth.** Every local file can be deleted without losing an entry or a definition. Losing the journal loses undo history; losing the index or a widget snapshot costs a rebuild; losing the last-confirmed copy makes protected values fall back to the strictest reading ([protected.md](protected.md)).
- **Nothing is written outside a managed step.** Data files change only through the managed write ([write.md](write.md)); local files change only under the folder lock, by atomic replace or by appending ([local.md](local.md#writing-local-files)).
- **A file Unicord cannot read is never guessed at.** A local file of a newer version, or one that fails its schema, is handled as its row in [local.md](local.md#versions) says: rebuilt, refused or ignored, never overwritten by a reader that does not understand it.

## Versioned formats

| Format | Current version | Where the data records it |
|---|---|---|
| `data-folder.json` | 1 | `format_version` |
| `device.json` | 1 | `format_version` |
| Journal lines | 1 | `v` on every line |
| Index | 1 | The file name, `index-v1.sqlite` |
| `confirmed.json` | 1 | `format_version` |
| Requests | 1 | `format_version` |
| Widget snapshots | 1 | `format_version` |

Version 1 is the first of each, so every reader accepts it as is. A later version states here how it treats each earlier one, and [local.md](local.md#versions) says what a reader does with a version newer than its own. Unicord builds no migrator for these files: each is rebuilt, rewritten whole by its one writer, or appended to.

## Contract

| Document | States |
|---|---|
| [local.md](local.md) | The local folder and every path in it, the folder key, how local files are written, versions and downgrades, the data folder's resolution and bootstrap, device identity |
| [write.md](write.md) | The managed write step by step, the lock and how long a writer waits, the retry rule, every failure with its error code, cloud-folder coordination, and what the app does while the data folder is unavailable |
| [journal.md](journal.md) | Journal files and lines, what each member holds, intents and their recovery, retry keys, retention |
| [protected.md](protected.md) | The last-confirmed copy, `confirmed.json`, and requests |
| [widgets.md](widgets.md) | Widget snapshots in the App Group: kinds, states, each action's one-tap check, size, sensitive trackers, staleness |
| [retention.md](retention.md) | Trash, "Keep on this Mac" and daily backups, with what each may remove |
| [state-register.json](state-register.json) | The one list of state Unicord keeps outside the data folder, of the other programs' files it changes and of what the system keeps for it, each with its class, reason, whether altering it is detected and its record (records 0025 and 0026), in Keel's state-register schema |

Shapes are defined once, in these schemas; the documents link to them and never restate them.

| Schema | Defines |
|---|---|
| [data-folder.schema.json](data-folder.schema.json) | The pointer to the data folder |
| [device.schema.json](device.schema.json) | This Mac's device identity and its identifier high-water mark |
| [journal.schema.json](journal.schema.json) | One journal line: a change, or the marker that settles changes |
| [confirmed.schema.json](confirmed.schema.json) | The last-confirmed copy of protected values |
| [request.schema.json](request.schema.json) | One request waiting for the person, or its outcome |
| [widget-snapshot.schema.json](widget-snapshot.schema.json) | One widget snapshot |
| [common.schema.json](common.schema.json) | Definitions the others refer to: instants, dates, identifiers, folder keys, device slugs, revisions, paths, agent names; it describes no file |

[crash-points.json](crash-points.json) lists every point at which a process may be killed, in Keel's [crash-point registry](https://github.com/GemovicNemanja/keel/blob/main/spec/conventions/README.md#crash-points) shape, with what a restart finds, what recovery settles and what holds afterwards.

## Fixtures

Every manifest is a Keel fixture manifest (`spec/README.md`, fixtures). The schema-sample manifests hold valid and invalid samples of one schema each:

| Manifest | Schema |
|---|---|
| `fixtures/data-folder.json` | `data-folder.schema.json` |
| `fixtures/device.json` | `device.schema.json` |
| `fixtures/journal.json` | `journal.schema.json` |
| `fixtures/confirmed.json` | `confirmed.schema.json` |
| `fixtures/request.json` | `request.schema.json` |
| `fixtures/widget-snapshot.json` | `widget-snapshot.schema.json` |

The behavior manifests hold cases for pure rules, each case's `expected` as below:

| Manifest | Rule | `expected` |
|---|---|---|
| `fixtures/folder-key.json` | The folder key of a real path ([local.md](local.md#the-folder-key)); the input is the path's bytes | `{ "key": <16 hex> }` |
| `fixtures/backup-retention.json` | Which backups retention keeps ([retention.md](retention.md#retention)); the input's `json` holds `dates` and the three `keep_*` values | `{ "keep": [<dates, ascending>] }` |

No case here uses a stored folder input.
