# Agent rules — unicord (the command-line tool)

`unicord` is the command-line tool, shipped at `Unicord.app/Contents/Helpers/unicord`. It runs the MCP server (`unicord mcp`) and the commands of `PLAN.md` §8.8 for shells and agents, each calling a `UnicordService` operation with `--json` output.
It holds the first build's commands ([decision record 0028](../../spec/decisions/0028-ship-a-first-build-early.md)); the other commands of §8.8 are absent.

## Purpose

- Commands for every operation agents and shells use, `unicord log "<line>"` as the token-cheap write path, and `unicord check` for read-and-repair work.
- Resolve the data folder in the order `--data`, `UNICORD_DATA`, `data-folder.json`, `~/Unicord`, and wake the app after a write.

## Boundaries

- **Owns:** argument parsing, output formatting, exit codes.
- **Depends on:** `UnicordService` and `UnicordMCP`; Keel's `KeelAgentHosts` for `connect`, the same package the app's Connect uses. `unicord mcp` runs `KeelMCP`'s stdio loop through `UnicordMCP`.
- **Must not depend on:** UI or system UI frameworks.
- **Platform code:** waking the app (`open -g -j -b dev.unicord.app`) sits behind an interface tests fake.
- **Sign-off gates:** exit codes and the `--json` shape (MCP surface). Signing and its place in the bundle (Distribution).

## Public API

- `unicord list`: `Operations.trackerList`, as `tracker_list`. `unicord today`: `Operations.today`, as `today`.
- `unicord log <tracker> <line…>`, or one argument led by the tracker: `Operations.entryRecord` with one entry, as `entry_record`.
- `unicord templates`: `Operations.templateList`, as `template_list`. `unicord use <template> [name=value…]`: `Operations.templateUse`, as `template_use`.
- `unicord mcp`: `Server.serve`. Every command but `mcp` takes `--json`; all take `--data <folder>`, and `--version` and `--help` stand alone. Exit statuses are `spec/mcp/cli.md`'s.

## Internal patterns

- A command never does what its operation does not: the same access, errors and journal as MCP.
- The product version comes from `apps/macos/Config/Version.xcconfig`, never a literal.

## Test expectations

- Each command has a test against a disposable folder passed with `--data`; no test lets the CLI fall back to `~/Unicord`.
- `unicord log` and `entry_record` write the same line.

## Gotchas

- The folder resolves from `--data`, `UNICORD_DATA`, then `Unicord` in the home folder, which is never tried while `UNICORD_LOCAL` is set; `data-folder.json` is not read. A folder that does not open answers every call, `unicord mcp`'s included, with its error. `openLibrary` in `Open.swift` is the one place a folder opens, as `FolderLibrary.open`.
- The built-in templates are the app bundle's `Contents/Resources/Templates` when the binary runs as `Contents/Helpers/unicord`, else the folder `UNICORD_TEMPLATES` names, else none.
- `unicord mcp` runs the stdio loop on the main thread, outside the concurrency pool, because a tool handler waits there for the library's async calls.

- The tool lives in `Contents/Helpers/` because case-insensitive APFS collides `unicord` with `Unicord` in `Contents/MacOS/`.
- It is signed without the App Group and never touches widget snapshots.

## When to update this file

- When a command, an exit code, the data-folder resolution or a gotcha changes.
