# Decision records

A decision record captures one architectural decision and the reasoning behind it, so a later reader can tell a considered trade-off from an accident. Feasibility spikes record their findings and their go or fallback decision here as well.

**Every new record is gated** (`AGENTS.md` §7, the Decisions gate): the owner signs off before it merges. A record that changes planned or specified behavior updates `PLAN.md` or the owning spec in the same pull request, so they never disagree.

## Index

| # | Title | Decision |
|---|---|---|
| [0001](0001-swift-core-package.md) | Build the core as one Swift package shared by every executable | Swift 6 package; pure `UnicordFormat` and `UnicordEngine` build and test on Linux; no binding layer |
| [0002](0002-files-are-the-truth.md) | Keep Markdown files as the only source of truth | The data folder holds every fact; the index, widget snapshots, journal and requests are rebuildable and live outside it |
| [0003](0003-cli-serves-mcp.md) | Serve MCP from the bundled CLI and coordinate writers through the managed write | `Contents/Helpers/unicord mcp` over stdio, signed without the App Group; no daemon, socket or XPC; every writer uses the managed write |
| [0004](0004-data-folder-layout.md) | Lay out the data folder by tracker, period and device | `trackers/<slug>.md` beside `trackers/<slug>/<period>.<device>.md`; `spec/format/layout.json` is the one definition |
| [0005](0005-entry-lines-and-row-blocks.md) | Write each entry as one line, with one fenced block for its rows | One line per entry ending in a lowercase ULID, one fenced YAML block for its rows; accepted by the `entry-syntax` spike (0027) |
| [0006](0006-protected-changes-through-requests.md) | Apply agent writes at once and route protected changes through requests | `confirmation_required`, then `request_create`; the person decides in the app; requests expire after 7 days |
| [0007](0007-settings-catalogue.md) | Describe every setting once, in a catalogue | Keel's catalogue entry schema; every key names its honouring test; template and schema checked against it |
| [0008](0008-mcp-server-on-keel.md) | Serve both MCP protocol eras from Keel's hand-rolled server | `KeelMCP` hand-rolled with no third-party dependency; the Swift SDK is a test client only (`mcp-dual-era` spike) |
| [0009](0009-developer-id-distribution.md) | Distribute with Developer ID, for Apple silicon on macOS 26 and later | Notarized, `arm64` only; app and CLI unsandboxed, widget extension sandboxed; a sandboxed build stays possible |
| [0010](0010-main-with-topic-branches.md) | Work on main with topic branches, merge commits and release tags | No `dev` branch; merge commits only; releases are annotated tags on `main` |
| [0011](0011-sign-off-gates.md) | Gate contracts, risky paths and the rules; merge the rest on green | The gate table of `AGENTS.md` §7; `needs-signoff` and the merge script enforce it |
| [0012](0012-agent-eval.md) | Measure agent authoring with an owner-run eval and a byte guard | `make eval` by the owner only; `make check` replays reference solutions against a byte baseline |
| [0013](0013-menu-host.md) | Host the menu in a status item and a borderless panel | Proposed, waiting on the `menu-host` spike |
| [0014](0014-widget-logging-path.md) | Log from widgets through an App Intent in the app process | Proposed, waiting on the `widget-logging` spike |
| [0015](0015-cloud-folder-coordination.md) | Coordinate writes through the system only in cloud-synced folders | Proposed, waiting on the `cloud-folders` spike |
| [0016](0016-local-journal.md) | Keep the journal on this Mac | Monthly JSON Lines in Application Support, never synced; retention is a protected key |
| [0017](0017-licence-and-public-mirror.md) | License under FSL-1.1-ALv2 and publish through an exported mirror | Private development repository; a scripted public mirror that goes public with the first release |
| [0018](0018-updater-on-keel.md) | Update through Keel's signed-tag updater with Unicord's release keys | `KeelUpdater` and Keel's update scripts; SSH-signed tags, two hash checks, Developer ID and Gatekeeper; no Sparkle |
| [0019](0019-store-spec-area.md) | Specify local files and the managed write in their own spec area | `spec/store`, under the Data-destroying gate, with a version in every local file |
| [0020](0020-keel-dependency.md) | Depend on Keel at an exact signed tag, one product per need | `exact:` pin with `Package.resolved`; imports per `PLAN.md` §2.2; each bump its own pull request |
| [0021](0021-connect-edits-host-configs.md) | Connect agents by editing each host's configuration file | Proposed, waiting on the `agent-hosts` spike |
| [0022](0022-registered-identifiers.md) | Fix the identifiers as registered, signed with the owner's Developer ID certificate | `dev.unicord.app`, `dev.unicord.app.widgets`, `group.dev.unicord.app`, `iCloud.dev.unicord.app`, no variant; the team's existing Developer ID Application certificate; profiles come with the signing work |
| [0023](0023-apache-licence.md) | License under Apache-2.0 from the start | Supersedes 0017's licence: `LICENSE.md` holds the Apache License 2.0, a two-line root `NOTICE`; no source-available wording |
| [0024](0024-fixed-tool-list.md) | Offer every agent one fixed list of twenty-six tools | The tools of `spec/mcp/surface.json` for every agent, every hint set, one error registry, exit status by outcome |
| [0025](0025-file-over-app-rule-and-state-register.md) | Adopt Keel's file-over-app rule and keep a checked state register | The shared rule byte for byte in `AGENTS.md` §4; only rebuildable and disposable state; `spec/store/state-register.json` checked with call-site tags; the invariant test reads it |
| [0026](0026-classify-state-outside-the-data-folder.md) | Class every piece of state Unicord keeps outside the data folder | Each local file, cache, system registration and host configuration entry with its class, reason and alteration; a lost pointer falls through to the default folder |
| [0027](0027-entry-lines-hold-without-help.md) | Keep the entry line and its ID, which agents write without help | `entry-syntax` spike: go on both hosts, 100% and 97.6% of lines valid on the first write, 100% after one check round; ULIDs stay, row patterns stay reserved |
| [0028](0028-ship-a-first-build-early.md) | Ship a first build the owner uses before finishing the plan | A menu bar, logging, today's numbers, a small CLI and MCP surface, signed; the rest of the plan follows from use |
| [0029](0029-menu-glass-over-the-host-material.md) | Lay the menu's glass over the menu bar panel's own material | The system's panel draws the material, corner, edge and shadow; Keel lays its tint; Increase Contrast thickens it; motion only from Keel's tokens |
| [0030](0030-the-repository-is-public.md) | Work in one public repository | Supersedes 0017: one public repository with fresh history; planning research and spike prototypes stay private; no-reply commit addresses; a private check in `make check`, the hooks and CI; hooks copied into each clone; issues, not outside pull requests |

