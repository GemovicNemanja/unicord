# 0003 — Serve MCP from the bundled CLI and coordinate writers through the managed write

**Status:** Accepted
**Date:** 2026-12-17
**Supersedes:** —
**Superseded by:** —

## Context

Agents reach Unicord through MCP hosts, which start a server as a stdio subprocess, one per host, whether or not the app is running. Shell agents and scripts use a command line. The person's editors, git and sync tools write the same files. Something must keep these writers from losing each other's changes.

The alternatives were:

- **A daemon that owns every write**, with the CLI and the app as clients over a socket or XPC. One writer, but a protocol to version, a process to launch, supervise and update, and every state of it to test. Each extra process multiplies states and tests.
- **The app as the server**, with the CLI forwarding to it. Agents then fail whenever the app is not running.
- **Every process writes the files itself**, through one shared write routine that locks, checks a revision and replaces the file atomically.

Where the CLI lives in the bundle matters too. `Contents/MacOS/unicord` collides with `Contents/MacOS/Unicord` on a case-insensitive APFS volume, the default on a Mac.

## Decision

- **Three executables and no other moving parts**: the app at `Unicord.app/Contents/MacOS/Unicord`; the CLI at `Unicord.app/Contents/Helpers/unicord`; the sandboxed widget extension. No daemon, no socket, no XPC.
- **`unicord mcp` is the MCP server**, over stdio, started by each host as its own process (record 0008). Several hosts run several processes.
- **One write path.** The app, the CLI and the MCP server all write through `UnicordStore`'s managed write (`PLAN.md` §2.4): `flock` on `locks/folder.lock`, the target file's sha256 as its revision, the expected-revision check, parse, transform and validate, a re-stat, a temporary file with `fsync` and `rename`, the journal, the index reconcile and `notify_post("dev.unicord.app.changed")`, then unlock. A file that changed between the hash and the re-stat fails with `write_overtaken`, retried once.
- **Change propagation.** Every Unicord writer posts the notification; the app also watches with FSEvents and sweeps, which catches editors, git and sync tools (`PLAN.md` §2.5).
- **The CLI is signed without the App Group entitlement** and never touches widget snapshots, so no agent or shell that runs it meets the group container's prompt.
- **Waking the app.** After a write the CLI runs `open -g -j -b dev.unicord.app`; when that fails, `status` reports `app_running: false`.
- **On `PATH`.** Connect installs a `~/.local/bin/unicord` symlink to the helper (record 0021).
- **MCP is the agents' write path.** Direct file edits are for reading and repair; the watcher validates them and journals them as `by=hand`.

## Consequences

- **Buys:** agents can log while the app is not running; there is no IPC protocol to version or secure; the CLI is replaced with the app on every update, because it lives inside the bundle (record 0018).
- **Costs:** every process that reads keeps or opens its own index view (the `index-form` spike decides which); writers wait on one lock; reminders and widget snapshots wait for the app, which catches up with its launch sweep; a running `unicord mcp` keeps the old binary until its host restarts it.
- **Unverified here:** the managed write under load. The `concurrent-writes` spike runs on the store's own code: a long-lived process standing in for the app, three CLI processes and an editor saving one month file for 10 minutes must lose no entry, leave no invalid file and keep `write_overtaken` below 1%. If it fails, its record supersedes the write-coordination part of this one.
- **Forecloses:** a background service, and any write that bypasses the managed write.
- **Plan and spec changes:** none. The steps, their failures and their crash points are specified in `spec/store` (record 0019).
