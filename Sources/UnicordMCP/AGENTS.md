# Agent rules — UnicordMCP

`UnicordMCP` is the stdio MCP server that `unicord mcp` runs: newline-delimited JSON-RPC 2.0 over both protocol eras, mapping each tool call to a `UnicordService` operation. The transport, the eras, faults, argument validation and the `structuredContent` mirror are Keel's `KeelMCP`; this module binds Unicord's tools to it. It implements `PLAN.md` §8.1 and §8.3 and the transport part of `spec/mcp`.
It serves the first build's tools ([decision record 0028](../../spec/decisions/0028-ship-a-first-build-early.md)): `tracker_list`, `today`, `entry_record`, `template_list` and `template_use`; `spec/mcp/surface.json` lists the full surface.

## Purpose

- Serve `initialize`, `notifications/initialized`, `ping`, `server/discover`, `tools/list` and `tools/call`, answering the handshake before any reconcile.
- Map JSON-RPC to operations and results back, with annotations set explicitly on every tool.

## Boundaries

- **Owns:** tool derivation from operations and their binding to `KeelMCP`'s registry, the per-call log, the inert-text pass, `index_rebuilding`.
- **Depends on:** `UnicordService`, and through it the rest; Keel's `KeelMCP`, `KeelJSONSchema` and `KeelText`.
- **Must not depend on:** `UnicordStore` directly, UI or system UI frameworks. Access checks, errors and guidance live in the service, never here.
- **Platform code:** none.
- **Sign-off gates:** the tool list, schemas, annotations, error codes, orientation text and supported protocol revisions (MCP surface). Changes to write tools get an independent review.

## Public API

- `Operations`: the operations the tools and the CLI share, over a `Library`. Each returns an `Answer`: its typed value or its `AnswerError`, and `json`, the envelope `--json` prints and the tool returns. `EntryInput` and `EntryOutcome` are `entry_record`'s entry and outcome.
- `Server.serve(_:version:)`: the stdio server over an `Operations`, returning the exit status of `spec/mcp/cli.md`. `Operations(unavailable:)` answers every call with a folder's failure, so a server starts even when its folder does not open.

## Internal patterns

- A sensitive tracker is left out of every result, and naming one is `reference_unknown`, as for a missing name. `template_use` that makes one returns only `hidden: true` and a sentence saying so.
- `tracker_list` rows carry each tracker's `schema` (value, fields, timing, its template's examples); `template_list` params carry their `kind`, `unit`, `default` and `options`, `optional: true` when they may be left empty and `ask_if` when asked only under a condition; a preset follows its template with `preset_of`, and `template_use` takes its id.
- A refused entry's `validation_failed` carries its format diagnostics in the error's `diagnostics`; a created one echoes its `value`, `unit`, `counted` and warnings.
- Error messages and `retryable` come from `errors.json`, and every tool's output schema is `tools.schema.json`'s envelope: links to `spec/mcp`, compiled in.

- Logs go to stderr; stdout carries only protocol messages.
- The per-call log holds no arguments and no results.
- Response size is a budget: the eval's byte guard fails a task whose `server_bytes` grows past its baseline.

## Test expectations

- Keel's JSON-RPC conformance suite for both eras, and golden transcripts for both protocol eras and every supported host, in `Tests/UnicordMCPTests/`, against disposable folders.
- Startup within the `PLAN.md` §12.3 budget.

## Gotchas

- `KeelMCP` handlers are synchronous; `Server.wait` blocks the calling thread until the library's async call ends, so a handler runs only on the stdio loop's thread, never on a concurrency-pool thread.

- Several hosts run their own server process at once; they coordinate only through the managed write.

## When to update this file

- When the protocol revisions, the public API, a transcript set or a gotcha changes.
