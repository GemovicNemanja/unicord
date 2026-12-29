# 0024 — Offer every agent one fixed list of twenty-six tools

**Status:** Accepted
**Date:** 2026-12-17
**Supersedes:** —
**Superseded by:** —

## Context

Agents reach Unicord only through `unicord mcp` (record 0003), and through the same operations from the command line (`PLAN.md` §8.2). What they need is broad: set up trackers, collections, templates, dashboards and the shared registry; record, list, correct and delete entries; ask for numbers; find and save library items; read and change settings; list and fix problems; undo; and ask the person for what only the person may do. Every host loads the tool list into its model's context at the start of each session, so the list costs tokens on every task, and it must stay within the `tools/list` budget of `PLAN.md` §8.6.

The alternatives considered:

- **A list per agent,** offering only the tools its access allows. Access in Unicord is per tracker, so an agent can be `read` on one tracker and `append` on another, and no one list is right for it. A list that changes needs `list_changed` notifications, which the server does not send (`PLAN.md` §8.1), and defeats the caching that `ttlMs` allows in the stateless era.
- **Many narrow tools,** one per verb and object, as in a surface of dozens of tools. Each costs a schema in every session's context, and agents pick wrongly among near-synonyms.
- **A few generic tools,** such as a whole-file write. They would bypass the schema operations, revisions, access checks and dry runs that make agent writes safe and reviewable.
- **Resources and prompts** beside tools. Hosts surface tools reliably and the others unevenly, so a job only a resource or a prompt could do would fail on some hosts.

Annotations were also a choice. Leaving them off avoids presenting a hint as a safety property. Unicord executes nothing from its data, and MCP's defaults for absent hints are the cautious ones (not read-only, destructive, not idempotent, open-world), so a tool without hints would look to a host like a destructive network call.

The command line's exit status had no source (`PLAN.md` §8.8), and Keel's error-registry schema has no member for one.

## Decision

- **Twenty-six tools, the same for every agent,** in the order of `PLAN.md` §8.3, which is the order `tools/list` returns them: `guidance_get`, `status`, `tracker_list`, `tracker_show`, `tracker_create`, `tracker_update`, `entry_record`, `entry_list`, `entry_update`, `entry_delete`, `query_series`, `dashboard_show`, `dashboard_update`, `library_find`, `library_upsert`, `undo`, `problem_list`, `problem_fix`, `settings_show`, `settings_update`, `request_create`, `collection_update`, `template_list`, `template_show`, `template_update` and `registry_update`. `spec/mcp/surface.json` lists them in Keel's tool-surface schema. Access is checked on every call, and a call above the agent's access is refused with `access_denied` and a next step.
- **Tools only.** No resources and no prompts.
- **Names follow operations.** Each tool calls one `UnicordService` operation and is named by it, with `.` replaced by `_`: `tracker.update` is `tracker_update`.
- **Folded and withheld.** Creating a dashboard is `dashboard_update` with `create`; archiving is a definition change; a timer is an entry and its stop an entry update. The operations that delete history, raise access, empty the trash or answer a request are listed in `surface.json` as withheld: only the person reaches them, in the app, and an agent asks with `request_create` where a request action exists.
- **Every hint set.** All four annotations are set on every tool, by the rules of `spec/mcp/README.md`; `openWorldHint` is false on all of them, because no tool reaches beyond the data folder and the local folder. Each tool also names its least access, one of `any`, `read`, `append`, `define` and `read_write`.
- **One envelope, one registry.** Every tool's output schema is the envelope of `PLAN.md` §8.4, success or failure, and every error code is in `spec/mcp/errors.json`, in Keel's error-registry schema. The registry adds `folder_busy` and `storage_failed`, the codes `spec/store` gives to a lock that stays busy and to a failed write, to the codes `PLAN.md` §8.4 lists.
- **Exit status by outcome.** The command line's exit status follows from the envelope, never from the error code itself (`spec/mcp/cli.md`): 0 for a clean success, 2 for a success with something refused, 1 for an error that a repeat cannot fix, 75 for one it can, 70 for a defect and 64 for a command line that does not parse.

## Consequences

- **Buys:** a list whose bytes and order never change between agents or sessions, so hosts can cache it and golden transcripts compare it whole; every write through operations that check revisions, access and protected changes; honest hints, so a host can run read-only tools without asking; exit statuses a new error code never changes.
- **Costs:** every agent's context carries the write tools it may not use, and an agent learns its limits from refusals and `status` instead of from the list. A tool like `tracker_update` carries many operations behind one schema, which makes its input schema the largest on the surface and its guidance the most important. A script that needs to tell two non-retryable errors apart reads the code from `--json`, not the exit status.
- **Forecloses:** a tool per verb and object, a list that varies by agent, and resources or prompts, unless a later record supersedes this one. The tools planned for later releases join the list only with the operations behind them, each a change under the MCP surface gate.
- **Plan and spec changes:** `spec/mcp` is written with this record. `PLAN.md` §8.4 names `folder_busy` and `storage_failed`, §8.6 points its caps at `spec/mcp/guidance.json`, and §8.8 and §15.4 no longer list the exit status and `--json` output as open.
