# Local files

Everything Unicord keeps besides the data folder lives on this Mac, is never synced and is never inside the data folder (`PLAN.md` §2.3).

## The local folder

The local folder is `~/Library/Application Support/dev.unicord.app/`. A process uses another one only when the environment variable `UNICORD_LOCAL` is set; tests, development builds, snapshots, samples and the eval always set it to a disposable folder, so they never read or write the person's journal, device identity or last-confirmed copy. A process given a fresh local folder knows no confirmed values, so the strictest reading applies ([protected.md](protected.md#when-the-copy-is-missing)): no environment value loosens anything.

- **Never the default by mistake.** When `UNICORD_LOCAL` is set but is not an absolute path to an existing folder, the process stops before it reads or writes anything, with `storage_failed` (`io`) naming the value; it never falls back to the default local folder.
- **What else it moves.** While `UNICORD_LOCAL` is set, widget snapshots go to its `snapshots/` folder instead of the App Group container, and the data folder's resolution never reaches the `~/Unicord` default ([Resolution](#resolution)).

| Path in the local folder | Holds | Writer | Contract |
|---|---|---|---|
| `data-folder.json` | The pointer to the data folder | The app | [data-folder.schema.json](data-folder.schema.json) |
| `device.json` | This Mac's device slug and identifier high-water mark | Any Unicord process, under the lock | [device.schema.json](device.schema.json); [Device identity](#device-identity) |
| `locks/folder.lock` | Nothing; its `flock` is the lock every managed write takes | Any Unicord process | [write.md](write.md#the-lock) |
| `journal/<folder-key>/<yyyy-mm>.jsonl` | The journal of one data folder | Any Unicord process, under the lock | [journal.md](journal.md) |
| `index/<folder-key>/index-v1.sqlite` | The index of one data folder, when the index is a shared file | Any Unicord process | `PLAN.md` §2.5, decided by measurement |
| `confirmed.json` | The last-confirmed copy of protected values, per data folder | Any Unicord process, under the lock | [protected.md](protected.md) |
| `requests/<folder-key>/<id>.json` | One request for the person | `unicord mcp` creates; the app answers | [protected.md](protected.md#requests) |
| `mcp/calls-*.jsonl` | The per-call MCP log | `unicord mcp` | The MCP contract |
| `Backups/<folder-key>/<yyyy-mm-dd>.zip` | Daily backups of one data folder | The app | [retention.md](retention.md#backups) |
| `updates/` | The updater's state: when it last checked, a version skipped after a rollback, a release while it is staged | The app | Record [0026](../decisions/0026-classify-state-outside-the-data-folder.md) |

Widget snapshots live in the App Group container `group.dev.unicord.app`, under `snapshots/`, and nothing else goes there ([widgets.md](widgets.md)); only while `UNICORD_LOCAL` is set do they sit in the local folder's `snapshots/`. Every piece of state outside the data folder, this folder's and what macOS keeps for the app included, is an entry of [state-register.json](state-register.json). The `index/` folder is excluded from Time Machine with `NSURLIsExcludedFromBackupKey`, because it is rebuilt from the files; nothing else is excluded.

Every process creates the folders it writes into when they are missing. Unicord never removes a file here that this contract does not name, and removes only by the rules of the file's own document.

## The folder key

A folder key names one data folder in the local paths, so the journal, index, requests and backups of two folders never mix. It is the first 16 lowercase hexadecimal characters of the SHA-256 of the folder's real path: the bytes `fcntl(F_GETPATH)` returns for the opened folder, which resolve symbolic links and carry the case the file system stores, with no final slash. The bytes are hashed as they are, with no Unicode normalization; because the system resolves links and case, two spellings of one folder give one key.

A data folder the app follows after a move ([write.md](write.md#while-the-data-folder-is-unavailable)) keeps its history: the app renames its `journal/`, `index/`, `requests/` and `Backups/` folders to the new key, moves its entry in `confirmed.json` and rewrites its requests' `folder`, under the lock, in one step. A folder reached at a new path any other way, such as a new `--data` path or a copy, gets a fresh key: its earlier journal stays under the old key, so the batches it holds can no longer be undone, and nothing is lost from the files.

## Writing local files

- **Under the lock.** `device.json`, the journal, `confirmed.json` and requests are written only while the writer holds `locks/folder.lock`, so two processes never interleave. Recovery of a folder's journal happens first ([journal.md](journal.md#recovery)).
- **Whole files** (`data-folder.json`, `device.json`, `confirmed.json`, requests, widget snapshots) are replaced atomically: a temporary file in the same folder, `fsync`, then rename, through `KeelFiles`.
- **The journal is appended to**, each line in one `write` call, never rewritten ([journal.md](journal.md#files-and-lines)).
- **Written as specified.** A writer writes only what validates against the file's schema, in the current version.

## Versions

Each local file records its version as the table in [README.md](README.md#versioned-formats) says. A file of an earlier version Unicord still accepts is read as is. A file of a newer version than the reader's, as after a downgrade, or one that fails its schema, is handled as its row says:

| File | Newer or failing its schema | Afterwards |
|---|---|---|
| `data-folder.json` | **Refuse.** The resolution stops with `data_folder_unavailable` (`pointer_invalid`); it never falls through to `~/Unicord` | The app's Setup asks for the folder again and rewrites the file |
| `device.json` | **Refuse.** Reads work; every write fails with `version_unsupported`. No new identity is minted, because a second identity would split the device's files | The newer app rewrites it, or the person removes it ([Device identity](#device-identity)) |
| Journal line | **Ignore the line.** It never satisfies a retry key and is never undone; undoing a batch that holds one is refused with `version_unsupported`. Lines are never rewritten, and retention removes whole months only | Older lines keep working; new lines are written in the reader's version |
| Index | **Rebuild.** A process opens only `index-v<its version>.sqlite` and builds it from the files when it is missing; it never opens another version's file | The app removes another version's index file once it has been unmodified for 7 days, so a process still running an older build keeps its own |
| `confirmed.json` | **Refuse.** Read as missing, so the strictest reading applies ([protected.md](protected.md#when-the-copy-is-missing)). A newer one is never written, so the person's confirmations wait for a build that reads it; one in the reader's version, or with no readable version, that fails its schema is replaced whole at the next record | The newer app reads it again; a replaced copy holds only what was recorded since |
| Request | **Ignore.** Not shown, not answered, not removed | The newer app answers or expires it |
| Widget snapshot | **Rebuild.** The widget draws it as `unavailable`, with no controls | The app rewrites every snapshot in its own version at launch |

## The data folder

### Resolution

Every process resolves the data folder in the order of `PLAN.md` §2.3: `--data`, `UNICORD_DATA`, `data-folder.json`, `~/Unicord`. The app takes its folder argument as `-UnicordDataFolder <path>`, in the place of `--data`. The first that is given decides; a later one is never tried because an earlier one failed. A relative `--data` or `UNICORD_DATA` resolves against the working directory. While `UNICORD_LOCAL` is set, the `~/Unicord` default is never tried: with no earlier source given, resolution stops with `missing`.

The resolved path is the data folder when it is an existing folder that holds `unicord.yaml`, `trackers/` or `devices/`, or when it was named by `--data`, `-UnicordDataFolder` or `UNICORD_DATA` and is empty as [Bootstrap](#bootstrap) counts it. Otherwise every data call fails with `data_folder_unavailable`, with the reason in its details:

| Reason | When |
|---|---|
| `missing` | Nothing exists at the path, or it is not a folder: a deleted, moved or renamed folder, or a disk that is not mounted |
| `pointer_invalid` | `data-folder.json` is unreadable, fails its schema or has a newer version |
| `not_a_data_folder` | The folder exists and holds none of the three names, and it is not an empty folder named by `--data`, `-UnicordDataFolder` or `UNICORD_DATA`, so it is not bootstrapped ([Bootstrap](#bootstrap)) |
| `evicted` | A file the call needs is dataless in a cloud folder and did not download ([write.md](write.md#cloud-folders)) |
| `device_unknown` | This Mac has no device identity and the folder was written by a device ([Device identity](#device-identity)) |

The CLI and `unicord mcp` never create the data folder and never write `data-folder.json`. The app's Setup creates or chooses the folder and writes the pointer.

### Bootstrap

A folder named by `--data`, `-UnicordDataFolder` or `UNICORD_DATA` that exists and is empty, apart from entries whose names start with `.`, is bootstrapped by the first managed write into it, in that write's batch: the settings file from the settings contract's template, with the keys it pins at first run resolved on this Mac; `README.md` with the format's text; and this Mac's device file. Reading an empty folder returns no trackers and writes nothing. A folder reached through `data-folder.json` or the `~/Unicord` default is never bootstrapped by the CLI: when it does not exist, the error's next step tells the person to open Unicord.

## Device identity

`device.json` holds this Mac's device slug, which names its log files and its device file in every data folder it writes, and the high-water mark that keeps entry identifiers monotonic.

- **Minting.** A write that needs the device and finds no `device.json` mints one under the lock, only when the target data folder's `devices/` holds no device file: the slug is `mac-` and 4 random lowercase hexadecimal characters, drawn again while `devices/<slug>.md` exists. `device.json` is written before the write's first data file, and the write's batch creates the device file.
- **A folder another device wrote.** When `device.json` is missing and `devices/` holds a device file, the CLI and `unicord mcp` mint nothing and fail every write with `data_folder_unavailable` (`device_unknown`), whose next step tells the person to open Unicord. The app lists the device files with their titles and `last_seen`, and the person either continues as one of them, which writes that slug and its device file's `created` into `device.json`, or starts as a new Mac, which mints one. Reads work throughout.
- **A slug taken by another device.** A device file named by this Mac's slug whose `created` differs from `device.json`'s `created` was written by another device: writes to that folder fail the same way, and the app asks the same question.
- **Never changed silently.** Unicord rewrites `device.json`'s slug only through the person's answer above, and never removes the file. A copy of the local folder carried to a new Mac, as Migration Assistant does, keeps the identity, so the new Mac keeps writing its own files; the old Mac must stop writing the folder, as `PLAN.md` §11.5 says of every folder. Detecting a copied identity by hardware is reserved with the multi-device machinery.
- **The high-water mark.** An entry identifier's time is the later of the current time and the mark plus 1 ms, where the mark is the later of its stored value and the newest identifier time in the target file, leaving out times more than 10 minutes ahead of the clock. The new time becomes the mark, stored in `device.json` before the data file is replaced. Recovery raises the mark to every identifier in the folder's unsettled journal intents.
- **The device file.** Its keys are the format's. The batch that first writes a folder creates it; the app refreshes `last_seen` and `app_version` at most once a day.
