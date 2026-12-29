# Protected values and requests

Protected changes are the person's (`PLAN.md` §7.6). Two local files carry the store's part: the last-confirmed copy, which catches a hand edit that loosens protection, and requests, which wait for the person's answer.

## The last-confirmed copy

`confirmed.json` holds, per data folder, the last value the person confirmed of each protected value. Its shape is [confirmed.schema.json](confirmed.schema.json).

| What | Recorded as |
|---|---|
| Each protected settings key, at every scope the settings file sets it | Its dotted path in the file and its value |
| `sensitivity` of a tracker, of a field and of a collection | Under the tracker's or collection's `id`, the field by its path |
| `widget_controls` of a tracker | Under the tracker's `id` |
| A tracker kept in `local.nosync/` | `local: true` under the tracker's `id` |

- **Comparing.** Whenever a process reads a protected value, it compares the file's value with the copy. Which value is stricter is the settings catalogue's order for a settings key, and for the rest: `sensitive` over `normal`; `none` over `normal` over `data_free` on a sensitive tracker; kept in `local.nosync/` over not. A value with no record is compared with its default: the catalogue's default for a setting, `normal` for sensitivity and widget controls, and not kept on this Mac.
- **Stricter or equal.** The file's value is in force. When it is stricter than the record, the process records it, so a later loosening is compared with it.
- **Looser.** The recorded value stays in force, and the app shows the change in "Needs you" as a settings change made outside Unicord, to confirm or revert. Confirming records the file's value; reverting is a managed write that puts the recorded value back into the file, or moves the tracker back into `local.nosync/`.
- **Writers.** Any Unicord process, under the lock, replacing the file whole. The app records the person's own changes, allowed requests and confirmations; every process records a value that became stricter. Setup and bootstrap record the folder's values when they write its settings file.

### When the copy is missing

A copy that is missing, fails its schema or has a newer version, or a folder with no entry in it, makes each protected value's comparison use its default. Each file value looser than its default stays out of force and waits in "Needs you" until the person confirms it. Nothing loosens because the copy was lost, and a person who had loosened a value confirms it once more.

## Requests

A request is an agent's ask for one protected change, created by `request_create` and answered only in the app (`PLAN.md` §7.6). Each is one file, `requests/<folder-key>/<id>.json`, whose shape is [request.schema.json](request.schema.json); `id` is a ULID and the file name.

- **Creating.** `unicord mcp` writes the file under the lock, in state `waiting`, with `expires` 7 days after `created`. `arguments` hold the complete argument of the call that returned `confirmation_required`.
- **Answering.** On Allow, the app applies the change as a managed write in the person's name whose journal lines name the request and its agent ([journal.md](journal.md#changes)), then rewrites the request as `allowed` with the batch. On Decline it rewrites it as `declined`. A request whose `expires` has passed is `expired`, whatever its file still says: it can no longer be allowed, and the app rewrites it as `expired` when it next reads it.
- **A crash between the change and the request's rewrite** leaves a waiting request whose change is in the journal: the app finds the journal lines that name it and rewrites it as `allowed` with their batch.
- **Removing.** The app removes a request file 30 days after it was answered or expired. Agents see their requests and outcomes in `status` until then.
- Requests decide nothing by themselves: no file content, flag or environment value applies one.
