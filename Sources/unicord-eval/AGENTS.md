# Agent rules — unicord-eval

`unicord-eval` is the agent eval's harness and scorer, a development tool that never ships. It runs tasks against real agent hosts through the real server, scores the final data folder and the transcript, and replays reference solutions for the byte guard. It implements `PLAN.md` §12.4; `eval/README.md` holds its contract.
The module holds only an internal placeholder that lets the package build and test it; the pull request that adds its first behavior replaces it and fills in the Public API section.

## Purpose

- `make eval`: real hosts and models, run only by the owner, because it spends the owner's model budget.
- In `make check`: score recorded transcripts and replay reference solutions against the current server, comparing `server_bytes` with `eval/baseline.json`.

## Boundaries

- **Owns:** the task schema, scoring, fault injection, replay, the byte guard.
- **Depends on:** `UnicordFormat` and `UnicordEngine` to read the final folder; `UnicordMCP` to replay.
- **Must not depend on:** UI or system UI frameworks.
- **Platform code:** none.
- **Sign-off gates:** none; the eval merges on green. Raising the byte baseline shows its cost in the pull request's diff.

## Public API

- None. Each public type is listed here in the pull request that adds it.

## Internal patterns

- Every task names a seed folder from the `spec/format` sample folders and runs against a disposable copy; never the person's data.
- Prompts are held out: a test fails if a task's prompt appears in guidance prose.

## Test expectations

- Tests score recorded transcripts and replay solutions; nothing in a test calls a model.

## Gotchas

- Host flags change between host versions: verify them against the installed hosts before writing them into `eval/README.md`.

## When to update this file

- When the task schema, scoring, the byte guard or a gotcha changes.