Each record adds its row in the pull request that creates it, in number order. `make conventions` refuses a record without a row and a row without a record.

## When to write one

Write a record when a later contributor couldn't re-derive the decision from the code alone:

- A feasibility spike reaches its go or fallback decision.
- A choice is made between live alternatives: a framework, dependency, platform mechanism or supported version.
- A seam changes: what a module owns or may depend on, a cross-module contract, or a persisted format.
- An exception to an architecture principle in `AGENTS.md` §4 is needed.
- An earlier record is reversed.

Routine work doesn't need one: implementing behavior a spec already defines, adding tests, or fixing a bug. If a pull request description is arguing for a design, that argument belongs in a record.

A record names no domain. A question of the form "is this domain supported" is rewritten as a question about a generic building block, or dropped (`AGENTS.md`, non-negotiable 3).

## Writing one

Create `spec/decisions/NNNN-short-slug.md` with the next free number. Numbers are never reused, and a rejected proposal keeps its number with `Status: Rejected`, so the sequence stays a complete account of what was considered. Titles use time-stable language.
A record whose decision waits on a spike's evidence has `**Status:** Proposed`, and every record names spikes and owner decisions as `AGENTS.md` §5 says.

```markdown
# NNNN — Short imperative title

**Status:** Proposed | Accepted | Rejected | Superseded
**Date:** YYYY-MM-DD
**Supersedes:** —
**Superseded by:** —

## Context

The forces in play: the requirement, the constraints, the alternatives, and what makes the choice
non-obvious. For a spike: the question, what was built, the macOS versions, hardware and tool
versions used, and the evidence observed.

## Decision

What was decided, in the present tense and concretely enough to check the code against:
mechanisms, paths, versions, commands. For a spike: go, or the fallback chosen, and whether the
spike code is kept.

## Consequences

What this buys, what it costs, what it forecloses, and which `PLAN.md` or spec changes it
required. Name the downsides; a record without costs is a decision nobody examined.
```

Keep a record within the cap `scripts/conventions.rules` sets. Raw logs, scripts and long measurements stay with the spike, outside this repository (record 0030), so the record itself carries what was observed.

## Immutability

**A merged record is never edited.** Its Context describes the situation when it was written, and its Decision records what was chosen then. Rewriting either destroys the only account of why the code looks the way it does.

When a decision no longer holds, write a new record that supersedes it:

1. The new record sets `**Supersedes:** NNNN` and restates the old context before explaining what changed.
2. The old record's `**Status:**` becomes `Superseded`, and its `**Superseded by:**` names the new number. Those two header fields are the only lines a merged record may ever change.

A record that reverses only part of an earlier one says so in both headers: its `**Supersedes:**` names the earlier number with `in part` and what it replaces, and the earlier record's `**Superseded by:**` names it the same way, while its `**Status:**` stays as it was. Once a record has been superseded in part twice, the next change writes one consolidating record that supersedes it whole, so its current meaning never needs more than two files to read.
