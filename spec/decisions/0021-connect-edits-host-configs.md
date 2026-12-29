# 0021 — Connect agents by editing each host's configuration file

**Status:** Proposed
**Date:** 2026-12-17
**Supersedes:** —
**Superseded by:** —

## Context

Connect adds Unicord's MCP server to the agent hosts on the Mac: Claude Code, Codex and Claude Desktop, with a copyable snippet for Cursor (`PLAN.md` §8.7). Each host keeps its MCP servers in a configuration file of its own format. The entry must name the helper's real path and `--agent <client>`, which names the agent for access checks and `by=` provenance (records 0003, 0006).

The alternatives were:

- **Run each host's own command**, such as `claude mcp add-json`. The host owns its format, but the command must be on the app's `PATH`, which is not the person's shell `PATH`, and not every host has such a command.
- **Edit each host's file directly**, with a backup and a check that the file still parses.

The owner's agents decision of 2026-12-17 chose direct edits through Keel's agent-host package and never `claude mcp add-json`, with one condition to confirm: that Claude Code, which rewrites `~/.claude.json` while it runs, keeps the edit.

## Decision

- **Connect edits each host's configuration file** through `KeelAgentHosts`, whose catalogue of paths, formats and entry shapes is Keel's `spec/hosts/hosts.json`. It runs no host command.
- **The entries** are `mcpServers.unicord` in `~/.claude.json` for Claude Code, `[mcp_servers.unicord]` in `~/.codex/config.toml` for Codex, and `mcpServers.unicord` in `~/Library/Application Support/Claude/claude_desktop_config.json` for Claude Desktop, each running the helper at its real path with `["mcp", "--agent", "<client>"]`.
- **Edits are minimal and safe.** They keep the file's order and comments and are idempotent: Connect again replaces only Unicord's entry. Before its first edit a file gets a `.before-unicord` copy; the edit replaces the file by rename, keeping its permissions, and reads it back to check it still parses; a file that would not parse after the edit is left untouched.
- **Around the edit.** Connect installs the `~/.local/bin/unicord` symlink. After connecting Claude Desktop, the app says to restart it. Connections reads "Waiting for the first call" until the per-call log shows one from that agent. Connect never adds the data folder to an agent sandbox's writable roots.
- **Disconnect** per host, "Disconnect all" and `unicord connect --remove --all` remove only Unicord's entries and set that agent's access to `hidden`; its history stays attributed.
- **A moved app** finds connected configurations that point at the old helper path at launch and offers to update them through the same package.

**What this waits for.** The `agent-hosts` spike starts the helper from these entries in each of the three hosts at their current versions, written by editing each file directly, and records whether Claude Code keeps a direct edit of `~/.claude.json` while it runs, whether real paths or symlinks are needed, and whether MCP servers run outside a host's shell sandbox. Each host must see every tool and write to a disposable folder with no privacy prompt, and Disconnect must restore each file byte for byte; the runs use a disposable home folder, never the owner's configurations. On a pass this record's status becomes Accepted; otherwise the spike's record supersedes it with the hosts or mechanism that change.

## Consequences

- **Buys:** Connect works whether or not a host's command is installed or on `PATH`; one package in Keel serves every app that uses it; Disconnect leaves no broken entries behind.
- **Costs:** Unicord depends on each host's file format and location, which hosts may change without notice, so Keel's catalogue and its host walks must keep up; a host that rewrites its file while running can drop the entry, which is the condition the spike checks.
- **Forecloses:** running host commands from the app, and Connect for a host whose file is not in Keel's catalogue; Cursor gets a snippet until its file is recorded there.
- **Plan and spec changes:** none while the spike passes.
